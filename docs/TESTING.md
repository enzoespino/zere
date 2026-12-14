# What the tests cover (and what they cannot)

`tools/check.sh` runs locally; `.github/workflows/ci.yml` runs the same and more on every push, pull request, tag and once a week.

## Covered without hardware
| Area | How |
| --- | --- |
| Shell scripts | `bash -n`, shellcheck, `fish --no-execute` |
| Lua config | syntax, luacheck, and every module loaded against a fake `hl` for the **desktop, laptop and vm profiles**, **NVIDIA / AMD / Intel** settings, **1, 2 and 3 monitor layouts**, and a broken `config.lua` (must not stop the session) |
| QML | `tools/qml_lint.py` (the mistakes that broke the shell), qmllint as a report |
| Python and logic | ruff and the unit tests: installer menus and blocks, CLI setup (fish, git, lazygit), idle config, wallpaper accents, monitor snapping (Node), theme, stats |
| Installer | `--dry-run` for every profile and option set (no writes, profile-specific packages) |
| Packages | every name exists in the Arch repos or the AUR (container job, weekly) |
| Release | `VERSION`, `CHANGELOG`, tag, no secrets or personal paths |

## Not covered (needs a real machine)
- Hyprland and Quickshell actually running: whether a QML file loads, what is drawn, animations, HDR and fullscreen behaviour.
- The installer really installing packages, the greeter, Plymouth and the initramfs, the boot loader changes (rEFInd, Limine, GRUB, systemd-boot).
- Other GPUs, laptop hardware (touchpad, battery, brightness), multi-monitor with real EDID data, Bluetooth and audio.
- Hyprland or Quickshell updates changing their Lua/QML API (the weekly run only checks package names, not the API).

Tested by hand so far: the author's desktop (NVIDIA + AMD, rEFInd, two monitors) and a QEMU VM (Limine).
