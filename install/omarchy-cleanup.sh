#!/usr/bin/env bash
# Project Zere · moves a previous Omarchy setup out of the way. CachyOS only.
#
# Usage:  ./install/omarchy-cleanup.sh            show what would be done (changes nothing)
#         ./install/omarchy-cleanup.sh --apply    do it
#         ./install/omarchy-cleanup.sh --apply --remove-packages   also offer to uninstall omarchy-* packages
#
# It NEVER deletes your data: user configs are MOVED to ~/zere-backup-<date>/ and
# every line it comments out of your shell startup files is kept in a .bak copy.
# Run it BEFORE install/install.sh. Not touched: documents, browsers' profiles,
# the bootloader, Windows, your packages other than omarchy-*.
set -euo pipefail

APPLY=0; REMOVE=0
for a in "$@"; do
  case "$a" in
    --apply) APPLY=1 ;;
    --remove-packages) REMOVE=1 ;;
    -h|--help) sed -n '2,12p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "Unknown option: $a" >&2; exit 2 ;;
  esac
done

say()  { printf '\033[1;36m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
act()  { if (( APPLY )); then "$@"; else printf '[dry-run] %s\n' "$*"; fi; }
[[ $EUID -ne 0 ]] || { echo "Do not run this as root." >&2; exit 1; }

BAK="$HOME/zere-backup-$(date +%Y%m%d-%H%M%S)"
say "Backup folder: $BAK"
act mkdir -p "$BAK"

# 1. User folders Omarchy owns. Zere replaces hypr; the rest are programs Zere does not use.
MOVE=(
  "$HOME/.local/share/omarchy"
  "$HOME/.config/omarchy"
  "$HOME/.config/waybar"
  "$HOME/.config/mako"
  "$HOME/.config/walker"
  "$HOME/.config/elephant"
  "$HOME/.config/swayosd"
  "$HOME/.config/uwsm"
)
for d in "${MOVE[@]}"; do
  if [[ -e "$d" || -L "$d" ]]; then
    say "Move $d"
    act mv "$d" "$BAK/$(echo "${d#$HOME/}" | tr / _)"
  fi
done
# ~/.config/hypr is backed up by install.sh itself (hypr.bak.<date>).

# 2. Shell startup files that source Omarchy: comment those lines (a .bak copy stays).
for f in "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile" "$HOME/.zshrc" "$HOME/.config/fish/config.fish"; do
  [[ -f "$f" ]] || continue
  if grep -qi omarchy "$f"; then
    say "Comment the Omarchy lines in $f (copy: $f.zere-bak)"
    act cp -n "$f" "$f.zere-bak"
    act sed -i '/omarchy/I s/^/# (disabled by Zere) /' "$f"
  fi
done

# 3. Packages named omarchy-* (Omarchy ships a few, e.g. its keyring). Ask before removing.
mapfile -t PK < <(pacman -Qq 2>/dev/null | grep -i '^omarchy' || true)
if (( ${#PK[@]} )); then
  say "Omarchy packages installed: ${PK[*]}"
  # Anything that mentions the bootloader is never offered for removal.
  SAFE=(); for x in "${PK[@]}"; do [[ "$x" == *limine* || "$x" == *boot* ]] && warn "Keeping $x (boot related: remove it only when you know the bootloader does not need it)" || SAFE+=("$x"); done
  if (( REMOVE && APPLY && ${#SAFE[@]} )); then
    echo "Some of these (omarchy-settings, omarchy) may own files like /etc/os-release or the SDDM config: remove them only after Zere works."
    read -rp "Remove ${SAFE[*]} with pacman -Rns? [y/N] " ans
    if [[ "$ans" =~ ^[Yy]$ ]]; then sudo pacman -Rns "${SAFE[@]}"; else echo "Left installed."; fi
  else
    echo "   (not removed; re-run with --apply --remove-packages to be asked)"
  fi
fi

# 4. Things this script only reports.
echo
say "To check by hand (not changed here):"
grep -n -i "omarchy" /etc/pacman.conf 2>/dev/null | sed 's/^/   \/etc\/pacman.conf: /' || true
ls /etc/sddm.conf.d 2>/dev/null | sed 's/^/   \/etc\/sddm.conf.d\//' || true
echo "   Zere's installer turns the other login managers off (SDDM...) when you pass --with-greeter (the default)."
(( APPLY )) || warn "Nothing was changed: this was a dry run. Add --apply to do it."
