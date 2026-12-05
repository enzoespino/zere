# Changelog

Project Zere: Hyprland (Lua) + Quickshell on CachyOS. Newest first.

## 0.13.2: boot splash fix, report and retain option, black-waves back
- **Boot splash: the likely cause of the black screen is fixed.** The 0.34 theme script filled its frame list from inside a function without declaring it first, so the list was empty and nothing was drawn. After updating, run `zere splash on` once so the initramfs gets the fixed theme.
- `zere splash doctor` writes a boot report (initramfs contents, units, timeline) to `~/.local/state/zere/splash-report.txt`.
- `zere splash retain on|off`: keep the last splash picture until the login screen draws (experimental, off by default). Settings > Boot has both, plus a "Create report" button.
- `tests/test_plymouth_script.py` catches that kind of mistake; `docs/SPLASH.md` lists the commands.
- `black-waves` is bundled again (it was dropped by mistake in 0.13.1).

## 0.13.1: mini player back, Spotify tray icon hidden
- The Spotify mini player and its setting (Settings > Bar > Media in the bar) are back.
- The Spotify app's own icon in the system tray (right side of the bar) is hidden.
- Wallpapers: the three new ones are now the landscape versions (`solar-burst`, `space-forest`, `red-sun`); `black-waves` is replaced by `space-forest`.

## 0.13.0: notch bar, simpler Bitwarden, boot settings
- Bar style option (Settings > Bar): `Transparent` (as before) or `Notch`: three dark rounded islands (left, center, right) hanging from the top edge, with light text.
- Settings > Boot: boot splash on/off and the minimum time it stays on screen (runs `zere splash ...` in a terminal that asks for sudo).
- Bitwarden panel: the vault list is cached in memory while unlocked, so the panel opens at once and search is instant; each row is the entry name plus one Password button (copies it, pasted once, cleared after 30 s).
- Greeter: a greetd error or a wrong password no longer drops to the "type your user name" prompt; the same user is retried after a short pause. `zere-session` records how each session ended in `~/.local/state/zere/session-exits.log`; `zere doctor` shows the last ones.
- Launcher: the "right-click to pin" hint is gone (an empty pinned grid shows nothing).
- Removed the Spotify mini player from the bar and its setting.
- Wallpapers: only `great-wave` plus three new ones (`black-waves`, `red-sun`, `solar-burst`); the generator script is gone.
- `tools/bisect-shell.sh` uses a private temp file for its log.

## 0.12.1: About shows the installed version
- Settings > About finds the checkout from the zere command, the Hyprland config link, the shell config link or the system copy (before: only the zere command link, which showed "unknown" when it was a copy). Run `zere reload` after updating so the shell re-reads it.

## 0.12.0: login, lock and Bitwarden
- Greeter on every monitor (login on the main one) and a fade from the login into the desktop.
- Lock screen: content-only fade (no flashes), power menu on `SUPER+ESC`.
- `zere greeter fast on|off`: the session starts at boot locked and the lock screen is the login (no black gap). See `docs/ENCRYPTION.md`.
- Bitwarden bar widget: quick-access panel, login with master password + 2FA or with an API key.
- Spotify and a code editor (`SUPER+C`, default `code`) as configurable apps.

## 0.11.0: boot splash on real hardware
- Plymouth theme `zere-k-ripples` (eye animation), lazy frame loading, no progress bar.
- `zere splash on|off|status|test|hold|nvidia-on|nvidia-off`: checks the initramfs, handles NVIDIA early KMS, keeps the splash on screen a minimum time without delaying longer boots.
- `zere quiet-boot` is idempotent and works on rEFInd, Limine, GRUB and systemd-boot; encrypted-disk check in `zere splash status`.

## 0.10.0: updates and migrations
- `zere update` (`--check`, `--set-remote`) against the GitHub repository, `zere migrate` and `migrations/`.
- The installer runs `sync` before finishing, installs apps one by one and lists failures.

## 0.9.0: quality gate and stats daemon
- `tools/check.sh` / `make check`: ruff, unit tests, a QML lint for known Quickshell pitfalls, shellcheck/luacheck/qmllint when installed, CI.
- `zere stats --daemon` keeps the Activity history; line graph and per-component temperatures.

## 0.8.0: first real PC
- `docs/REAL-PC.md`, `install/omarchy-cleanup.sh`, CachyOS detection fixes, pacman hook workaround.
- Notification center removed (pop-ups and do-not-disturb stay), calendar and Activity panels tightened.

## 0.7.0: themes and security pass
- Visual styles (`zere style`: paper, glass, frosted), one dark gray palette with a wallpaper accent, border gap fix.
- Greeter wallpaper directory root-owned, per-user files; `/usr/share/zere` hardened.

## 0.6.0: multi-user and greeter polish
- Several users from one greeter (`/usr/share/zere`, `init-user.sh`), last user straight to the password, per-user wallpaper, icon power buttons, quiet boot.

## 0.5.0: settings and multi-monitor
- Settings app (`SUPER+COMMA`), per-monitor wallpapers, primary monitor, workspaces redesign, night light, auto light/dark, screen recording, bar over fullscreen, `SUPER+A` opens an AI command-line tool in the terminal.

## 0.4.0: login screen
- Own greeter for greetd (cage + Quickshell), tty autostart switch, laptop profile.

## 0.3.0: lock screen and dynamic theme
- Lock screen (ext-session-lock + PAM), wallpapers with a theme from matugen, video wallpapers.

## 0.2.0: shell modules
- Launcher, notifications, OSD, control panel, clipboard history, screenshots, hypridle.

## 0.1.0: foundation
- Hyprland Lua config (defaults, profiles, hosts, settings merge), Quickshell bar (workspaces, clock, volume, network, battery), installer, `zere` CLI.
