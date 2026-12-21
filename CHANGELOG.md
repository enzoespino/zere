# Changelog

Zere: Hyprland (Lua) + Quickshell on CachyOS. Newest first.

## 1.0.0: first stable release
The 0.15.1 feature set, declared stable after a last review. Changes made in the review:
- **README redesigned**: logo header, version/CachyOS/Hyprland/Quickshell badges, features, collapsible install, what gets installed and basic commands. Screenshots go in `docs/screenshots/` (see the file names in the README gallery).
- **`tools/capture-screenshots.sh`**: guided capture of the README screenshots on a Zere session (opens each part of the shell and saves a PNG per step).
- **Fix: wallpaper picker cards.** They did not have rounded corners and the accent frame was hidden: `Rectangle { clip: true }` ignores the radius and the picture covered the border. The picture is now a `ClippingRectangle` (rounded) with the accent-colored frame drawn above it.
- **One accent for the picker and the theme.** The theme used matugen's source color while the wallpaper picker showed its own, so they could disagree (blue folders for a picture the picker showed in white). `zere-theme` now takes the accent the picker shows (`ZERE_WALLPAPER` passed by the shell, or the first wallpaper in `state.json` when run by hand). A gray picture gets a near-white accent (near-black on light styles) and gray folders. A manual accent still wins; matugen stays as the fallback for pictures without a thumbnail.
- **Fix: PNG files opened with Cura.** `install/default-apps.sh` skipped a file type when `xdg-mime query default` answered anything, but with no default chosen that command answers with whatever app lists the type (UltiMaker Cura lists image/png), so swayimg was never set. Now only an explicit entry in `mimeapps.list` counts as the user's choice.
- **swayimg: arrows browse the folder.** The config Zere writes now sets `[list] all = yes` (opening one image loads its whole folder) and `Left`/`Right` to previous/next image, next to `e` for satty. Images and GIFs only, swayimg does not play video. An existing `~/.config/swayimg/config` is replaced only while it is still byte for byte the first version Zere wrote; an edited one is never touched.
- **Notch bar style removed for now** (the "Bar style" option in Settings and `Island.qml`). The bar is the transparent one only; a `bar_style` key left in an old `settings.json` is ignored. The idea is on the roadmap.
- **Mouse cursor: Bibata Modern Classic** (dark), from the AUR (`bibata-cursor-theme-bin`, new `install/packages-aur-base.txt`). Set for Hyprland, Xwayland and GTK apps; `cursor_theme` and `cursor_size` in `~/.config/zere/config.lua` change it. Icons stay on Papirus (folder color follows the accent). Kora was checked and left out: it only has two fixed folder colors.
- **Fix: the shell did not load** ("Config reload failed ... ShellState.qml: Expected token `)'"). A log message in `ShellState.qml` had double quotes inside a double-quoted string (added when the video wallpaper app was renamed). Fixed, and `tools/qml_lint.py` now flags that mistake in `console.*` and `dbg()` messages.
- **Unlocking no longer shows a black gap** (fast login): after the password the lock screen stays up, content faded, until the desktop wallpaper has been drawn on every screen (at most 4 s), and only then unlocks. The cause of the black screen was not measured on real hardware, so this is also logged: `~/.local/state/zere/login-timeline.log` records session start, lock, password accepted and unlock (with how long it waited).
- **Fast login fails closed:** `zere-session --lock` starts a 30 s watchdog; if the shell has not locked the screen by then, the session is ended and greetd shows the normal login. Run `zere greeter on` once to update `/usr/local/bin/zere-session`.
- **`zere upgrade` now says when a restart is needed** (the running kernel's modules are gone, or Hyprland was replaced under a running session), the same check Omarchy does after its updates.
- The `zere-greeter-switch.service` polkit rule now allows only `start` and `stop` of that one unit, for the local active session.
- **`zere update` updates everything** (Zere, then the full system upgrade), and `zere update --system` only Zere itself (it used to be the other way round). The updates dropdown now has three buttons: Update all, Update system, Update Zere.
- **App blocks.** The installer now asks one question: only the essentials, everything, or choose **blocks** (Daily, Programming, Gaming, Media and creative, Productivity, Social, Terminal and extras), several at once, with presets for a work PC (`w`), a leisure PC (`l`) or both (`b`). Also `--blocks programming,gaming`. New apps: **Heroic Games Launcher** (Gaming), **virt-manager with QEMU/KVM** (Programming; it prints the libvirt commands to run), **UltiMaker Cura** (Media, AUR `cura-bin`: there is no repository package called `ultimaker-cura`). Obsidian and Docker were already there.
- **Modern CLI tools** (`install/packages-cli.txt`, installed one by one so a wrong name skips only that tool): `paru eza bat zoxide fd ripgrep dust duf procs btop tealdeer git-delta sd xh yazi television fzf atuin lazygit lazydocker fastfetch`, then `tldr --update`. A managed `zere cli` block in `config.fish` sets up zoxide (`cd`), atuin, fzf, the aliases (`ls ll lt cat find grep du df ps top man sed curl`), the abbreviations `lg ld ff` and the `y` wrapper for yazi (it `cd`s where you quit). Every line is guarded with `type -q`, so a missing tool leaves the classic command alone. `tv` is television's own command, so it has no abbreviation. git gets `delta` as pager (side by side, navigate) and lazygit gets `git.pagers` with `delta --dark --paging=never`, **only where nothing was configured**.
- **Settings > Power and lock** (new): lock when idle (on/off and minutes), what happens once locked (**turn the screen off** after N minutes, or **keep the lock screen on**), and on laptops suspend. They apply right away: the new `compositor/scripts/zere-idle` rebuilds the hypridle config from Settings and restarts hypridle; until you change something, the shipped `hypridle*.conf` are used as before (5 min lock, 10 min screen off, laptops suspend at 15). The keep-awake coffee button still switches all of it off while it is on.
- **Settings > Monitors, redone.** A map where you **drag each screen** to place it, as in Windows: the dragged screen shows a ghost and snaps to the side of the nearest one (never overlapping, aligned to the start, end or centre of its neighbour). Click a screen to edit it: resolution chips, then the refresh rates that resolution offers, scale, "put the bar on this screen", "arrange automatically" and reset. Resolution, refresh rate and scale changes ask **"Keep these display settings?"** and go back by themselves after 12 s, so a bad mode can never leave you with a black screen. Dropping a screen pins the position of all of them, with the layout's top-left corner at 0,0. Rotation is not offered: the `transform` key of `hl.monitor` is not confirmed in the Lua API. The snapping maths lives in `shell/settings/monitorSnap.js` and has its own tests.
- **More tests for "works on other PCs"**: the Lua config now loads for the desktop, laptop and vm profiles, NVIDIA / AMD / Intel settings, one, two and three monitor layouts and a broken `config.lua`; `tests/test_installer_profiles.py` runs the installer in `--dry-run` for every profile and option set as a normal user (dry runs must write nothing). `docs/TESTING.md` says what is covered and what only a real machine can check.
- **LibreOffice removed** from the Productivity block (Obsidian and Zathura stay).
- **`AGENTS.md` removed.** Its project rules now live in `CONTRIBUTING.md` (new "Target" section: CachyOS only, Hyprland >= 0.55, Quickshell 0.3.x, do not assume the Lua API); the rest was already there.
- **Commands renamed and swapped** (`docs/COMMANDS.md` lists every command and flag, and a test keeps it in step with `bin/zere`): `zere update` now updates the **system and apps** (repos, AUR, flatpak) and takes no flags; `zere upgrade` updates **Zere itself** and takes `--check` and `--set-remote URL` (the old `--system` is gone); `zere doctor` is now `zere status` (`zere splash doctor` keeps its name); `zere updates-count` is removed as a command, because the bar's updates icon needs the count, so that logic lives in the internal helper `compositor/scripts/zere-updates-count`. The updates menu has two buttons: Update system (`zere update`) and Update Zere (`zere upgrade`). `install/omarchy-cleanup.sh` is deleted (`lib-omarchy.sh`, which only makes pacman work while an old Omarchy hook is still installed, stays).
- **No more separate app flags.** `--with-steam`, `--with-tailscale` and `--with-video-wallpaper` are gone (using them is an error): Steam was already in the Gaming block, and **Video and GIF wallpapers** (mpv + mpvpaper, always muted) and **Tailscale** are now apps in the Media and Terminal blocks. So "everything" (menu option 2, `--all-apps`, all blocks) installs all of it, and to choose you pick blocks or `--apps`. Choosing Tailscale enables `tailscaled` (and allows `tailscale0` in the firewall).
- **Package cleanup.** Removed: `thefuck` (and its fish block; older installs get the block deleted on the next run), `mpv` as an app (it still installs with `--with-video-wallpaper`, where mpvpaper needs it; video wallpapers always play without sound), `rbw`, `spotify-player` (nothing used it: the bar's Spotify plugin talks to the player through MPRIS), `ollama`. A package now lives in **one list only** (a test enforces it): `btop` left the base list (it stays in the terminal tools), `brightnessctl` left the laptop list, `ffmpeg` left the video list, `ripgrep`, `fd` and `lazygit` left the LazyVim row, and `lazydocker` moved from the terminal tools to the Docker row. Added to the base: `ufw`, `fwupd`, `easyeffects`, `pavucontrol`, `7zip`, `ffmpeg`; to the terminal tools: `jq`, `go-yq` (the Go `yq`, the Arch package called `yq` is another tool) and `mise`. **btrfs root only:** `snapper` and `btrfs-assistant`, and snapper's root config is created when there is none (`zere update` already takes a snapper snapshot before updating). **Firewall:** `ufw` is enabled with nothing in and everything out, **only when it was not active before** (an existing setup is left alone); with Tailscale it also allows `tailscale0`. Open a port later with `sudo ufw allow <port>`.
- **Default apps.** `swayimg` (images), `satty` (annotation), **Haruna** (daily video) and **VLC** (second player and conversions) are now installed in the base, next to Dolphin (graphical files) and yazi (terminal files). `install/default-apps.sh` (run by the installer and for every account at first login) writes `~/.config/swayimg/config` with `e = exec satty --filename "%"` (press `e` in swayimg to annotate the image) and sets file associations (images to swayimg, video to Haruna, folders to Dolphin) **only for types that have no default yet**; an existing swayimg config is never touched. swayimg and VLC are no longer in the optional Media block. `xdg-utils` added for `xdg-mime`.
- **CI rebuilt** (`.github/workflows/ci.yml`), seven jobs on every push, pull request, tag and once a week: `check` (the whole of `tools/check.sh`), `shell` (shellcheck at warning level and `fish --no-execute` on fish files), `lua` (syntax, luacheck and the config loaded against a fake Hyprland), `qml` (`qml_lint.py` plus qmllint as a report), `python` (ruff and the tests, warnings as errors, with Node and ImageMagick), `packages` (in an Arch container: every package the installer names must exist in the repositories or the AUR, via `tools/check_packages.py`; this is the check that would have caught `ultimaker-cura`) and `release` (VERSION matches the changelog and the tag, no secrets or personal paths). New tests: `tests/test_lua_config.py` (loads every compositor module against a fake `hl` and fails if `errors.log` gets anything; it also proves a broken module is reported), `tests/test_check_packages.py`, `tests/test_release.py`.
- **Wallpaper picker, cleaner:** only the name is shown (no counter, no key hints, no screen buttons), in a modern font (Inter, installed with the base list) and in **that picture's own accent color**; each card has a thin border in the same color. A pick applies to **all** monitors; the keys `1`, `2`, `3`... aim the next pick at one monitor (a small tag shows which) and the same key again goes back to all. `bin/zere-thumbs` now also computes each picture's accent (a vivid, readable color from the thumbnail) into `accents.tsv`.
- **Terminal banner:** `wm` is gone; it now shows CPU, GPU(s), RAM used/total, the disk the system runs from (used / size, percent) and the local IP.
- **Installer lists:** `thefuck` is part of the base (the `fuck` alias is added to fish in its own managed block). Visual Studio Code is now only the Microsoft build (`visual-studio-code-bin`, recommended, opened by `SUPER+C`); the open-source `code` entry is gone. Telegram and Discord are removed, Vesktop stays as the only Discord client. New **LazyVim** app (recommended): `neovim`, `ripgrep`, `fd`, `lazygit`, `tree-sitter-cli`, `nodejs`, `npm`, `gcc`, and the official starter cloned into `~/.config/nvim` only if that folder does not exist.
- **`docs/INSTALL.md`:** a visual map (diagrams and tables) of what each installer option puts on the machine, generated from the real lists by `tools/gen-install-map.py`; a test fails if it is out of date. Linked from the README.
- Dead code removed: the no-op `setMode` / `toggleMode` (and the `theme toggle` IPC call), and the unused glass-tuning setters and timer in `ShellState`. A `blur_size` / `glass_alpha` already saved in `state.json` is still honored.
- `docs/ROADMAP.md` rewritten for what comes after 1.0 (it still listed finished items); the IPC docs line fixed.
- Reviewed and left as they are: state files live in a `chmod 700` directory (calendar links and the Bitwarden server URL are private), the system copy in `/usr/share/zere` is root-owned and not group/other writable, temp files use `mktemp`, no `eval` or `curl | sh`, and QML passes values to `sh -c` as arguments, not by concatenation.
- Not run here: `shellcheck`, `luacheck`, `qmllint` (not installed in this environment); GitHub Actions or `make check` on the PC cover them.

## 0.15.1: fix the config error from 0.15.0
- `render.cm_fs_passthrough` does not exist in Hyprland 0.57 and showed a red "unknown config key" box after reloading. Removed; `render.cm_auto_hdr` (accepted) stays. Lesson recorded in `appearance.lua`: an unknown key is reported by Hyprland, not raised, so `pcall` cannot protect against it.

## 0.15.0: window-alone fullscreen, Bitwarden copy fix, bar spacing
- **`SUPER+F` is now "window alone"**: Hyprland's maximized mode. The other windows of the workspace are covered, and the gaps, the wallpaper edges and the top bar stay. **`SUPER+SHIFT+F` is real fullscreen** (no bar, direct scanout) for games. The "Bar over fullscreen" setting is gone: the bar is always on the Top layer, so it shows with `SUPER+F` and hides in real fullscreen.
- **HDR black screen:** some apps (Obsidian, VS Code) made Hyprland switch the output to HDR when they went fullscreen, blanking the screen for seconds. `render.cm_auto_hdr` is now off (`render.cm_fs_passthrough` was also set here, but it does not exist: fixed in 0.15.1). `SUPER+F` avoids the switch altogether. If you ever want HDR for a game, turn it on for the session with `hyprctl keyword render:cm_auto_hdr 1` (not verified on the Lua config).
- **Bitwarden: Password now lands on the clipboard.** The old `wl-copy --paste-once` entry was consumed by the clipboard-history watcher before you could paste. It now uses a normal copy flagged `--sensitive` (the history skips it; older wl-clipboard falls back to a plain copy), works for any number of Ctrl+V, and clears after 30 s only if the clipboard still holds it. Done by `ShellState.copySecret`, so it survives the dropdown closing.
- **Wallpaper picker:** the live preview is gone. The cards keep their look over the dimmed, blurred desktop, and the wallpaper changes only when you pick one.
- **Top bar:** the icons right of the date (weather, updates) now sit in the same 32 px cells as the toggles on the left (night light, notifications...), with no extra spacing. The updates icon still shows only when there are updates.

## 0.14.0: Zere, wallpaper picker, lock-screen user switch
- **The project is now called Zere** (it was "Project Zere"). Texts, docs, the folder and tarball names (`zere-vX.Y.Z.tar.gz`) and the repository URL in the docs change; the `zere` command and every internal path (`~/.config/zere`, `/usr/share/zere`, `zere-session`) stay as they were, so nothing on an installed machine needs redoing.
- **Wallpaper picker:** 16:9 cards over a live preview of the wallpaper it would apply, a mark on the one in use, it opens on that one, Home/End/R (random) keys, "Open folder", and a position counter. Cards use cached 480x270 thumbnails made by the new `bin/zere-thumbs` (at start and on open; ~0.1 s when nothing changed), so it opens instantly; the full picture loads for the preview only after you rest on a card. Fewer cards are built at once (7 instead of 11).
- **Lock screen:** Suspend removed from its power menu (laptops still suspend on idle through hypridle). The other users of the machine are listed bottom-left like on the login screen: click one to jump to their session, or, if they have none, to open a login screen on its own console (`zere-greeter-switch.service`, installed by `zere greeter on`, with a polkit rule). Untested on real hardware.
- **Wallpapers:** only `great-wave` stays of the old set; nine new ones (`wave-lines`, `topo-dark`, `koi-maple`, `balloon-sky`, `neon-purple`, `cerberus`, `crimson-blade`, `mecha-lines-light`, `mecha-lines-red`, all 2560x1440). Their licenses are not recorded; see `wallpapers/README.md` before making the repository public.
- `tests/test_thumbs.py`; the thumbnail tool is linked by the installer (an installed machine finds it next to `zere` without reinstalling).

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
