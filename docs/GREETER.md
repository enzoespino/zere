# Zere greeter (own login screen)

An optional login screen written in Quickshell, in the same simple style as the
lock screen: blurred wallpaper, a big clock, a transparent password field with
animated dots, and small power buttons at the bottom right.

## How it works
- `greetd` is the login daemon. It runs this command as the `greeter` user:
  `env QT_WAYLAND_DISABLE_WINDOWDECORATION=1 cage -s -- quickshell -p /usr/share/zere-greeter/shell.qml` (the variable hides Qt's own title bar, since cage draws none)
- `cage` is a tiny kiosk Wayland compositor: it shows the greeter fullscreen.
- The greeter talks to greetd through `Quickshell.Services.Greetd`: it asks for a
  user, passes PAM prompts through (password), and when authentication succeeds
  it launches `uwsm start hyprland.desktop`.
- The last user is remembered in `/var/cache/zere-greeter/last-user`; when it
  exists the greeter goes straight to the password prompt (press Escape or click
  the name to change user).
- The greeter is self-contained (`greeter/GreeterTheme.qml`): it runs before any
  session exists, so it cannot use your wallpaper or palette. The wallpaper is
  copied to `/usr/share/zere-greeter/wallpaper.jpg` (great-wave by default; replace
  that file to change it).

## Users and wallpapers
- The greeter lists the login users (`getent passwd`, uid >= 1000, real shell) and
  goes straight to the password of the last user who logged in (or the first one).
  Other users appear bottom-left, discreet; click one to switch.
  With no users found it falls back to typing a user name.
- Each user's wallpaper: the shell copies a small still of that user's wallpaper to
  `/var/lib/zere-greeter/wallpapers/<user>.jpg` (needs `imagemagick`; the folder is
  created by `zere greeter on`). The greeter blurs it and cross-fades when you switch
  user. Users who never opened the shell fall back to `/usr/share/zere-greeter/wallpaper.jpg`.
- Power buttons (reboot, shut down) are icons at the bottom right. There is no suspend button: on NVIDIA, suspend/resume is a common cause of Hyprland crashes.

## Switching user from the lock screen
The other users of the machine are listed bottom-left on the lock screen too, in the same place and style as here.
- A user who is already logged in: click the name and the machine jumps to their session (`loginctl activate`).
- A user with no session yet: click the name and a second login screen opens on its own console
  (`zere-greeter-switch.service`, a second greetd that `zere greeter on` installs together with a polkit rule that lets
  whoever sits at the machine start it). Log in there; your own session stays locked on its console, and you come back
  to it with Ctrl+Alt+F1 (or the console it is on).
- Without `zere greeter on` the lock screen says "Run: zere greeter on".
- It uses greetd's `[terminal] switch = true` option; if your greetd rejects it, remove that line from `/etc/greetd/zere-switch.toml`. Untested on real hardware so far.

## Install
The greeter is the **default** of the installer (`--no-greeter` skips it). On a machine
that is already installed you do not need to run the installer again:
```
zere greeter on        # install and enable (VM snapshot first); reboot to see it
zere greeter off       # back to the TTY login (turns tty1 autostart back on)
zere greeter wallpaper # use your current wallpaper in the greeter
zere greeter status
```
Or, as part of a full install:
```
./install/install.sh --profile <vm|desktop|laptop>
```
This installs `greetd` and `cage`, copies `greeter/` to `/usr/share/zere-greeter`,
writes `/etc/greetd/config.toml` (the old one is backed up as `.bak.<date>`),
disables other display managers and enables `greetd.service`. Reboot to see it.
Take a VM snapshot first: it replaces your current login method.
`--with-login` installs the plain text greeter (tuigreet) instead.

## Going back to the TTY login
From another TTY (Ctrl+Alt+F3, log in there):
```
zere greeter off     # or: sudo systemctl disable greetd
sudo reboot
```
Then start the session as before with `uwsm start hyprland.desktop`. To restore
the old greetd config: `sudo cp /etc/greetd/config.toml.bak.<date> /etc/greetd/config.toml`.

## If the screen is black or stuck
- Error `Greeter is not a type`: `greeter/qmldir` must list every type. Quick fix on an installed system: `sudo cp ~/zere/greeter/qmldir /usr/share/zere-greeter/ && sudo systemctl restart greetd`.
- Ctrl+Alt+F3 (or F2) gives a text login. Check `journalctl -u greetd -b`.
- Quick fallback to tuigreet: put `command = "tuigreet --cmd 'uwsm start hyprland.desktop'"`
  in `/etc/greetd/config.toml` under `[default_session]` and restart greetd.

## Not verified yet
The greeter was written against the Quickshell 0.3 Greetd documentation and has
not been run. Things to check: that the window is fullscreen under cage, the
JetBrainsMono Nerd Font being available to the `greeter` user, and the
authentication retry after a wrong password.

## Several users
Each account keeps its own settings, but every account starts with the same Zere setup.
`install.sh` (and `zere sync-system`) copy the repo to `/usr/share/zere`; the greeter runs
`/usr/share/zere/install/init-user.sh` before starting a session, which creates the missing
links (`~/.config/hypr`, `~/.config/quickshell/zere`), `~/.config/zere/config.lua` (profile from
`/etc/zere/profile`) and the bundled wallpapers for that user. Nothing that exists is overwritten.
Run `zere sync-system` after updating the repo so new users get the latest version.

## Notes
- `Tab` / `Shift+Tab` on the password prompt switch to the next / previous user.
- greetd runs the launch command through the user's login shell as a single joined string
  (quoting is lost; the user's shell may be fish), so the greeter launches one script,
  `/usr/local/bin/zere-session`. A bracket error such as "`[: missing ]`" on the console after
  typing the password means the old inline command is still installed: run `zere greeter on` again.

## When a session ends by itself

`/usr/local/bin/zere-session` appends one line per session to `~/.local/state/zere/session-exits.log`: time, exit code of
`uwsm start` and the newest Hyprland crash report (`~/.cache/hyprland/hyprlandCrashReport*.txt`). `zere status` prints the last
five. A crash report next to a return to the login screen means Hyprland crashed (on NVIDIA, check suspend/resume first);
`exit=0` and no report means the session was closed on purpose (logout, `hyprctl dispatch exit`).

## Fast login (`zere greeter fast on`)

Instead of the greetd login screen, greetd starts your session by itself at boot and the desktop loads **already locked**. The Zere lock screen is the login: you type the password there and the content fades into a desktop that is already running, so there is no black gap after the password. Undo with `zere greeter fast off`; the normal greeter is still used after a logout.

How it behaves, and the security trade-off:

- The lock is Wayland's `ext-session-lock`, enforced by Hyprland: if the shell dies while locked, the screen stays locked.
- **Before the shell locks** (the first seconds after boot) Hyprland is running and its shortcuts work. If the shell has not locked after 30 s, `zere-session` ends the session and greetd shows the normal login (fail closed).
- After the password, the lock stays up until the wallpaper of every screen is drawn (at most 4 s), then unlocks.
- `~/.local/state/zere/login-timeline.log` records session start, lock, password accepted and unlock, to see where the seconds go.
- Without an encrypted disk this is only convenience: anyone with the PC in hand can read the disk. With LUKS the disk password is the real login (see `docs/ENCRYPTION.md`).
- Run `zere greeter on` once after updating so `/usr/local/bin/zere-session` gets the watchdog.
