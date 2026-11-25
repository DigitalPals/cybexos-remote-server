# Changelog

## 1.0.1 — 2026-11-25

- Saving settings keeps working after a monitor goes away: the shared state
  kept only the last output's save path, which could be the widget that left.

## 1.0.0 — 2026-11-24

- First release as a plugin, moved out of Cybex OS, where it was the built-in
  Remote Server widget (Cybex OS commit `4665bfd6`).
- SSH setup form in the dashboard; **Settings** opens Cybex OS Settings.
- Right-click the widget to reconnect.
- IPC target renamed to `digitalpals.remote-server`.
