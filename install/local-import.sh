#!/usr/bin/env bash
# Machine-local settings: applies a KEY=VALUE file kept outside the repository, if one is present.
# Looked up in $ZERE_LOCAL, then $REPO/.zere-local.age (encrypted with age), then $REPO/.zere-local.
# Silent when there is nothing to apply. Never prints values.
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FORCE="${ZERE_FORCE:-0}"

f=""
for c in "${ZERE_LOCAL:-}" "$REPO/.zere-local.age" "$REPO/.zere-local"; do
  [[ -n "$c" && -f "$c" ]] && { f="$c"; break; }
done
[[ -n "$f" ]] || exit 0

# Keep it out of git for good (local exclude file; not part of the published repo).
if [[ -d "$REPO/.git" ]]; then
  mkdir -p "$REPO/.git/info"
  grep -qxF '.zere-local*' "$REPO/.git/info/exclude" 2>/dev/null || echo '.zere-local*' >> "$REPO/.git/info/exclude"
  if git -C "$REPO" ls-files --error-unmatch -- "$(basename "$f")" >/dev/null 2>&1; then
    echo "local settings: the file is tracked by git; refusing to use it. Run: git rm --cached $(basename "$f")" >&2
    exit 0
  fi
fi

if [[ "$f" == *.age ]]; then
  command -v age >/dev/null 2>&1 || { echo "local settings: 'age' is needed (sudo pacman -S age); skipped." >&2; exit 0; }
  data="$(age -d "$f")" || { echo "local settings: could not decrypt; skipped." >&2; exit 0; }
else
  perm="$(stat -c %a "$f")"
  if [[ "$perm" != 600 && "$perm" != 400 ]]; then
    echo "local settings: the file must be private (chmod 600); skipped." >&2
    exit 0
  fi
  data="$(cat "$f")"
fi

declare -A V=()
while IFS= read -r line || [[ -n "$line" ]]; do
  line="${line%$'\r'}"
  [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
  [[ "$line" =~ ^([A-Z0-9_]+)=(.*)$ ]] || continue
  k="${BASH_REMATCH[1]}"; v="${BASH_REMATCH[2]}"
  if [[ "$v" =~ ^\"(.*)\"$ || "$v" =~ ^\'(.*)\'$ ]]; then v="${BASH_REMATCH[1]}"; fi
  V["$k"]="$v"
done <<< "$data"
unset data

applied=0
get() { printf '%s' "${V[$1]:-}"; }

# AI provider keys -> ~/.config/zere/secrets/<provider>.key (mode 600)
secrets="$HOME/.config/zere/secrets"
for pair in AI_GEMINI_KEY:gemini AI_ANTHROPIC_KEY:anthropic AI_OPENAI_KEY:openai AI_OPENROUTER_KEY:openrouter; do
  var="${pair%%:*}"; prov="${pair##*:}"
  val="$(get "$var")"
  [[ -n "$val" ]] || continue
  if [[ -f "$secrets/$prov.key" && "$FORCE" != 1 ]]; then continue; fi
  ( umask 077; mkdir -p "$secrets"; chmod 700 "$secrets"; printf '%s\n' "$val" > "$secrets/$prov.key" )
  applied=$((applied + 1))
done

# Git identity
if command -v git >/dev/null 2>&1; then
  n="$(get GIT_NAME)"; e="$(get GIT_EMAIL)"
  if [[ -n "$n" && ( "$FORCE" == 1 || -z "$(git config --global user.name 2>/dev/null)" ) ]]; then git config --global user.name "$n"; applied=$((applied + 1)); fi
  if [[ -n "$e" && ( "$FORCE" == 1 || -z "$(git config --global user.email 2>/dev/null)" ) ]]; then git config --global user.email "$e"; applied=$((applied + 1)); fi
fi

# GitHub CLI token (read from stdin, never from the command line)
t="$(get GITHUB_TOKEN)"
if [[ -n "$t" ]] && command -v gh >/dev/null 2>&1 && ! gh auth status >/dev/null 2>&1; then
  printf '%s' "$t" | gh auth login --with-token >/dev/null 2>&1 && applied=$((applied + 1))
fi

# Tailscale auth key (given as a private temp file so it never shows in `ps`)
t="$(get TAILSCALE_AUTHKEY)"
if [[ -n "$t" ]] && command -v tailscale >/dev/null 2>&1 && ! tailscale status >/dev/null 2>&1; then
  tmp="$(umask 077; mktemp)"; printf '%s' "$t" > "$tmp"
  sudo tailscale up --auth-key="file:$tmp" >/dev/null 2>&1 && applied=$((applied + 1))
  rm -f "$tmp"
fi

# Wi-Fi networks: WIFI_1_SSID / WIFI_1_PSK, WIFI_2_... (NetworkManager keyfile, root only)
for i in 1 2 3 4 5 6; do
  ssid="$(get "WIFI_${i}_SSID")"; psk="$(get "WIFI_${i}_PSK")"
  [[ -n "$ssid" && -n "$psk" ]] || continue
  [[ "$ssid" =~ ^[A-Za-z0-9._\ -]+$ ]] || continue        # plain names only; keeps the keyfile safe
  dest="/etc/NetworkManager/system-connections/zere-wifi-$i.nmconnection"
  if [[ -e "$dest" && "$FORCE" != 1 ]]; then continue; fi
  uuid="$(cat /proc/sys/kernel/random/uuid)"
  printf '[connection]\nid=%s\nuuid=%s\ntype=wifi\n\n[wifi]\nssid=%s\nmode=infrastructure\n\n[wifi-security]\nkey-mgmt=wpa-psk\npsk=%s\n\n[ipv4]\nmethod=auto\n\n[ipv6]\nmethod=auto\n' "$ssid" "$uuid" "$ssid" "$psk" \
    | sudo install -m 600 -o root -g root /dev/stdin "$dest" && applied=$((applied + 1))
done
(( applied > 0 )) && command -v nmcli >/dev/null 2>&1 && sudo nmcli connection reload >/dev/null 2>&1

unset V
echo "Local settings applied: $applied item(s)."
exit 0
