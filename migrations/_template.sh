#!/usr/bin/env bash
# Migration: <what changed and in which version>
set -euo pipefail

f="${XDG_CONFIG_HOME:-$HOME/.config}/zere/settings.lua"
[[ -f "$f" ]] || exit 0          # nothing to migrate on a fresh install

# Example: rename an option, keeping a backup the first time.
# grep -q 'old_name' "$f" || exit 0
# cp -n "$f" "$f.bak"
# sed -i 's/old_name/new_name/g' "$f"
