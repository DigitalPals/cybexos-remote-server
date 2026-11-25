const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const H = require("../RemoteServerHelpers.js");
const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "manifest.json"), "utf8"));

function sample() {
    return { version: 1, boot: "a", uptime: 1200, cpu: 25, perCore: [20, 30], load: [1, 2, 3],
        meta: { hostname: "server", os: "Linux", defaultInterface: "eth0" },
        memory: { total: 16 * 1024 ** 3, available: 12 * 1024 ** 3, used: 4 * 1024 ** 3 },
        storage: [{ mount: "/", total: 1000, free: 400, percent: 60 }],
        temperatures: [{ name: "CPU", celsius: 54 }],
        network: [{ name: "eth0", addresses: ["192.0.2.10"], rx: 1024, tx: 2048 },
            { name: "docker0", addresses: ["172.17.0.1"], rx: 999999, tx: 999999 }] };
}
test("settings start empty, keep the built-in's bounds and match the manifest", () => {
    const fresh = H.options({});
    assert.deepEqual(fresh, H.DEFAULTS);
    assert.equal(fresh.host, "");
    assert.equal(fresh.label, "");
    assert.equal(fresh.metric, "cpu");
    const normalized = H.options({ host: " user@192.0.2.10 ", label: "My server",
        metric: "diskFree", mount: "/data", interface: "eth0", pollSecs: 999 });
    assert.equal(normalized.host, "user@192.0.2.10");
    assert.equal(normalized.metric, "diskFree");
    assert.equal(normalized.mount, "/data");
    assert.equal(normalized.pollSecs, 60);
    assert.equal(H.options({ pollSecs: 1 }).pollSecs, 2);
    assert.equal(H.options({ metric: "bogus" }).metric, "cpu");
    assert.equal(H.options({ host: "a\nb" }).host, "");
    assert.equal(H.options({ label: "x".repeat(41) }).label, "");
    assert.equal(H.options({ showLabel: "no" }).showLabel, true);
    assert.deepEqual(H.options(normalized), normalized);

    // The manifest's defaults and schema say the same as the helpers.
    const widget = manifest.barWidget;
    assert.deepEqual(widget.defaults, H.DEFAULTS);
    for (const entry of widget.schema)
        assert.deepEqual(entry.defaultValue, H.DEFAULTS[entry.key], entry.key);
    assert.deepEqual(widget.schema.find(e => e.key === "metric").options.map(o => o.value),
        H.METRICS.map(m => m.value));
});
test("the setup form accepts what the SSH launcher accepts", () => {
    for (const ok of ["server", "user@server.example.com", "user@[2001:db8::1]", "alias_1"])
        assert.equal(H.validHost(ok), true, ok);
    for (const bad of ["", "-oProxyCommand=x", "user@host cmd", "a;b", "ssh://host"])
        assert.equal(H.validHost(bad), false, bad);
});
test("every menu metric produces the intended unit and missing readings stay unknown", () => {
    const s = sample();
    const options = { mount: "/", interface: "eth0" };
    const expected = { cpu: "25%", load: "1.00", memory: "25%", memoryUsed: "4.0 GiB",
        memoryFree: "12.0 GiB", disk: "60%", diskFree: "400 B", rx: "↓ 1.0 KiB/s",
        tx: "↑ 2.0 KiB/s", temperature: "54°C" };
    for (const { value } of H.METRICS) {
        assert.equal(H.metric(s, { ...options, metric: value }), expected[value]);
        assert.equal(H.metric(null, { ...options, metric: value }), "—");
    }
    assert.equal(H.metric(s, { metric: "disk", mount: "/missing" }), "—");
    assert.equal(H.metric({ ...s, cpu: null }, { metric: "cpu" }), "—");
    assert.equal(H.temperature({ ...s, temperatures: [] }), null);
});
test("network automatic uses the default route and explicit missing interfaces stay missing", () => {
    const s = sample();
    assert.equal(H.network(s, "").name, "eth0");
    assert.equal(H.network(s, "docker0").name, "docker0");
    assert.equal(H.network(s, "missing"), null);
    delete s.meta.defaultInterface;
    assert.equal(H.network(s, "").name, "docker0");
});
test("malformed data is rejected while unavailable first-sample counters are valid", () => {
    const s = sample();
    assert.equal(H.validSample(s), true);
    s.cpu = null; s.perCore = [null]; s.network[0].rx = null;
    assert.equal(H.validSample(s), true);
    for (const value of [null, {}, { ...s, version: 2 }, { ...s, cpu: Infinity },
        { ...s, network: [{}] }, { ...s, storage: [{}] }, { ...s, load: [] }])
        assert.equal(H.validSample(value), false);
});
test("history is bounded and reboot or long disconnection starts a new series", () => {
    const s = sample();
    let history = [];
    for (let at = 0; at <= 700000; at += 2000) history = H.historyAppend(history, s, at);
    assert.equal(history.length, 300);
    assert.ok(history.every(p => 700000 - p.at < 600000));
    assert.equal(H.historyAppend(history, { ...s, boot: "b" }, 702000).length, 1);
    assert.equal(H.historyAppend(history, s, 900000).length, 1);
    assert.equal(history[0].network[0].name, "eth0");
});
test("readings warn at their thresholds and load is judged per logical CPU", () => {
    assert.equal(H.level(null), "unknown");
    assert.equal(H.level(84), "ok");
    assert.equal(H.level(85), "warn");
    assert.equal(H.level(95), "critical");
    assert.equal(H.level(74, "celsius"), "ok");
    assert.equal(H.level(75, "celsius"), "warn");
    assert.equal(H.level(90, "celsius"), "critical");
    const s = sample();
    s.meta.cores = 1;
    assert.equal(H.metricLevel(s, { metric: "load" }), "critical");
    s.meta.cores = 2;
    assert.equal(H.metricLevel(s, { metric: "load" }), "ok");
    assert.equal(H.metricLevel(s, { metric: "cpu" }), "ok");
    assert.equal(H.metricLevel(s, { metric: "diskFree", mount: "/" }), "ok");
    assert.equal(H.metricLevel(s, { metric: "rx" }), "ok");
    assert.equal(H.metricLevel(null, { metric: "cpu" }), "unknown");
});
test("the dashboard opens on the reading the menubar shows", () => {
    const views = H.VIEWS.map(v => v.value);
    for (const { value } of H.METRICS)
        assert.ok(views.includes(H.viewFor(value)), value);
    assert.equal(H.viewFor("memoryFree"), "memory");
    assert.equal(H.viewFor("diskFree"), "storage");
    assert.equal(H.viewFor("temperature"), "temperature");
    assert.equal(H.viewFor("rx"), "cpu");
});
test("chart windows grow with history and rate scales use whole binary steps", () => {
    assert.equal(H.chartSpan(0), 120000);
    assert.equal(H.chartSpan(121000), 180000);
    assert.equal(H.chartSpan(3600000), 600000);
    assert.equal(H.chartCeiling(null), 1024);
    assert.equal(H.chartCeiling(530000), 1048576);
    assert.equal(H.chartCeiling(1048576), 1048576);
    assert.deepEqual(H.summary([{ value: 10 }, { value: null }, { value: 30 }]),
        { average: 20, peak: 30, low: 10 });
    assert.equal(H.summary([{ value: null }]), null);
});
test("filesystems collapse bind mounts, drop firmware stores and lead with the selection", () => {
    const s = sample();
    s.storage = [
        { device: "tank/ROOT", type: "zfs", mount: "/", total: 10, free: 5, percent: 50 },
        { device: "efivarfs", type: "efivarfs", mount: "/sys/firmware/efi/efivars", total: 1, free: 0, percent: 78 },
        { device: "/dev/loop0", type: "btrfs", mount: "/var/lib/incus/devices/a/config.mount", total: 4, free: 1, percent: 79 },
        { device: "/dev/loop0", type: "btrfs", mount: "/var/lib/incus/pool", total: 4, free: 1, percent: 79 }
    ];
    assert.deepEqual(H.storageRows(s, "/").map(d => d.mount), ["/", "/var/lib/incus/pool"]);
    assert.deepEqual(H.storageRows(s, "/var/lib/incus/devices/a/config.mount").map(d => d.mount),
        ["/var/lib/incus/devices/a/config.mount", "/"]);
    assert.deepEqual(H.storageRows(null, "/"), []);
});
test("repeated sensor names identify their chip and sort hottest first", () => {
    const s = sample();
    s.temperatures = [{ name: "nvme · Composite", celsius: 30 }, { name: "k10temp · Tctl", celsius: 58 },
        { name: "nvme · Composite", celsius: 27 }];
    assert.deepEqual(H.sensorRows(s).map(t => t.name),
        ["k10temp · Tctl", "nvme 1 · Composite", "nvme 2 · Composite"]);
});
test("interfaces list the default route, then addressed, then busy links", () => {
    const s = sample();
    s.network.push({ name: "veth0", addresses: [], rx: 5000000, tx: 0 });
    assert.deepEqual(H.interfaceRows(s).map(n => n.name), ["eth0", "docker0", "veth0"]);
});
test("relative ages and compact rates stay short", () => {
    assert.equal(H.ago(2000), "just now");
    assert.equal(H.ago(42000), "42s ago");
    assert.equal(H.ago(125000), "2 min ago");
    assert.equal(H.ago(7200000), "2 h ago");
    assert.equal(H.ago(null), "");
    assert.equal(H.compactRate(900), "900 B/s");
    assert.equal(H.compactRate(425984), "416 K/s");
    assert.equal(H.compactRate(1300000), "1.2 M/s");
    assert.equal(H.compactRate(null), "—");
});
test("history keeps the hottest reading for the temperature chart", () => {
    const [point] = H.historyAppend([], sample(), 1000);
    assert.equal(point.temperature, 54);
    assert.equal(point.cpu, 25);
});

const ROOT = path.join(__dirname, "..");

test("saving goes through a widget that still exists after another output goes away", () => {
    // The shared state keeps one save path per output's widget, not the last
    // one registered: unplugging a monitor must not strand the others.
    const qml = fs.readFileSync(path.join(ROOT, "RemoteServer.qml"), "utf8");
    assert.match(qml, /function register\(owner, widgetSettings, save\)/);
    assert.match(qml, /function unregister\(owner\)[\s\S]*?saver = savers\.length \? savers\[savers\.length - 1\]\.save : null;/);
    const widget = fs.readFileSync(path.join(ROOT, "Widget.qml"), "utf8");
    assert.match(widget, /RemoteServer\.register\(root, settings,/);
    assert.match(widget, /RemoteServer\.unregister\(root\)/);
});
