#!/usr/bin/env bash
# Project Zere · boot splash (Plymouth theme "zere-k-ripples", the eye animation).
#
# Usage: install/splash.sh status|on|off|test|hold|retain|doctor|nvidia-on|nvidia-off      (also: zere splash ...)
#   status   show whether plymouth, the theme and the initramfs hook are in place
#   on       install plymouth (if missing), install the theme, make it the default,
#            rebuild the initramfs and add `splash` to the kernel command line
#   hold [N|off]   keep the splash visible at least N seconds from its start (waits only the remainder; default off)
#   retain [on|off]  keep the last splash picture on screen until the login screen draws (no console flash in between)
#   doctor   write a report about the boot (initramfs, units, timings) to send when the splash does not show
#   nvidia-on/off  load the NVIDIA modules in the initramfs (needed on many NVIDIA PCs for the splash to draw)
#   off      go back to the distribution's default theme (the `splash` parameter stays, harmless)
#
# This edits the initramfs and the kernel command line (through quiet-boot.sh), so it is
# run by the installer unless --no-splash; run it yourself and keep a snapshot/backup.
# Dual boot entries (Windows) are not touched.
set -euo pipefail

HERE="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
REPO="$(dirname "$HERE")"
. "$REPO/install/lib-omarchy.sh"
THEME=zere-k-ripples
SRC="$REPO/branding/plymouth/$THEME"
DST="/usr/share/plymouth/themes/$THEME"

