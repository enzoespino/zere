#!/usr/bin/env bash
# Project Zere · system copy shared by every user of this machine.
#
# Usage: install/sync-system.sh [profile]      (also: zere sync-system)
#
# Copies this repository to /usr/share/zere and records the machine profile in
# /etc/zere/profile. Other users get their own links to that copy the first time
# they log in (install/init-user.sh, run by the greeter), so every account starts
# with the same Zere setup and then keeps its own settings in its own home.
# Run it again after updating the repo (install.sh and `zere update` do it for you).
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
SYS=/usr/share/zere
PROFILE="${1:-}"
if [[ -z "$PROFILE" && -f "$HOME/.config/zere/install.env" ]]; then
  PROFILE="$(sed -n 's/^PROFILE=//p' "$HOME/.config/zere/install.env" | tr -d "'\"" | head -n1)"
fi
PROFILE="${PROFILE:-desktop}"
if [[ ! "$PROFILE" =~ ^(desktop|laptop|vm)$ ]]; then
  echo "Invalid profile '$PROFILE' (desktop, laptop or vm)." >&2
  exit 2
fi
DRY="${DRY:-0}"

run() { if [[ "$DRY" == 1 ]]; then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }

run sudo rm -rf "$SYS.new"
run sudo mkdir -p "$SYS.new"
if command -v rsync >/dev/null 2>&1; then
  run sudo rsync -a --exclude .git --exclude reference --exclude '*.tar.gz' \
    --exclude '.zere-local*' --exclude '.env*' --exclude '*.age' --exclude 'secrets*' \
    --exclude __pycache__ "$REPO"/ "$SYS.new"/
else
  run sudo cp -a "$REPO"/. "$SYS.new"/
  run sudo rm -rf "$SYS.new/.git"
  run sudo rm -f "$SYS.new"/.zere-local*
fi
# The copy is run by every user at login (init-user.sh, bin/zere): it must be
# owned by root and writable by nobody else, whoever ran the installer.
run sudo chown -R root:root "$SYS.new"
run sudo chmod -R go-w,a+rX "$SYS.new"
run sudo rm -rf "$SYS.old"
[[ -d "$SYS" ]] && run sudo mv "$SYS" "$SYS.old"
if ! run sudo mv "$SYS.new" "$SYS"; then
  # Swap failed: put the previous copy back instead of leaving users without one.
  [[ -d "$SYS.old" ]] && run sudo mv "$SYS.old" "$SYS"
  echo "System copy NOT updated (kept the previous one)." >&2
  exit 1
fi
run sudo rm -rf "$SYS.old"

run sudo mkdir -p /etc/zere
if [[ "$DRY" == 1 ]]; then
  echo "[dry-run] write /etc/zere/profile ($PROFILE)"
else
  printf '%s\n' "$PROFILE" | sudo tee /etc/zere/profile >/dev/null
fi
echo "System copy updated: $SYS (profile: $PROFILE)"
