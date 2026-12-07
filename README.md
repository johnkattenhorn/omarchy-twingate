# Omarchy Twingate (`johnkattenhorn.twingate`)

A native [Omarchy](https://omarchy.org/) status-bar plugin for the [Twingate](https://www.twingate.com/) Linux client.

Twingate's Linux client does not ship a system-tray icon. This plugin puts a theme-aware shield indicator on your Omarchy bar with one-click Connect / Disconnect and a live view of your authorized resources.

## Features

- **Theme-matched bar icon** using Nerd Font shield glyphs (`󰦜` disconnected, `󰕥` connected in theme accent, `󱆢` connecting/disconnecting, `󰻍` sign-in required).
- **Left-click popup** showing live status, configured network (read from `/etc/twingate/network.conf`), one-click **Connect / Disconnect**, manual refresh, and authorized resources.
- **Right-click quick-toggle** directly from the bar with an Omarchy desktop notification.
- **Works with or without passwordless `sudo`**: uses `sudo -n` when available and falls back cleanly to Omarchy's polkit dialog (`pkexec`) otherwise.
- **Configurable polling interval** (`pollIntervalSec`, default `10` seconds) exposed in Omarchy Settings.

## Requirements & External Dependencies

- **Omarchy 4.6+** (Quickshell bar with `omarchy.polkit` and `omarchy-notification-send`)
- **Twingate Linux client** (`twingate` CLI — e.g. from AUR via `yay -S twingate`, configured with `sudo twingate setup`)
- **Bash** and **`sudo`** or **`pkexec`** (for starting/stopping the `twingate` system service)
- A Nerd Font monospace font (shipped by default in Omarchy) for the shield glyphs

## Install

```bash
omarchy plugin add https://github.com/johnkattenhorn/omarchy-twingate --enable --yes
```

Place it explicitly on the right side of the bar if needed:

```bash
omarchy bar put johnkattenhorn.twingate --section right
```

## Uninstall

```bash
omarchy plugin remove johnkattenhorn.twingate
```

This disables the widget, removes it from your bar, and deletes `~/.config/omarchy/plugins/johnkattenhorn.twingate`. No system files or Twingate settings are modified by installation or removal.

## Permissions & Security

- `BarWidget.qml` runs read-only `twingate status`, `twingate resources`, and reads `/etc/twingate/network.conf`. All command output is sanitized and rendered with `Text.PlainText`.
- Connecting and disconnecting invokes `scripts/twingate-toggle.sh` with a strict allowlisted argument (`start` or `stop` only). It never modifies sudoers, system configuration, or user config files.

## Tip: Keep Twingate Disconnected at Boot (on Home LAN)

If you use Twingate to reach your home LAN while away, keeping it stopped at boot avoids asymmetric routing for local SSH/Gliff/Herdr while on your home Wi-Fi:

```bash
sudo systemctl disable twingate.service
printf '0\n' | sudo tee /etc/twingate/autostart.conf >/dev/null
```

Then click (or right-click) the Twingate icon in the bar whenever you are away from home.

## License

[MIT](LICENSE)
