#!/usr/bin/env bash
# Zere · own login screen (greetd + cage + the Quickshell greeter).
#
# Usage: install/greeter.sh on|off|status|wallpaper|fast on|off     (also: zere greeter ...)
#   on         install and enable it (replaces the TTY login on the next boot)
#   off        disable it and go back to the TTY login (turns tty1 autostart back on)
#   status     on | off
#   wallpaper  copy your current wallpaper into the greeter (default picture and your own)
#
# It never touches the bootloader (Limine, rEFInd, GRUB...), so a dual boot
# keeps working. Pass DRY=1 to only print what would happen.
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
. "$REPO/install/lib-omarchy.sh"
GREETER_DIR="/usr/share/zere-greeter"
GREETD_CFG="/etc/greetd/config.toml"
DRY="${DRY:-0}"

say()  { printf '\033[1;36m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
run()  { if [[ "$DRY" == 1 ]]; then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }

# Current wallpaper from the shell state, else the bundled one.
pick_wallpaper() {
  local st="${XDG_STATE_HOME:-$HOME/.local/state}/zere/state.json" w=""
  if [[ -f "$st" ]]; then
    w="$(sed -n 's/.*"wallpaper"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$st" | head -n1)"
  fi
  # Video wallpapers cannot be used: fall back to the bundled image.
  case "${w,,}" in
    *.jpg|*.jpeg|*.png|*.webp) [[ -f "$w" ]] || w="" ;;
    *) w="" ;;
  esac
  [[ -n "$w" ]] || w="$REPO/wallpapers/great-wave.jpg"
  printf '%s' "$w"
}

# The wallpapers directory is root-owned (nobody can plant or replace another
# user's picture); each regular user gets an empty file of its own that only
# that user can overwrite. Re-run after creating a new account.
greeter_wallpaper_files() {
  local d=/var/lib/zere-greeter/wallpapers u
  while IFS=: read -r u _ uid _; do
    [[ "$uid" =~ ^[0-9]+$ ]] && (( uid >= 1000 && uid < 60000 )) || continue
    [[ "$u" =~ ^[a-z_][a-z0-9_-]*$ ]] || continue
    [[ -e "$d/$u.jpg" ]] || run sudo install -o "$u" -m 644 /dev/null "$d/$u.jpg"
    # Profile picture (the shell copies ~/.face here).
    run sudo install -d -o root -g root -m 755 /var/lib/zere-greeter/avatars
    [[ -e "/var/lib/zere-greeter/avatars/$u.png" ]] || run sudo install -o "$u" -m 644 /dev/null "/var/lib/zere-greeter/avatars/$u.png"
  done < <(getent passwd)
}

set_wallpaper() {
  local w; w="$(pick_wallpaper)"
  # Default picture (used for users without their own copy).
  run sudo cp "$w" "$GREETER_DIR/wallpaper.jpg"
  # This user's own copy (the shell refreshes it whenever the wallpaper changes).
  if [[ -d /var/lib/zere-greeter/wallpapers ]] && command -v magick >/dev/null 2>&1; then
    greeter_wallpaper_files
    run sh -c 'magick "$1[0]" -resize 1920x1080^ -quality 85 jpg:- > "$2"' sh "$w" "/var/lib/zere-greeter/wallpapers/$(id -un).jpg"
  fi
  say "Greeter wallpaper: $w"
}

# greetd config. With a user: fast login (that user is started by itself, locked; the Zere lock screen is the login).
write_toml() {
  local toml='[terminal]
vt = 1

[default_session]
command = "/usr/local/bin/zere-greeter-start"
user = "greeter"
'
  if [[ -n ${1:-} ]]; then
    toml+="
[initial_session]
command = \"/usr/local/bin/zere-session --lock\"
user = \"$1\"
"
  fi
  if [[ "$DRY" == 1 ]]; then printf '[dry-run] write %s:\n%s' "$GREETD_CFG" "$toml"
  else printf '%s' "$toml" | sudo tee "$GREETD_CFG" >/dev/null; fi
}

# Second greetd instance on its own console, started on demand from the lock screen ("switch user" for a user
# who has no session yet). Start/stop is allowed for the person sitting at the machine by a polkit rule.
SWITCH_CFG=/etc/greetd/zere-switch.toml
SWITCH_UNIT=/etc/systemd/system/zere-greeter-switch.service
SWITCH_RULE=/etc/polkit-1/rules.d/50-zere-greeter-switch.rules

