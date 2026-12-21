#!/usr/bin/env bash
# Zere · default apps for the CURRENT user (no sudo). Idempotent, never overwrites what you set:
#   - ~/.config/swayimg/config (arrows browse the folder, key `e` sends the image to satty) when that file does not
#     exist or is still the first version Zere wrote
#   - file associations, only for types where you have not chosen a default (an entry in mimeapps.list):
#       images -> swayimg, video -> Haruna, folders -> Dolphin
# Called by install.sh and by init-user.sh (so every account gets it).
# DRY=1 only prints.
set -uo pipefail

SYS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DRY="${DRY:-0}"

# swayimg config: written when missing, and refreshed only while it is byte for byte the first version Zere
# wrote (so an edited file is never touched).
SWAYIMG_SRC="$SYS/config/swayimg/config"
SWAYIMG_DST="$CFG/swayimg/config"
SWAYIMG_V1_SHA="6c097daaa5d29ce51292720b772fe798973b7ecb5f3228dba99ca334937b0d54"
if [[ -f "$SWAYIMG_SRC" ]]; then
  write_swayimg=0
  if [[ ! -e "$SWAYIMG_DST" ]]; then
    write_swayimg=1
  elif [[ -f "$SWAYIMG_DST" ]] && command -v sha256sum >/dev/null 2>&1 &&
    [[ "$(sha256sum "$SWAYIMG_DST" | cut -d' ' -f1)" == "$SWAYIMG_V1_SHA" ]]; then
    write_swayimg=1
  fi
  if [[ "$write_swayimg" == 1 ]]; then
    if [[ "$DRY" == 1 ]]; then echo "[dry-run] write $SWAYIMG_DST"; else
      mkdir -p "$CFG/swayimg" && cp "$SWAYIMG_SRC" "$SWAYIMG_DST"
    fi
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

# Did the user (or an app's "always open with") pick a default for this type? Only an explicit entry in
# mimeapps.list counts. `xdg-mime query default` is not used for this: with no entry it still answers with
# whatever app happens to list the type (UltiMaker Cura claims image/png), so swayimg was never set.
has_default() {  # type
  local f="$CFG/mimeapps.list"
  [[ -f "$f" ]] || return 1
  awk -v t="$1" '/^\[/ { s = ($0 == "[Default Applications]") } s && index($0, t "=") == 1 && length($0) > length(t) + 1 { f = 1 } END { exit !f }' "$f"
}

assoc() {  # desktop-file type...
  local desktop="$1" t
  shift
  app_exists "$desktop" || return 0
  for t in "$@"; do
    has_default "$t" && continue
    if [[ "$DRY" == 1 ]]; then echo "[dry-run] xdg-mime default $desktop $t"; else xdg-mime default "$desktop" "$t"; fi
  done
}

assoc swayimg.desktop image/png image/jpeg image/webp image/gif image/bmp image/avif image/svg+xml image/tiff
assoc org.kde.haruna.desktop video/mp4 video/x-matroska video/webm video/quicktime video/x-msvideo video/mpeg
assoc org.kde.dolphin.desktop inode/directory
exit 0
