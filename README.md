<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="shell/assets/brand/logo-white.svg">
    <img src="shell/assets/brand/logo-black.svg" alt="Zere" width="260">
  </picture>
</p>

<p align="center">
  A personal CachyOS desktop. Hyprland configured in Lua, one Quickshell shell for everything.
</p>

<p align="center">
  <img alt="Version" src="https://img.shields.io/github/v/tag/enzoespino/zere?style=for-the-badge&label=version&color=6c757d">
  <img alt="CachyOS" src="https://img.shields.io/badge/CachyOS-only-1f8a70?style=for-the-badge">
  <img alt="Hyprland" src="https://img.shields.io/badge/Hyprland-Lua-58a6ff?style=for-the-badge">
  <img alt="Quickshell" src="https://img.shields.io/badge/Quickshell-QML-9b7bff?style=for-the-badge">
</p>

<p align="center"><img src="docs/screenshots/desktop.png" alt="Zere desktop" width="880"></p>

> **Personal project.** It is built for my own use across several machines. The documentation is here for anyone who wants to explore it or take inspiration, but **I offer no support**: no guarantees, and issues and requests are not handled.

**Contents:** [Features](#features) · [Install](#install) · [Login](#login) · [Configuration](#configuration) · [Gallery](#gallery) · [Docs](#docs)

## Features

- **One shell process.** Bar, launcher, notifications, volume OSD, lock screen, settings, clipboard history and wallpaper picker run in a single Quickshell instance. No waybar, rofi, mako or swaync.
- **Dynamic color.** The accent follows the wallpaper, and the folder icons follow the accent.
- **Bar plugins.** Bitwarden, Spotify mini player, Tailscale, weather, updates and more. A broken plugin does not take the bar down.
- **Multi monitor.** Drag the screens to place them like on Windows, set resolution, refresh rate and scale, and get a "keep these settings?" prompt that reverts on its own.
- **Boot to desktop.** Plymouth splash, own login screen on greetd, and an optional fast login that starts the session already locked.
- **Installer by blocks.** Choose only the essentials, everything, or blocks (daily, programming, gaming, media, productivity, social, terminal).
- **One command.** `zere` checks, updates and reloads the whole setup, with a snapshot before upgrading.

## Install

Zere needs a CachyOS install; the installer stops on any other distribution.

<details open>
<summary><b>Quick install</b></summary>

```bash
sudo pacman -S --needed git
git clone https://github.com/enzoespino/zere ~/zere
cd ~/zere
./install/install.sh --dry-run    # shows what it would do, changes nothing
./install/install.sh
```

Profiles: `--profile desktop|laptop|vm`. Installing on a real PC, or coming from Omarchy: [`docs/REAL-PC.md`](docs/REAL-PC.md).
</details>

<details>
<summary><b>What gets installed</b></summary>

The base is always installed: Hyprland, Quickshell, audio, network, Bluetooth, fonts, terminal tools, file manager and viewers. Everything else comes in blocks you pick during the install:

| Block | Examples |
|---|---|
| Daily | Zen Browser, Bitwarden, Spotify |
| Programming | VS Code, LazyVim, GitHub CLI, Docker, QEMU/KVM |
| Gaming | Steam, Heroic |
| Media and creative | OBS Studio, GIMP, GPU Screen Recorder, video wallpapers |
| Productivity | Obsidian, Zathura |
| Social | Vesktop |
| Terminal and extras | qBittorrent, printing, Tailscale |

The full list, with diagrams, is in [`docs/INSTALL.md`](docs/INSTALL.md).
</details>

<details>
<summary><b>Basic commands</b></summary>

| Command | What it does |
|---|---|
| `zere status` | Checks versions, binaries and links, and shows the latest errors |
| `zere update` | Updates the system and your apps (repositories, AUR, flatpak) |
| `zere upgrade` | Updates Zere itself; `--check` only tells you if there is a new version |
| `zere reload` | Reloads the compositor config and restarts the shell |
| `zere logs` | Follows the shell log and shows the compositor errors |
| `zere monitors` | Lists the monitors and prints a snippet for `config.lua` |

Every command and flag: [`docs/COMMANDS.md`](docs/COMMANDS.md). Shortcuts: [`docs/SHORTCUTS.md`](docs/SHORTCUTS.md).
</details>

## Login

Normal login is splash, greeter, password, session. Fast login (`zere greeter fast on`) starts the session at boot and uses the lock screen as the login: the lock only releases once the wallpaper is drawn, and a watchdog closes the session if the shell never locks. It is meant to be used with [disk encryption](docs/ENCRYPTION.md). More in [`docs/GREETER.md`](docs/GREETER.md).

## Configuration

One source of truth, `~/.config/zere/config.lua`, which returns a table with only what you want to change:

```lua
return {
  profile = "desktop", -- "vm" | "desktop" | "laptop"
}
```

Merge order, last one wins: `defaults` → `profiles/<profile>` → `hosts/<hostname>` → `settings.lua` (written by the settings app, `SUPER+,`) → `config.lua`. If a module fails, the rest keep loading and the error goes to `~/.local/state/zere/errors.log`.

## Gallery

| | |
|---|---|
| ![Launcher](docs/screenshots/launcher.png) | ![Wallpaper picker](docs/screenshots/wallpaper-picker.png) |
| ![Monitors](docs/screenshots/monitors.png) | ![Settings](docs/screenshots/settings.png) |
| ![Lock screen](docs/screenshots/lock.png) | ![Terminal](docs/screenshots/terminal.png) |

## Docs

[Real PC](docs/REAL-PC.md) · [Install map](docs/INSTALL.md) · [Commands](docs/COMMANDS.md) · [Shortcuts](docs/SHORTCUTS.md) · [Login](docs/GREETER.md) · [Bootloader](docs/BOOTLOADER.md) · [Encryption](docs/ENCRYPTION.md) · [Themes](docs/THEMES.md) · [Testing](docs/TESTING.md) · [Roadmap](docs/ROADMAP.md)

## License

GPL-3.0. Inspired by [Omarchy](https://omarchy.org) and [HyDE](https://github.com/HyDE-Project/HyDE); Zere does not depend on either of them, it only needs CachyOS.
