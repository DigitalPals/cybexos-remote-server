pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "RemoteServerHelpers.js" as Helpers

// One telemetry stream for every bar this plugin draws on, whatever the
// monitor count. scripts/remote-server.py runs the read-only probe over the
// user's own SSH connection and prints one JSON line per reading; this keeps
// the state the chip, the dashboard and IPC read.
//
// Each widget instance registers itself and hands over its settings and a way
// to save them; the stream runs only while a widget is on a bar (or a view
// holds a claim), so disabling the plugin stops SSH.
Singleton {
    id: root

    // ---- host wiring (from Widget.qml) -------------------------------------
    property var settings: ({})
    property int widgets: 0
    // function(changes) -> bool, writing to this plugin's plugins.json entry.
    property var saver: null
    readonly property var options: Helpers.options(settings)
    readonly property string host: options.host
    readonly property string label: options.label || host || "Remote Server"
    readonly property bool widgetOn: widgets > 0
    signal setupRequested()

    // One entry per output's widget: saving goes through a widget that still
    // exists when another output (and its widget) goes away.
    property var savers: []
    function register(owner, widgetSettings, save) {
        savers = savers.filter(entry => entry.owner !== owner).concat([{ owner: owner, save: save }]);
        widgets = savers.length;
        settings = widgetSettings || ({});
        saver = save;
    }
    function unregister(owner) {
        savers = savers.filter(entry => entry.owner !== owner);
        widgets = savers.length;
        saver = savers.length ? savers[savers.length - 1].save : null;
    }
    function setOption(key, value) {
        const changes = {};
        changes[key] = value;
        return saveOptions(changes);
    }
    function saveOptions(changes) {
        if (typeof saver !== "function")
            return false;
        // Shown at once; plugins.json catches up within a moment.
        settings = Object.assign({}, settings, changes);
        return saver(changes) !== false;
    }
    function localPath(url) {
        const value = String(url || "");
        return decodeURIComponent(value.indexOf("file://") === 0 ? value.substring(7) : value);
    }

    property int watchers: 0
    readonly property bool wanted: host !== "" && (widgetOn || watchers > 0)
    readonly property int cadence: watchers > 0 ? 2 : options.pollSecs
    property var sample: null
    property var history: []
    property string error: ""
    property double updatedAt: 0
    property double now: Date.now()
    property double heartbeat: 0
    property int failures: 0
    readonly property bool busy: worker.running && updatedAt === 0
    readonly property bool stale: sample !== null && (error !== "" || !worker.running
        || now - updatedAt > Math.max(15000, cadence * 3000))
    readonly property string age: updatedAt > 0 ? Helpers.ago(now - updatedAt) : "No readings yet"
    // One connection state for the chip, the dashboard and IPC. An error wins
    // over retained readings: they stay on screen, marked as old.
    readonly property string connection: !host ? "setup" : error ? "offline"
        : stale ? "stale" : sample ? "live" : "connecting"
    readonly property string status: ({ setup: "Set up SSH", offline: "Disconnected",
        stale: "Stale", live: "Connected", connecting: "Connecting…" })[connection]
    readonly property string barValue: Helpers.metric(sample, options)
    readonly property var selectedNetwork: Helpers.network(sample, options.interface)

    function acquire() { watchers++; }
    function release() { watchers = Math.max(0, watchers - 1); }
    // Opens the dashboard's own setup form.
    function configure() { setupRequested(); }
    // Cybex OS Settings → Bar & Control Center, where every option is listed.
    function openSettings() {
        Quickshell.execDetached(["omarchy-shell", "-q", "settings", "open", "bar"]);
    }
    function start() {
        if (!wanted || worker.running) return;
        retry.stop();
        worker.issuedHost = host;
        worker.command = ["python3", "-B", localPath(Qt.resolvedUrl("scripts/remote-server.py")), host];
        worker.running = true;
    }
    function refresh() {
        if (worker.running) worker.write(JSON.stringify({ interval: cadence, refresh: true }) + "\n");
        else { failures = 0; start(); }
    }
    function receive(line) {
        if (!wanted || worker.issuedHost !== host) return;
        try {
            if (line.length > 262144) throw new Error("Telemetry response too large");
            const value = JSON.parse(line);
            if (!Helpers.validSample(value)) throw new Error("Invalid telemetry response");
            now = Date.now();
            history = Helpers.historyAppend(history, value, now);
            sample = value;
            updatedAt = now;
            heartbeat = now;
            error = "";
            failures = 0;
        } catch (e) {
            error = "Could not read server statistics. Check that the server supports Python 3.9+ and Linux /proc.";
            worker.running = false;
        }
    }
    onHostChanged: {
        sample = null; history = []; updatedAt = 0; error = ""; failures = 0;
        retry.stop();
        if (worker.running) worker.running = false;
        else Qt.callLater(start);
    }
    onWantedChanged: {
        if (wanted) Qt.callLater(start);
        else { retry.stop(); worker.running = false; }
    }
    onCadenceChanged: {
        if (worker.running) worker.write(JSON.stringify({ interval: cadence }) + "\n");
    }
    Component.onCompleted: Qt.callLater(start)

    // A disabled plugin leaves its old singleton behind until the shell
    // restarts; only the one serving widgets answers.
    IpcHandler {
        enabled: root.widgetOn
        target: "digitalpals.remote-server"
        function status(): string {
            return JSON.stringify({ host: root.host, label: root.label, connection: root.connection,
                status: root.status, updatedAt: root.updatedAt, stale: root.stale, error: root.error,
                cadence: root.cadence, watchers: root.watchers, running: worker.running,
                metric: root.options.metric, value: root.barValue, sample: root.sample });
        }
        function refresh(): void { root.refresh(); }
        function configure(): void { root.openSettings(); }
    }

    Timer {
        id: retry
        onTriggered: root.start()
    }
    Timer {
        interval: 1000
        running: root.wanted
        repeat: true
        onTriggered: {
            root.now = Date.now();
            if (worker.running && root.now - root.heartbeat > Math.max(20000, root.cadence * 3000)) {
                root.error = "Server stopped responding; reconnecting…";
                worker.running = false;
            }
        }
    }
    Process {
        id: worker
        property string issuedHost: ""
        property string diagnostic: ""
        stdinEnabled: true
        stdout: SplitParser { onRead: data => root.receive(data) }
        stderr: SplitParser {
            onRead: data => { if (data.trim()) worker.diagnostic = data.trim().slice(0, 240); }
        }
        onStarted: write(JSON.stringify({ interval: root.cadence }) + "\n")
        onRunningChanged: {
            if (running) {
                diagnostic = "";
                root.heartbeat = Date.now();
            } else if (root.wanted) {
                if (issuedHost !== root.host) {
                    retry.interval = 1;
                } else {
                    if (!root.error) root.error = diagnostic || "SSH connection ended. Check the host, trusted host key and SSH key access.";
                    root.failures++;
                    retry.interval = Math.min(60000, 5000 * Math.pow(2, Math.min(root.failures - 1, 4)));
                }
                retry.restart();
            }
        }
    }
}
