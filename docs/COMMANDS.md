# Commands

Everything you can run, with its flags. `zere help` prints a one-line summary of the `zere` command.

## `zere`

### Updating
| Command | What it does |
| --- | --- |
| `zere update` | Updates the **system and your apps**: repositories, AUR and flatpak. snapper takes its snapshots through the pacman hooks, and you are told when a reboot is needed (new kernel, new Hyprland). It takes no flags. |
| `zere upgrade` | Updates **Zere itself** from GitHub: takes a snapper snapshot, `git pull --ff-only`, reinstalls with your profile and applies the pending migrations. Stops if you have local changes in the folder. |
| `zere upgrade --check` | Only says whether a new Zere exists. Exit code `0` = up to date, `10` = update available. |
| `zere upgrade --set-remote URL` | Turns a tarball install into a git checkout of that remote (`https://` or `git@`). The files stay as they are. Needed once if Zere did not come from `git clone`. |
| `zere migrate [status]` | Applies the pending config migrations (`migrations/`), each one once and in order. `status` lists them. `zere upgrade` runs it for you. |
| `zere sync-system` | Refreshes `/usr/share/zere`, the copy other users of the PC start from. The installer and `zere upgrade` do it for you. |
| `zere version` | Version of Zere and of the components. |

### Checking
| Command | What it does |
| --- | --- |
| `zere status` | Checks versions, binaries and links, and shows the latest errors. |
| `zere diag` | For when a shortcut stops working: instances, IPC, binds and reloads. |
| `zere logs` | Follows the shell log and shows the compositor error log. |
| `zere stats [--light]` | System snapshot as JSON (used by the Activity menu). |
| `zere monitors` | Lists the monitors and prints a `monitors = {...}` snippet for `config.lua`. |

### Look and feel
| Command | What it does |
| --- | --- |
| `zere reload` | Reloads the compositor config and restarts the shell. |
| `zere style paper\|paperLight\|glass\|frostedDeep\|frostedLight` | Switches the visual style. |
| `zere theme [apply\|show]` | Regenerates or prints the palette (the accent comes from the wallpaper). |
| `zere banner [on\|off]` | The terminal banner (the eye and system info) when fish opens. |

### Boot and login (they edit system files: run them yourself)
| Command | What it does |
| --- | --- |
| `zere greeter on\|off\|status` | The Zere login screen (greetd). `off` goes back to the TTY login. |
| `zere greeter wallpaper` | Copies your current wallpaper into the greeter. |
| `zere greeter fast on\|off` | Starts your session by itself, already locked, with the lock screen as the login. Only worth it with an encrypted disk (see [ENCRYPTION.md](ENCRYPTION.md)). |
| `zere splash status\|on\|off\|test` | The boot splash (Plymouth, the Zere eye). `on` rebuilds the initramfs. See [SPLASH.md](SPLASH.md). |
| `zere splash hold N` / `hold off` | Keeps the splash on screen at least N seconds (1-15), counted from when Plymouth starts. It waits only for what is missing. |
| `zere splash retain on\|off` | Keeps the last splash picture on screen until the login screen draws (experimental). |
| `zere splash doctor` | Writes `~/.local/state/zere/splash-report.txt` with what is in the initramfs and a boot timeline. Read it before sending it. |
| `zere splash nvidia-on\|nvidia-off` | Loads the NVIDIA modules early (initramfs) so the splash draws on NVIDIA machines. |
| `zere quiet-boot status\|apply\|revert` | Hides the console text between the splash, the login and the session. `apply` backs up the bootloader config first and `revert` restores it. |
| `zere autostart on\|off\|status` | Starts Hyprland after logging in on tty1. Only used when there is no greeter. |

### Other
| Command | What it does |
| --- | --- |
| `zere ai [args]` | Runs the AI command (Gemini CLI by default, `ZERE_AI` changes it). The same as `SUPER+A`. |

## Installer: `./install/install.sh`

| Flag | What it does |
| --- | --- |
| `--dry-run` | Shows what would happen without touching anything. |
| `--profile vm\|desktop\|laptop` | Machine profile (default `desktop`). `laptop` adds battery and power profiles; `vm` uses software rendering. |
| `--yes` | No questions: only the recommended apps. |
| `--no-apps` | Only the essentials. |
| `--all-apps` | Every app in `install/apps.txt` (Steam, Tailscale and the video wallpapers included). |
| `--blocks a,b` | Whole blocks: `daily`, `programming`, `gaming`, `media`, `productivity`, `social`, `terminal`, or `all`. |
| `--apps a,b,c` | Only those keys of `install/apps.txt` (for example `zen,vscode,steam`). |
| `--no-greeter` | Keeps the TTY login (Hyprland then starts through the tty1 autostart). |
| `--with-greeter` | Zere's own login screen. This is the default. |
| `--with-login` | greetd with tuigreet (text login) instead. |
| `--autostart-tty` / `--no-autostart` | Starts Hyprland after the tty1 login, or not. |
| `--no-splash` | Does not install the boot splash. |
| `--no-quiet-boot` | Does not add the quiet-boot kernel parameters. |

With no app flag and a terminal, a menu asks: only the essentials, everything, or blocks (several at once; the presets are `w` work PC, `l` leisure PC, `b` both). What each choice installs is in [INSTALL.md](INSTALL.md).

Other scripts in `install/`:
- `default-apps.sh`: the swayimg config (`Left`/`Right` browse the folder, `e` opens satty) and the default programs for images, video and folders, only where you have not chosen one (an entry in `mimeapps.list`). `DRY=1` only prints.
- `init-user.sh`: runs by itself the first time another user logs in.
- `local-import.sh`: applies a settings file kept outside the repo (`$ZERE_LOCAL`, `.zere-local.age` or `.zere-local`). Never prints values.

## Helper scripts (`compositor/scripts/`)
Most are called by keybinds and the shell. The ones you may run by hand:

| Script | Usage |
| --- | --- |
| `zere-idle` | `run [desktop\|laptop\|vm]` starts hypridle (done at login), `apply` rebuilds its config from Settings > Power and lock, `print` shows it. |
| `zere-night` | `apply\|toggle\|on\|off\|status`: the night light. |
| `zere-nightlight` | `[temperature] [start HH:MM] [stop HH:MM]` |
| `zere-screenshot` | `region-clip\|region-file\|region-edit\|full-file` |
| `zere-record` | `region\|full` |
| `zere-thumbs` (`bin/`) | Wallpaper thumbnails and accent colors; the shell runs it. |

Internal, not for typing: `zere-ipc`, `zere-watch`, `zere-clip-store`, `zere-passwords`, `zere-updates-count` (the bar's updates icon).

## Development: `tools/`
| Command | What it does |
| --- | --- |
| `tools/check.sh` (or `make check`) | Every check: ruff, tests, QML lint, and shellcheck and luacheck when installed. |
| `make test` / `make lint` | Only the tests, or only the linters. |
| `tools/check_packages.py` | Checks that every package the installer names exists in the Arch repos or the AUR (needs network; CI runs it in an Arch container). |
| `tools/gen-install-map.py` | Regenerates [INSTALL.md](INSTALL.md) from the package lists. A test fails if it is out of date. |
| `tools/qml_lint.py` | The QML mistakes that broke the shell before. |
| `tools/bisect-shell.sh` | Finds which module of the shell crashes it at startup. |
| `tools/record-versions.sh` | Records the installed versions of the key packages in `versions.lock`. |