write_switch() {
  local toml='[terminal]
vt = "next"
switch = true

[default_session]
command = "/usr/local/bin/zere-greeter-start"
user = "greeter"
'
  local greetd_bin; greetd_bin="$(command -v greetd || echo /usr/bin/greetd)"
  local unit="[Unit]
Description=Zere login screen on its own console (switch user from the lock screen)
After=systemd-user-sessions.service

[Service]
Type=idle
ExecStart=$greetd_bin --config $SWITCH_CFG
IgnoreSIGPIPE=no
SendSIGHUP=yes
TimeoutStopSec=30s
KeyringMode=shared
"
  local rule='// Zere: whoever sits at the machine may open the extra login screen (it only shows a login).
polkit.addRule(function(action, subject) {
  if (action.id == "org.freedesktop.systemd1.manage-units" &&
      action.lookup("unit") == "zere-greeter-switch.service" &&
      (action.lookup("verb") == "start" || action.lookup("verb") == "stop") &&
      subject.local && subject.active) {
    return polkit.Result.YES;
  }
});
'
  if [[ "$DRY" == 1 ]]; then
    printf '[dry-run] write %s:\n%s' "$SWITCH_CFG" "$toml"; printf '[dry-run] write %s:\n%s' "$SWITCH_UNIT" "$unit"
    printf '[dry-run] write %s:\n%s' "$SWITCH_RULE" "$rule"
  else
    printf '%s' "$toml" | sudo tee "$SWITCH_CFG" >/dev/null
    printf '%s' "$unit" | sudo tee "$SWITCH_UNIT" >/dev/null
    sudo mkdir -p "$(dirname "$SWITCH_RULE")"
    printf '%s' "$rule" | sudo tee "$SWITCH_RULE" >/dev/null
    sudo systemctl daemon-reload
  fi
}

remove_switch() {
  run sudo systemctl stop zere-greeter-switch.service 2>/dev/null || true
  run sudo rm -f "$SWITCH_CFG" "$SWITCH_UNIT" "$SWITCH_RULE"
  [[ "$DRY" == 1 ]] || sudo systemctl daemon-reload
}

current_fast_user() {
  sed -n '/^\[initial_session\]/,/^\[/ s/^user *= *"\([^"]*\)".*/\1/p' "$GREETD_CFG" 2>/dev/null | head -n1 || true
}

disable_other_dms() {
  for dm in sddm gdm lightdm ly; do
    if systemctl is-enabled "$dm.service" >/dev/null 2>&1; then
      warn "$dm.service is enabled; disabling it in favor of greetd."
      run sudo systemctl disable "$dm.service"
    fi
  done
}

case "${1:-status}" in
  on)
    warn "greetd will replace your current login method on the next boot."
    warn "If it fails: Ctrl+Alt+F3, log in, run 'zere greeter off' (see docs/GREETER.md)."
    run sudo pacman -S --needed --noconfirm greetd cage
    # Every user (not just this one) needs the shared copy to get the Zere config on first login.
    DRY="$DRY" "$REPO/install/sync-system.sh"
    run sudo mkdir -p "$GREETER_DIR"
    run sudo cp -r "$REPO"/greeter/. "$GREETER_DIR/"
    set_wallpaper
    # greetd runs the session command through the login shell as one string, so the
    # greeter launches a single script (also sets the user up on first login).
    SESSION='#!/bin/sh
# Zere: session launcher used by the greeter (written by install/greeter.sh).
# Blank the console (black on black, no cursor) so nothing shows between the greeter and Hyprland.
{ printf "\033[2J\033[H\033[?25l"; setterm -foreground black -background black -cursor off; } 2>/dev/null
# `--lock` (fast login): the desktop starts locked, see `zere greeter fast`.
rt="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
{ d="${XDG_STATE_HOME:-$HOME/.local/state}/zere"; mkdir -p "$d"; printf "%s session start\n" "$(date +%T.%3N)" >> "$d/login-timeline.log"; } 2>/dev/null
if [ "$1" = "--lock" ]; then
  rm -f "$rt/zere-locked"
  : > "$rt/zere-lock-on-start"
  # Fail closed: if the shell has not locked the screen after 30 s (crashed, stuck), end this session so greetd
  # shows the normal login instead of leaving an unlocked desktop.
  [ -n "${XDG_SESSION_ID:-}" ] && { ( sleep 30; [ -e "$rt/zere-locked" ] || loginctl terminate-session "$XDG_SESSION_ID" ) >/dev/null 2>&1 & }
fi
[ -x /usr/share/zere/install/init-user.sh ] && /usr/share/zere/install/init-user.sh >/dev/null 2>&1
uwsm start hyprland.desktop >/dev/null 2>&1
rc=$?
# Keep a short record of how the session ended (exit code, time, newest Hyprland crash report) so an
# unexpected return to the login screen can be explained: see `zere status` / ~/.local/state/zere/session-exits.log
{
  d="${XDG_STATE_HOME:-$HOME/.local/state}/zere"; mkdir -p "$d"
  c="$(ls -t "$HOME"/.cache/hyprland/hyprlandCrashReport*.txt 2>/dev/null | head -n 1)"
  printf "%s exit=%s crash=%s\n" "$(date "+%F %T")" "$rc" "${c:-none}" >> "$d/session-exits.log"
  tail -n 50 "$d/session-exits.log" > "$d/session-exits.log.tmp" && mv "$d/session-exits.log.tmp" "$d/session-exits.log"
} 2>/dev/null
# Logout: keep the console blank until the greeter is back (no text flash).
{ printf "\033[2J\033[H\033[?25l"; setterm -foreground black -background black -cursor off; } 2>/dev/null
exit 0
'
    # Greeter launcher: blanks the console first and keeps cage / Quickshell output off the screen.
    GREETER_START='#!/bin/sh
