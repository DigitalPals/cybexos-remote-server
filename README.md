# Remote Server

A Cybex OS menu bar plugin that watches one Linux server over your own SSH
connection. The bar shows one reading (CPU by default); a click opens a
dashboard with CPU, memory, storage, temperature and network, with a few
minutes of history. Nothing is installed or written on the server.

This was the built-in **Remote Server** widget of Cybex OS until 2026-11. It
now lives here so it can be updated on its own.

## Install

```sh
cybex plugin add https://github.com/DigitalPals/cybexos-remote-server
```

Then turn it on in **Settings → Plugins** (or `cybex plugin enable
digitalpals.remote-server`). The bar shows **Set up** until you choose a host:
click it and enter an SSH alias or `user@hostname`.

## Requirements

On this computer, on the shell's `PATH`:

- `ssh` (OpenSSH) and `python3` (3.9 or newer).
- Working key or agent sign-in to the server without a prompt. Connect once in
  a terminal (`ssh user@server`) to trust its host key: unknown or changed host
  keys are refused, never accepted automatically.

On the server: Linux with a readable `/proc` and Python 3.9 or newer. GNU `df`
adds filesystem sizes and `ip` adds addresses and the default route; both are
optional. No root access is needed.

## Settings

Settings → Bar & Control Center → Remote Server lists every option. The
dashboard's setup form (**Change host**) edits the host and name.

| Key | Default | Meaning |
| --- | --- | --- |
| `host` | empty | SSH alias or `user@hostname`. Ports, identities and jump hosts go in `~/.ssh/config`. |
| `label` | empty | Display name, up to 40 characters. |
| `metric` | `cpu` | Menu bar reading: `cpu`, `load`, `memory`, `memoryUsed`, `memoryFree`, `disk`, `diskFree`, `rx`, `tx` or `temperature`. |
| `showLabel` | `true` | Show the name beside the reading. |
| `mount` | `/` | Filesystem for the storage reading. |
| `interface` | empty | Network interface; empty follows the default route. |
| `pollSecs` | `5` | Seconds between readings (2–60). The open dashboard reads every 2 seconds. |

Readings turn amber or red past 85% / 95% (per-CPU load the same) or 75 / 90 °C.
The server mark gets an amber dot while readings are old and a red one when the
connection is lost.

Right-click the widget to reconnect. Diagnostics over IPC:

```sh
omarchy-shell digitalpals.remote-server status
omarchy-shell digitalpals.remote-server refresh
```

## Privacy and security

- The connection is your own `ssh`, run with `BatchMode=yes`,
  `StrictHostKeyChecking=yes`, no agent or port forwarding, no shared control
  master and no local commands. The host field takes a destination only: SSH
  options, URIs and shell text are refused.
- The read-only probe (`scripts/remote_server_probe.py`) is sent as program
  text over that connection and reads `/proc`, `df` and `ip`. It writes nothing
  on the server and stops when the connection closes.
- One connection serves every monitor. It runs only while the widget is on a
  bar; disabling the plugin stops it. Readings stay in memory (up to ten
  minutes) and are never written to disk.
- No passwords or keys are stored by this plugin.

## Differences from the built-in widget

- The dashboard opens as a plugin card under the widget instead of Cybex OS's
  own popout, and the widget has a fixed width (set it with
  `cybex plugin enable digitalpals.remote-server --width 170`).
- The first setup happens in the dashboard. **Settings** in its footer opens
  Cybex OS Settings on the Bar page, not straight at this widget.
- Text is English only; the built-in's Dutch translation is not included.
- The IPC target is `digitalpals.remote-server` (was `remoteServer`), and
  `cybexos-runtime ipc popouts open remote` no longer opens it.
- Settings from the built-in widget are not carried over: enter the host again.
  Your SSH configuration is all it uses, so nothing else is lost.

## Development

`./tests/run` runs the JavaScript helper tests (`node --test`) and the probe
and launcher tests (`python3 -m unittest`). They need Node 18+ and Python 3.9+,
not Cybex OS.

## License

MIT, see [LICENSE](LICENSE). Tabler icons: MIT, see
[assets/tabler/LICENSE](assets/tabler/LICENSE).