say()  { printf '\033[1;36m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }

# Files that may define HOOKS (CachyOS can use drop-ins in mkinitcpio.conf.d).
hook_files() {
  local f
  for f in /etc/mkinitcpio.conf /etc/mkinitcpio.conf.d/*.conf; do
    [[ -f $f ]] && grep -Eq '^[[:space:]]*HOOKS=' "$f" && echo "$f"
  done
}

has_hook() { local f; for f in $(hook_files); do grep -Eq '^[[:space:]]*HOOKS=.*plymouth' "$f" && return 0; done; return 1; }

hook_state() {
  if [[ -f /etc/mkinitcpio.conf ]]; then
    has_hook && echo "mkinitcpio: plymouth hook present" || echo "mkinitcpio: plymouth hook MISSING"
  elif command -v dracut >/dev/null 2>&1; then echo "dracut: the plymouth module is added automatically when plymouth is installed"
  else echo "initramfs generator not recognised"; fi
}

# Insert `plymouth` right after udev (or systemd) in the HOOKS line that has it. Backup first.
add_hook() {
  local f
  for f in $(hook_files); do
    if grep -Eq '^[[:space:]]*HOOKS=.*\b(udev|systemd)\b' "$f"; then
      sudo cp -n "$f" "$f.zere-bak"
      sudo sed -i -E '/^[[:space:]]*HOOKS=/ s/\b(udev|systemd)\b/\1 plymouth/' "$f"
      say "Added the plymouth hook to $f (backup: $f.zere-bak)"
      return 0
    fi
  done
  return 1
}

# Is the root filesystem on LUKS? (lsblk lists a "crypt" device under it)
root_encrypted() { lsblk -rno TYPE "$(findmnt -no SOURCE / 2>/dev/null | sed 's/\[.*//')" 2>/dev/null | grep -qx crypt; }

# With an encrypted root, `plymouth` must come BEFORE `encrypt`/`sd-encrypt` in HOOKS or the passphrase is asked
# on a plain text console instead of on the splash.
encrypt_order_ok() {
  local f line
  for f in $(hook_files); do
    line="$(grep -E '^[[:space:]]*HOOKS=' "$f" | tail -n1)"
    [[ $line == *encrypt* ]] || continue
    [[ $line =~ plymouth.*encrypt ]] && return 0 || return 1
  done
  return 0
}

has_kms() { local f; for f in $(hook_files); do grep -Eq '^[[:space:]]*HOOKS=.*\bkms\b' "$f" && return 0; done; return 1; }

# Plymouth needs the graphics driver in the initramfs (kms hook), or the screen stays black until login.
ensure_kms() {
  local f
  for f in $(hook_files); do
    grep -Eq '^[[:space:]]*HOOKS=.*\bkms\b' "$f" && return 0
    if grep -Eq '^[[:space:]]*HOOKS=.*\bmodconf\b' "$f"; then
      sudo cp -n "$f" "$f.zere-bak"
      sudo sed -i -E '/^[[:space:]]*HOOKS=/ s/\bmodconf\b/modconf kms/' "$f"
      say "Added the kms hook to $f"
      return 0
    fi
  done
  warn "No kms hook in mkinitcpio HOOKS: add it (after modconf) if the splash stays black."
}

# Is the splash really inside the initramfs images that boot? /boot is not readable by a normal user
# (restrictive ESP mount), so this needs sudo; without it the check used to answer "yes" blindly and the
# initramfs was never rebuilt. Fallback images and other distributions' images are ignored.
initramfs_has_theme() {
  command -v lsinitcpio >/dev/null 2>&1 || return 0
  local imgs img listing found=0
  imgs="$(sudo sh -c 'ls /boot/initramfs-linux-*.img 2>/dev/null' | grep -v -e fallback -e omarchy || true)"
  [[ -n $imgs ]] || return 0
  for img in $imgs; do
    found=1
    # Capture first: `lsinitcpio | grep -q` can die of SIGPIPE under pipefail.
    listing="$(sudo lsinitcpio "$img" 2>/dev/null || true)"
    [[ "$listing" == *"themes/$THEME"* ]] || return 1
  done
  (( found )) || return 0
}

case "${1:-status}" in
  status)
    command -v plymouth-set-default-theme >/dev/null 2>&1 && echo "plymouth: installed" || echo "plymouth: NOT installed"
    [[ -d $DST ]] && echo "theme $THEME: installed" || echo "theme $THEME: not installed"
    command -v plymouth-set-default-theme >/dev/null 2>&1 && echo "default theme: $(plymouth-set-default-theme 2>/dev/null)"
    hook_state
    initramfs_has_theme && echo "initramfs: contains the theme (or cannot be checked)" || echo "initramfs: does NOT contain the theme (run: zere splash on)"
    if root_encrypted; then
      echo "disk: encrypted (LUKS)"
      encrypt_order_ok && echo "luks prompt: on the splash (plymouth before encrypt)" || echo "luks prompt: NOT on the splash: put 'plymouth' before 'encrypt'/'sd-encrypt' in HOOKS, then: sudo mkinitcpio -P"
    else
      echo "disk: not encrypted"
    fi
    "$0" hold status
    "$0" retain status
    grep -qw splash /proc/cmdline && echo "kernel command line: has splash" || echo "kernel command line: no splash"
    ;;
  on)
    [[ -d $SRC ]] || { warn "missing $SRC"; exit 1; }
    # Already in place (theme identical, default, `splash` in the config)? Nothing to rebuild.
    if command -v plymouth-set-default-theme >/dev/null 2>&1 && [[ -d $DST ]] \
       && diff -rq "$SRC" "$DST" >/dev/null 2>&1 \
       && [[ "$(plymouth-set-default-theme 2>/dev/null)" == "$THEME" ]] \
       && has_hook && has_kms && initramfs_has_theme && grep -qw splash /proc/cmdline; then
      say "Zere boot splash already installed."
      exit 0
    fi
    if ! command -v plymouth-set-default-theme >/dev/null 2>&1; then
      say "Installing plymouth"
      sudo pacman -S --needed --noconfirm plymouth
    fi
    say "Installing the theme"
    sudo rm -rf "$DST"
    sudo cp -r "$SRC" "$DST"
    hook_state
    if [[ -f /etc/mkinitcpio.conf ]] && ! has_hook; then
      add_hook || { warn "Could not add the plymouth hook automatically: put 'plymouth' after 'udev' in HOOKS and run: sudo plymouth-set-default-theme -R $THEME"; exit 1; }
    fi
    say "Setting $THEME as default and rebuilding the initramfs"
    ensure_kms
    sudo plymouth-set-default-theme -R "$THEME"
    # Seen on a real PC: the command rebuilt the initramfs but the default stayed `bgrt` (empty plymouthd.conf).
    # Check it really took, and write the config by hand if not.
    if [[ "$(plymouth-set-default-theme 2>/dev/null)" != "$THEME" ]]; then
      warn "plymouth-set-default-theme did not stick; writing /etc/plymouth/plymouthd.conf"
      sudo mkdir -p /etc/plymouth
      printf '[Daemon]\nTheme=%s\nShowDelay=0\n' "$THEME" | sudo tee /etc/plymouth/plymouthd.conf >/dev/null
      sudo mkinitcpio -P
      [[ "$(plymouth-set-default-theme 2>/dev/null)" == "$THEME" ]] || warn "the default theme is still not $THEME: send the output of 'sudo cat /etc/plymouth/plymouthd.conf'"
    fi
    sync
    # Remove the distribution's boot animation package(s): ours replaces them.
    old="$(pacman -Qq 2>/dev/null | grep -E '^cachyos-plymouth' || true)"
    if [[ -n $old ]]; then
      say "Removing the CachyOS boot animation ($old)"
      # shellcheck disable=SC2086
      sudo pacman -Rns --noconfirm $old || warn "could not remove $old (kept; ours is the default anyway)"
    fi
    say "Adding 'splash' to the kernel command line"
    "$HERE/quiet-boot.sh" apply || warn "could not edit the bootloader; add 'quiet splash' by hand"
    command -v limine-update >/dev/null 2>&1 && sudo limine-update || true
    initramfs_has_theme || warn "the theme is not in the initramfs: check 'sudo mkinitcpio -P' output"
    # The intro lasts 1.5 s; many machines finish booting (or the monitors finish their mode switch) before it
    # can be seen whole. Default: keep the splash at least 3 s, waiting only for what is missing. Change: zere splash hold N
    [[ -f /etc/systemd/system/plymouth-quit.service.d/zere-hold.conf ]] || "$0" hold 3
    say "Done. Reboot to see it."
    ;;
  test)
    # Show the splash for a few seconds from a text console (Ctrl+Alt+F3, log in, run: zere splash test)
    # and keep Plymouth's own log: tells whether the theme crashes or no display is available.
    [[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]] && { warn "Run this from a text console (Ctrl+Alt+F3), not inside Hyprland."; exit 1; }
    log=$(mktemp /tmp/zere-plymouth.XXXXXX)   # unpredictable name: root writes here
    sudo plymouthd --debug --debug-file="$log" --no-daemon >/dev/null 2>&1 &
    sleep 1
    sudo plymouth show-splash; sleep 7
    sudo plymouth quit; wait 2>/dev/null
    say "Plymouth log (last lines, $log):"
    tail -n 25 "$log" 2>/dev/null
    say "If the picture appeared the theme is fine: the problem is the boot (early graphics in the initramfs)."
    ;;
  hold)
    # Some machines finish booting before the splash has been on screen long enough to notice it (seen on a real
    # PC: the eye only showed with 4 extra seconds). Instead of a fixed sleep, wait only for what is missing to
    # reach N seconds of splash. Off by default; the value is per machine (one drop-in), so a fast laptop and a
    # slow desktop can differ. Typical: 3-5.
    unit=/etc/systemd/system/plymouth-quit.service.d/zere-hold.conf
    arg="${2:-}"
    case "$arg" in
      ""|status)
        if [[ -f $unit ]]; then echo "splash hold: $(grep -o 'zere-splash-hold [0-9]*' "$unit" | cut -d' ' -f2) s minimum"; else echo "splash hold: off"; fi ;;
      off|0)
        sudo rm -f "$unit" /usr/local/bin/zere-splash-hold
        sudo rmdir /etc/systemd/system/plymouth-quit.service.d 2>/dev/null || true
        sudo systemctl daemon-reload; sync
        say "Hold removed. Boots are not delayed." ;;
      *[!0-9]*) echo "Usage: zere splash hold [N|off]   (N = whole seconds, 1-15)"; exit 1 ;;
      *)
        (( arg >= 1 && arg <= 15 )) || { echo "N must be between 1 and 15."; exit 1; }
        sudo install -m 755 "$HERE/splash-hold.sh" /usr/local/bin/zere-splash-hold
        sudo mkdir -p "$(dirname "$unit")"
        printf '# Zere: keep the boot splash visible at least %s s from its start. Undo: zere splash hold off\n[Service]\nExecStartPre=/usr/local/bin/zere-splash-hold %s\n' "$arg" "$arg" | sudo tee "$unit" >/dev/null
        sudo systemctl daemon-reload; sync
        say "Done. The splash now stays at least $arg s (only the missing part is waited). Reboot to see it." ;;
    esac
    ;;
  retain)
    # `plymouth quit` closes the splash and shows the text console until the login screen is drawn (the short
    # "terminal flash"). `--retain-splash` keeps the last picture on screen instead. Off by default: whether the
    # picture really survives depends on the GPU driver (untested on NVIDIA), so it is opt-in and reversible.
    unit=/etc/systemd/system/plymouth-quit.service.d/zere-retain.conf
    arg="${2:-status}"
    case "$arg" in
      on)
        sudo mkdir -p "$(dirname "$unit")"
        printf '# Zere: keep the last splash picture until the login screen draws. Undo: zere splash retain off\n[Service]\nExecStart=\nExecStart=-/usr/bin/plymouth quit --retain-splash\n' | sudo tee "$unit" >/dev/null
        sudo systemctl daemon-reload; sync
        say "Done. Reboot. If the screen shows garbage or stays black after the splash, from a text console (Ctrl+Alt+F3): zere splash retain off" ;;
      off)
        sudo rm -f "$unit"
        sudo rmdir /etc/systemd/system/plymouth-quit.service.d 2>/dev/null || true
        sudo systemctl daemon-reload; sync
        say "Removed. The splash closes normally." ;;
      *) if [[ -f $unit ]]; then echo "splash retain: on"; else echo "splash retain: off"; fi ;;
    esac
    ;;
  doctor)
    # Everything needed to tell WHY the splash does not show, in one file. Read-only (sudo is used only to read /boot
    # and the journal). Contains kernel/boot lines and unit names; it can include your user name from the login logs.
    out="${XDG_STATE_HOME:-$HOME/.local/state}/zere/splash-report.txt"
    mkdir -p "$(dirname "$out")"
    sec() { printf '\n===== %s =====\n' "$*"; }
    {
      echo "Project Zere splash report, $(date '+%F %T'), zere $(cat "$REPO/VERSION" 2>/dev/null)"
      sec "uname"; uname -srm
      sec "plymouth"; plymouthd --version 2>&1 | head -n 2 || true
      sec "zere splash status"; "$0" status 2>&1 || true
      sec "kernel command line"; cat /proc/cmdline
      sec "/etc/plymouth/plymouthd.conf"; cat /etc/plymouth/plymouthd.conf 2>&1 || true
      sec "installed theme vs repository theme"; diff -rq "$SRC" "$DST" 2>&1 && echo "identical" || true
      sec "mkinitcpio settings"; grep -H -E '^[[:space:]]*(HOOKS|MODULES|FILES)' /etc/mkinitcpio.conf /etc/mkinitcpio.conf.d/*.conf 2>/dev/null || true
      sec "initramfs images"
      sudo sh -c 'ls -la /boot/initramfs-linux-*.img 2>&1' || true
      imgs="$(sudo sh -c 'ls /boot/initramfs-linux-*.img 2>/dev/null' | grep -v fallback || true)"
      for img in $imgs; do
        echo "-- $img"
        listing="$(sudo lsinitcpio "$img" 2>/dev/null || true)"
        printf 'theme files: %s\nnvidia modules: %s\nplymouth binaries: %s\nzere hold/nvidia drop-ins: %s\n' \
          "$(grep -c "themes/$THEME" <<<"$listing")" "$(grep -c 'nvidia' <<<"$listing")" \
          "$(grep -c 'plymouth' <<<"$listing")" "$(grep -c 'zere-' <<<"$listing")"
        tmp="$(mktemp -d)"
        ( cd "$tmp" && sudo lsinitcpio -x "$img" >/dev/null 2>&1 || true )
        s="$tmp/usr/share/plymouth/themes/$THEME/zere.script"
        if sudo test -f "$s"; then
          echo "script inside the initramfs declares frames: $(sudo grep -c '^frames = \[\];' "$s")  (1 = fixed script)"
          echo "script identical to the repository one: $(sudo cmp -s "$s" "$SRC/zere.script" && echo yes || echo NO)"
        else echo "script inside the initramfs: NOT FOUND"; fi
        sudo rm -rf "$tmp"
      done
      sec "drop-ins"; for f in /etc/systemd/system/plymouth-quit.service.d/*.conf /etc/systemd/system/plymouth-start.service.d/*.conf; do [[ -f $f ]] && { echo "-- $f"; cat "$f"; }; done 2>/dev/null
      sec "plymouth-quit.service"; systemctl cat plymouth-quit.service 2>&1 | head -n 30
      sec "greetd ordering"; systemctl show greetd.service -p After -p Before -p Conflicts -p Wants 2>&1 || true
      sec "boot timeline (plymouth, greetd), seconds since boot"
      sudo journalctl -b -o short-monotonic --no-pager -u plymouth-start -u plymouth-quit -u plymouth-quit-wait -u greetd 2>&1 | head -n 40 || true
      sec "display driver timeline (kernel)"
      sudo journalctl -k -b -o short-monotonic --no-pager 2>/dev/null | grep -i -E 'simpledrm|nvidia-drm|nvidia_drm|amdgpu|efifb|fb0|\[drm\]|plymouth' | head -n 40 || true
      sec "plymouth boot duration cache"; cat /var/lib/plymouth/boot-duration 2>&1 | head -n 3 || true
    } >"$out" 2>&1
    say "Report written to $out"
    say "Read it before sharing (it can contain your user name) and send it if the splash still does not show."
    ;;
  nvidia-on)
    # Plymouth needs a display driver inside the initramfs. Seen on a real PC (journal, seconds since boot):
    #   3.5 simpledrm (firmware framebuffer) -> 3.7 plymouth starts on it -> 4.9 nvidia-drm loads and takes the
    #   screen over -> Plymouth never draws again: black until the login.
    # So (1) the NVIDIA modules go into the initramfs and (2) plymouth-start waits for them to be loaded.
    # Drop-ins (not the main files) so `nvidia-off` undoes everything.
    pci="$(lspci 2>/dev/null || true)"
    if [[ "${pci,,}" != *nvidia* ]]; then echo "No NVIDIA GPU found."; exit 0; fi
    say "Loading the NVIDIA modules early and starting Plymouth after them; rebuilding the initramfs"
    unit=/etc/systemd/system/plymouth-start.service.d/zere-nvidia.conf
    sudo mkdir -p "$(dirname "$unit")"
    printf '# Zere: start the boot splash after the NVIDIA driver is loaded. Undo: zere splash nvidia-off\n[Unit]\nWants=systemd-modules-load.service\nAfter=systemd-modules-load.service\n' | sudo tee "$unit" >/dev/null
    printf '# Zere: early NVIDIA KMS so the boot splash can draw. Undo: zere splash nvidia-off\nMODULES+=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)\nFILES+=(%s)\n' "$unit" | sudo tee /etc/mkinitcpio.conf.d/zere-nvidia.conf >/dev/null
    sudo mkinitcpio -P
    sync
    say "Done. Reboot. If it does not boot, from the rEFInd menu choose the fallback entry or 'minimal options', then: zere splash nvidia-off"
    ;;
  nvidia-off)
    sudo rm -f /etc/mkinitcpio.conf.d/zere-nvidia.conf /etc/systemd/system/plymouth-start.service.d/zere-nvidia.conf
    sudo rmdir /etc/systemd/system/plymouth-start.service.d 2>/dev/null || true
    sudo mkinitcpio -P
    sync
    say "Removed. Reboot to apply."
    ;;
  off)
    command -v plymouth-set-default-theme >/dev/null 2>&1 || { echo "plymouth is not installed."; exit 0; }
    say "Restoring the default theme"
    sudo plymouth-set-default-theme -R --reset || sudo plymouth-set-default-theme -R bgrt
    ;;
  *) echo "Usage: $0 status|on|off|test|hold|retain|doctor|nvidia-on|nvidia-off"; exit 1 ;;
esac
