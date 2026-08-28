#!/usr/bin/env bash
# Project Zere · start Hyprland automatically after logging in on tty1.
#
# Usage: install/autostart.sh on|off|status      (also: zere autostart on|off|status)
#
# It only touches your shell startup files (fish conf.d and ~/.bash_profile);
# it never touches the bootloader (Limine, rEFInd, GRUB...). Not needed when a
# login manager (greetd, SDDM...) is enabled: it owns the login by itself.
set -euo pipefail

FISH_FILE="$HOME/.config/fish/conf.d/zere-autostart.fish"
PROFILE_FILE="$HOME/.bash_profile"
MARK_BEGIN='# >>> zere-autostart (managed by Zere)'
MARK_END='# <<< zere-autostart'

FISH_BLOCK='# Project Zere: start Hyprland on tty1 (managed by Zere; remove with `zere autostart off`)
if status is-login
    if test -z "$WAYLAND_DISPLAY" -a -z "$DISPLAY" -a "$XDG_VTNR" = 1
        if uwsm check may-start
            exec uwsm start hyprland.desktop
        end
    end
end
'

bash_block() {
  printf '\n%s\n' "$MARK_BEGIN"
  cat <<'B'
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -z "${DISPLAY:-}" ] && [ "${XDG_VTNR:-}" = "1" ]; then
  if uwsm check may-start >/dev/null 2>&1; then
    exec uwsm start hyprland.desktop
  fi
fi
B
  printf '%s\n' "$MARK_END"
}

enabled_dm() {
  for dm in greetd sddm gdm lightdm ly; do
    if systemctl is-enabled "$dm.service" >/dev/null 2>&1; then
      echo "$dm"
      return 0
    fi
  done
  return 1
}

is_on() {
  [[ -f "$FISH_FILE" ]] || grep -q 'zere-autostart' "$PROFILE_FILE" 2>/dev/null
}

case "${1:-status}" in
  on)
    if dm="$(enabled_dm)"; then
      echo "A login manager ($dm) is enabled and owns the login: autostart is not needed." >&2
      exit 0
    fi
    mkdir -p "$(dirname "$FISH_FILE")"
    printf '%s' "$FISH_BLOCK" > "$FISH_FILE"
    if ! grep -q 'zere-autostart' "$PROFILE_FILE" 2>/dev/null; then
      [[ -e "$PROFILE_FILE" ]] && cp "$PROFILE_FILE" "$PROFILE_FILE.bak.$(date +%Y%m%d%H%M%S)"
      bash_block >> "$PROFILE_FILE"
    fi
    echo "Autostart on: Hyprland starts after logging in on tty1 (works from fish and bash)."
    ;;
  off)
    rm -f "$FISH_FILE"
    # Only remove the block when BOTH markers exist (otherwise sed would delete to the end of the file).
    if grep -q '>>> zere-autostart' "$PROFILE_FILE" 2>/dev/null && grep -q '<<< zere-autostart' "$PROFILE_FILE" 2>/dev/null; then
      # Remove the managed block, keep everything else.
      sed -i "/>>> zere-autostart/,/<<< zere-autostart/d" "$PROFILE_FILE"
    fi
    echo "Autostart off."
    ;;
  status)
    if is_on; then echo "on"; else echo "off"; fi
    ;;
  *)
    echo "Usage: $0 on|off|status" >&2
    exit 2
    ;;
esac
