#!/usr/bin/env bash
# Guided capture of the README screenshots, run on your own PC inside a Zere session.
# Opens each part of the shell, waits, and saves a PNG of the focused monitor with grim.
# Usage: tools/capture-screenshots.sh [output-dir]   (default: docs/screenshots)
set -u

out="${1:-$(cd "$(dirname "$0")/.." && pwd)/docs/screenshots}"
ipc="$HOME/.config/hypr/scripts/zere-ipc"
mkdir -p "$out"

for t in grim hyprctl jq; do
  command -v "$t" >/dev/null 2>&1 || { echo "missing: $t" >&2; exit 1; }
done
[ -x "$ipc" ] || { echo "zere-ipc not found: run this inside a Zere session" >&2; exit 1; }

# Name of the focused monitor, so the shot is one screen and not both glued together.
mon="$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name' | head -n1)"
[ -n "$mon" ] || { echo "could not find the focused monitor" >&2; exit 1; }

snap() { # name
  grim -o "$mon" "$out/$1.png" && echo "saved $out/$1.png"
}

ask() { # message
  printf '%s\nPress Enter when ready (or type s to skip): ' "$1"
  read -r a
  [ "$a" = "s" ] && return 1
  return 0
}

echo "Capturing on monitor $mon into $out"
echo "Tip: close extra windows first. Notifications you do not want to show will be captured too."

ask "1/6 desktop: leave the desktop clean (wallpaper, bar, one or two windows)." && { sleep 1; snap desktop; }

if ask "2/6 launcher: it will open by itself."; then
  "$ipc" launcher toggle; sleep 1.2; snap launcher; "$ipc" launcher toggle
fi

if ask "3/6 wallpaper picker: it will open by itself."; then
  "$ipc" wallpaper toggle; sleep 1.5; snap wallpaper-picker; "$ipc" wallpaper toggle
fi

if ask "4/6 settings: open Settings with SUPER+, on the page you want to show, then come back."; then
  sleep 1; snap settings
fi

if ask "5/6 lock screen: it will lock for 5 seconds (type your password to return)."; then
  ( sleep 4; snap lock ) &
  "$ipc" session lock
  wait
fi

ask "6/6 terminal: open a terminal showing the Zere banner (fastfetch)." && { sleep 1; snap terminal; }

echo
echo "Done. Check the images, then: git add docs/screenshots && git commit"
echo "The login screen (greeter.png) cannot be captured from inside the session: take a photo of it."
