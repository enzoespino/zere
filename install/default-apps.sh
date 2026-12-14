#!/usr/bin/env bash
# Zere · default apps for the CURRENT user (no sudo). Idempotent, never overwrites what you set:
#   - ~/.config/swayimg/config (key `e` sends the image to satty) when that file does not exist
#   - file associations, only for types that have no default yet:
#       images -> swayimg, video -> Haruna, folders -> Dolphin
# Called by install.sh and by init-user.sh (so every account gets it).
# DRY=1 only prints.
set -uo pipefail

SYS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DRY="${DRY:-0}"

if [[ ! -e "$CFG/swayimg/config" && -f "$SYS/config/swayimg/config" ]]; then
  if [[ "$DRY" == 1 ]]; then echo "[dry-run] write $CFG/swayimg/config"; else
    mkdir -p "$CFG/swayimg" && cp "$SYS/config/swayimg/config" "$CFG/swayimg/config"
  fi
fi

command -v xdg-mime >/dev/null 2>&1 || exit 0

app_exists() {
  local d
  for d in /usr/share/applications "${XDG_DATA_HOME:-$HOME/.local/share}/applications"; do
    [[ -e "$d/$1" ]] && return 0
  done
  return 1
}

assoc() {  # desktop-file type...
  local desktop="$1" t cur
  shift
  app_exists "$desktop" || return 0
  for t in "$@"; do
    cur="$(xdg-mime query default "$t" 2>/dev/null)"
    [[ -n "$cur" ]] && continue
    if [[ "$DRY" == 1 ]]; then echo "[dry-run] xdg-mime default $desktop $t"; else xdg-mime default "$desktop" "$t"; fi
  done
}

assoc swayimg.desktop image/png image/jpeg image/webp image/gif image/bmp image/avif image/svg+xml image/tiff
assoc org.kde.haruna.desktop video/mp4 video/x-matroska video/webm video/quicktime video/x-msvideo video/mpeg
assoc org.kde.dolphin.desktop inode/directory
exit 0
