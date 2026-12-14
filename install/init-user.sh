#!/usr/bin/env bash
# Zere · first-run setup for the CURRENT user (no sudo needed).
#
# Usage: /usr/share/zere/install/init-user.sh        (the greeter runs it before each login)
#
# Creates only what is missing and never overwrites your files (the one exception: a stock
# Hyprland ~/.config/hypr without Zere is moved aside as hypr.bak.<date>):
#   ~/.config/hypr            -> /usr/share/zere/compositor
#   ~/.config/quickshell/zere -> /usr/share/zere/shell
#   ~/.config/zere/config.lua (profile from /etc/zere/profile) and install.env
#   ~/.local/bin/zere, ~/Pictures/Wallpapers (bundled wallpapers), state folders
# The account that installed Zere from its own git checkout already has links
# to that checkout and is left alone.
set -euo pipefail

SYS=/usr/share/zere
[[ -d "$SYS/compositor" && -d "$SYS/shell" ]] || exit 0

PROFILE="desktop"
[[ -f /etc/zere/profile ]] && PROFILE="$(head -n1 /etc/zere/profile | tr -d '[:space:]')"
[[ "$PROFILE" =~ ^(vm|desktop|laptop)$ ]] || PROFILE="desktop"

link_if_missing() {  # src dst
  [[ -e "$2" || -L "$2" ]] && return 0
  mkdir -p "$(dirname "$2")"
  ln -s "$1" "$2"
}

# A first Hyprland start writes a stock ~/.config/hypr (no Zere inside): move it
# aside (kept as hypr.bak.<date>) so the Zere config takes its place.
if [[ -d "$HOME/.config/hypr" && ! -L "$HOME/.config/hypr" && ! -d "$HOME/.config/hypr/zere" ]]; then
  mv "$HOME/.config/hypr" "$HOME/.config/hypr.bak.$(date +%Y%m%d%H%M%S)"
fi
link_if_missing "$SYS/compositor" "$HOME/.config/hypr"
link_if_missing "$SYS/shell" "$HOME/.config/quickshell/zere"
link_if_missing "$SYS/bin/zere" "$HOME/.local/bin/zere"
link_if_missing "$SYS/bin/zere-theme" "$HOME/.local/bin/zere-theme"
link_if_missing "$SYS/bin/zere-banner" "$HOME/.local/bin/zere-banner"

# Dolphin: build the KDE service cache once (its "Open with" list).
command -v kbuildsycoca6 >/dev/null 2>&1 && XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental >/dev/null 2>&1 || true

# swayimg config and file associations, only where nothing is set yet.
bash "$SYS/install/default-apps.sh" || true

mkdir -p "$HOME/.config/zere" "$HOME/.local/state/zere" "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Screenshots"

if [[ ! -e "$HOME/.config/zere/install.env" ]]; then
  printf 'REPO=%q\nPROFILE=%q\n' "$SYS" "$PROFILE" > "$HOME/.config/zere/install.env"
fi

if [[ ! -e "$HOME/.config/zere/config.lua" ]]; then
  sed "s/^  profile = \".*\",/  profile = \"$PROFILE\",/" "$SYS/config/user.example.lua" > "$HOME/.config/zere/config.lua"
fi

for img in "$SYS"/wallpapers/*.jpg; do
  [[ -e "$img" ]] || continue
  dst="$HOME/Pictures/Wallpapers/$(basename "$img")"
  [[ -e "$dst" ]] || cp "$img" "$dst"
done
