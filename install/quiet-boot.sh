#!/usr/bin/env bash
# Project Zere · quiet boot: hide kernel/systemd console text so the splash goes
# straight to the login screen without flashing a console.
#
# Usage: install/quiet-boot.sh status|apply|revert      (also: zere quiet-boot ...)
#   status   show the bootloader found and which parameters are missing
#   apply    add the parameters (a backup of the file is made first)
#   revert   restore the backup made by `apply`
#
# This is the ONLY Zere script that edits bootloader configuration (install.sh and
# `zere greeter on` run `apply`; use `revert` to undo). Supported: Limine, rEFInd, GRUB. Others: it prints the
# parameters to add by hand. Dual boot entries (Windows) are not touched.
set -euo pipefail

PARAMS=(quiet splash loglevel=3 systemd.show_status=false rd.udev.log_level=3 vt.global_cursor_default=0)
STAMP=".zere-bak"

say()  { printf '\033[1;36m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }

detect() {
  if [[ -f /etc/default/limine ]] && command -v limine-update >/dev/null 2>&1; then echo limine
  elif [[ -f /boot/refind_linux.conf ]] || sudo test -f /boot/refind_linux.conf; then echo refind
  elif [[ -f /etc/default/grub ]]; then echo grub
  else echo unknown; fi
}

current_cmdline() { cat /proc/cmdline; }

missing() {
  local cur; cur=" $(current_cmdline) "
  for p in "${PARAMS[@]}"; do [[ "$cur" == *" $p "* ]] || printf '%s ' "$p"; done
}

BL="$(detect)"
MISSING="$(missing)"

case "${1:-status}" in
  status)
    echo "Bootloader: $BL"
    if [[ -z "${MISSING// }" ]]; then echo "Quiet boot parameters: all present in the running kernel command line."
    else echo "Missing from the running kernel command line: $MISSING"; fi
    ;;
  apply)
    # rEFInd is judged from the file itself (the running command line is stale until the next boot, so
    # repeated runs used to stack the same parameters).
    if [[ "$BL" != refind && -z "${MISSING// }" ]]; then say "Nothing to do: the parameters are already active."; exit 0; fi
    case "$BL" in
      limine)
        f=/etc/default/limine
        sudo cp -n "$f" "$f$STAMP"
        grep -q '^# Zere quiet boot' "$f" 2>/dev/null || printf '\n# Zere quiet boot\nKERNEL_CMDLINE[default]+=" %s"\n' "${MISSING% }" | sudo tee -a "$f" >/dev/null
        sudo limine-update
        ;;
      refind)
        f=/boot/refind_linux.conf
        sudo cp -n "$f" "$f$STAMP"
        # In every entry add the parameters that are missing and drop repeated ones; other text is kept.
        sudo python3 - "$f" "${PARAMS[*]}" <<'PY'
import re, sys
path, params = sys.argv[1], sys.argv[2].split()
lines = open(path).read().split("\n")
out = []
for line in lines:
    parts = re.findall(r'"[^"]*"', line)
    if len(parts) >= 2:
        opts = parts[1][1:-1].split()
        seen, kept = set(), []
        for o in opts:
            if o in params and o in seen:
                continue
            seen.add(o)
            kept.append(o)
        kept += [p for p in params if p not in seen]
        line = line.replace(parts[1], '"' + " ".join(kept) + '"', 1)
    out.append(line)
open(path, "w").write("\n".join(out))
PY
        say "Edited $f (original saved as $f$STAMP):"; sudo cat "$f"
        ;;
      grub)
        f=/etc/default/grub
        sudo cp -n "$f" "$f$STAMP"
        sudo sed -i "s/^\(GRUB_CMDLINE_LINUX_DEFAULT=\".*\)\"/\1 ${MISSING% }\"/" "$f"
        sudo grub-mkconfig -o /boot/grub/grub.cfg
        ;;
      *)
        warn "Bootloader not recognised. Add these to your kernel command line by hand:"
        echo "  ${PARAMS[*]}"
        exit 1
        ;;
    esac
    say "Done. Reboot to see the effect. Undo with: zere quiet-boot revert"
    ;;
  revert)
    case "$BL" in
      limine) f=/etc/default/limine ;;
      refind) f=/boot/refind_linux.conf ;;
      grub) f=/etc/default/grub ;;
      *) echo "Nothing to revert." >&2; exit 1 ;;
    esac
    [[ -f "$f$STAMP" ]] || { echo "No backup ($f$STAMP) found." >&2; exit 1; }
    sudo cp "$f$STAMP" "$f"
    [[ "$BL" == limine ]] && sudo limine-update
    [[ "$BL" == grub ]] && sudo grub-mkconfig -o /boot/grub/grub.cfg
    say "Restored $f from the backup."
    ;;
  *)
    echo "Usage: $0 status|apply|revert" >&2
    exit 2
    ;;
esac