# Zere: greeter launcher used by greetd (written by install/greeter.sh).
{ printf "\033[2J\033[H\033[?25l"; setterm -foreground black -background black -cursor off; } 2>/dev/null
# cage spans one window across all monitors; the greeter lays itself out (login on the main monitor only).
OPTS="-s"
exec env QT_WAYLAND_DISABLE_WINDOWDECORATION=1 cage $OPTS -- quickshell -p /usr/share/zere-greeter/shell.qml >/var/cache/zere-greeter/greeter.log 2>&1
'
    if [[ "$DRY" == 1 ]]; then
      printf '[dry-run] write /usr/local/bin/zere-session:\n%s' "$SESSION"
      printf '[dry-run] write /usr/local/bin/zere-greeter-start:\n%s' "$GREETER_START"
    else
      printf '%s' "$SESSION" | sudo tee /usr/local/bin/zere-session >/dev/null
      sudo chmod 755 /usr/local/bin/zere-session
      printf '%s' "$GREETER_START" | sudo tee /usr/local/bin/zere-greeter-start >/dev/null
      sudo chmod 755 /usr/local/bin/zere-greeter-start
    fi
    # The greeter remembers the last user here (it runs as the `greeter` user).
    run sudo install -d -o greeter -g greeter -m 755 /var/cache/zere-greeter
    # Per-user wallpapers: each user's shell refreshes a small copy of its
    # wallpaper here so the greeter can show it. Directory: root 755; one file
    # per user, owned by that user (see greeter_wallpaper_files).
    run sudo install -d -o root -g root -m 755 /var/lib/zere-greeter/wallpapers
    run sudo chmod 755 /var/lib/zere-greeter/wallpapers
    greeter_wallpaper_files
    if [[ -e "$GREETD_CFG" ]] && ! grep -q zere-greeter "$GREETD_CFG" 2>/dev/null; then
      run sudo cp "$GREETD_CFG" "${GREETD_CFG}.bak.$(date +%Y%m%d%H%M%S)"
    fi
    # Keep fast login if it was already on.
    fast_user="$(current_fast_user)"
    write_toml "$fast_user"
    write_switch
    disable_other_dms
    run sudo systemctl enable greetd.service
    # The greeter owns the login now: tty1 autostart would only get in the way.
    [[ -x "$REPO/install/autostart.sh" ]] && run "$REPO/install/autostart.sh" off
    # Hide console text between the splash, the greeter and the session (backup made).
    [[ -x "$REPO/install/quiet-boot.sh" && "$DRY" != 1 ]] && "$REPO/install/quiet-boot.sh" apply || true
    say "Zere greeter installed: reboot to see it."
    ;;
  off)
    run sudo systemctl disable greetd.service
    remove_switch
    [[ -x "$REPO/install/autostart.sh" ]] && run "$REPO/install/autostart.sh" on
    say "Greeter disabled. Reboot: log in on tty1 and Hyprland starts by itself."
    ;;
  fast)
    # Fast login: no separate login screen. greetd starts YOUR session at boot, Hyprland and the shell load
    # in the background while the Zere lock screen is already shown; you type the password there and it
    # fades into the running desktop. Needs `zere greeter on` first. The greeter stays for logout / other users.
    # Security: the desktop runs (locked) before you authenticate, and there is a short moment before the lock
    # appears. Use it with an encrypted disk, on a machine nobody else can reach at the power button.
    [[ "$(id -u)" != 0 ]] || { echo "Run as your normal user, not root." >&2; exit 1; }
    case "${2:-status}" in
      on)
        [[ "$("$0" status)" == on ]] || { echo "Run 'zere greeter on' first." >&2; exit 1; }
        # Without disk encryption nothing asks for a password before the desktop starts: say so.
        if ! lsblk -rno TYPE "$(findmnt -no SOURCE / 2>/dev/null | sed 's/\[.*//')" 2>/dev/null | grep -qx crypt; then
          warn "The disk is NOT encrypted: the desktop starts (locked) before any password. Fine on a PC nobody else touches;"
          warn "anyone with physical access can read the disk from a USB in any case. Continuing."
        fi
        write_toml "$(id -un)"
        say "Fast login on for $(id -un). Reboot: the lock screen is the login. Undo: zere greeter fast off" ;;
      off)
        write_toml ""
        say "Fast login off: the greeter asks for the login again." ;;
      *) u="$(current_fast_user)"; if [[ -n $u ]]; then echo "fast login: on ($u)"; else echo "fast login: off"; fi ;;
    esac
    ;;
  wallpaper)
    [[ -d "$GREETER_DIR" ]] || { echo "The greeter is not installed (run: zere greeter on)." >&2; exit 1; }
    set_wallpaper
    ;;
  status)
    if systemctl is-enabled greetd.service >/dev/null 2>&1 && grep -q zere-greeter "$GREETD_CFG" 2>/dev/null; then
      echo on
    else
      echo off
    fi
    ;;
  *)
    echo "Usage: $0 on|off|status|wallpaper|fast on|off" >&2
    exit 2
    ;;
esac
