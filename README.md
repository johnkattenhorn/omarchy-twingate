# Omarchy Twingate (`johnkattenhorn.twingate`)

A native [Omarchy](https://omarchy.org/) status-bar plugin for the [Twingate](https://www.twingate.com/) Linux client.

Twingate's Linux client does not ship a system-tray icon. This plugin puts a theme-aware shield indicator on your Omarchy bar with one-click Connect / Disconnect and a live view of your authorized resources.

## Features

- **Theme-matched bar icon** using Nerd Font shield glyphs (`󰦜` disconnected, `󰕥` connected in theme accent, `󱆢` connecting/disconnecting, `󰻍` sign-in required).
- **Left-click popup** showing live status, configured network (from `/etc/twingate/network.conf`), one-click **Connect / Disconnect**, manual refresh, and authorized resources.
- **Right-click quick-toggle** directly from the bar with an Omarchy desktop notification.
- **Works with or without passwordless `sudo`**: uses `sudo -n` when available and falls back cleanly to Omarchy's polkit dialog (`pkexec`) otherwise.
- **Configurable polling interval** (`pollIntervalSec`, default 10s) exposed in Omarchy Settings.

## Requirements

- Omarchy 4.6+ (Quickshell bar)
- Twingate Linux client (`yay -S twingate` and `sudo twingate setup`)

## Install

```bash
omarchy plugin add https://github.com/johnkattenhorn/omarchy-twingate --enable --yes
```

Place it explicitly on the right side of the bar if needed:

```bash
omarchy bar put johnkattenhorn.twingate --section right
```

## Tip: keep Twingate disconnected at boot (on home LAN)

If you use Twingate to reach your home LAN while away, keeping it stopped on your home network avoids asymmetric routing for local SSH/Gliff/Herdr:

```bash
sudo systemctl disable twingate.service
printf '0\n' | sudo tee /etc/twingate/autostart.conf >/dev/null
```

Then click (or right-click) the Twingate icon in the bar whenever you are away from home.

## License

MIT
