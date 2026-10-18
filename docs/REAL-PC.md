# First install on the real PC (replacing Omarchy)

Zere never touches the bootloader (rEFInd) or Windows. Everything it changes
on the Linux side has a backup, and you can go back to a plain TTY login at any time.

## Before
1. Have another way in: a phone with this page, and know that `Ctrl+Alt+F3` gives a text login.
2. Back up what matters (browser profiles and documents are not touched, but do it anyway).
3. If you use snapper/Timeshift, take a snapshot now.
4. Update first: `sudo pacman -Syu`, reboot if the kernel changed.

## Install
```
tar xzf project-zere-vX.Y.Z.tar.gz -C /tmp && mv /tmp/project-zere ~/project-zere && cd ~/project-zere
./install/omarchy-cleanup.sh              # dry run: read what it would move
./install/omarchy-cleanup.sh --apply      # moves Omarchy configs to ~/zere-backup-<date>/
./install/install.sh --dry-run --profile desktop     # read it
./install/install.sh --profile desktop --no-splash --no-quiet-boot
```
Omarchy rewrites `/etc/os-release` (`ID=omarchy`); the installer recognises CachyOS by the kernel and its packages instead.
Do not uninstall the `omarchy-*` packages before Zere works (some own system files or the boot stub); the cleanup script never offers boot-related ones.

The first real run leaves the boot splash and quiet boot OFF on purpose: they edit
the initramfs and the kernel command line. Once the desktop works, turn them on one by one:
`zere quiet-boot apply`, then `zere splash on` (undo: `zere quiet-boot revert`, `zere splash off`).

Reboot. The Zere login screen appears (greetd). Inside the session run `zere doctor`.

## NVIDIA + AMD
- Zere detects the NVIDIA driver and sets the usual variables by itself.
- If the monitors are plugged into the other GPU or the session does not start, set it by hand in
  `~/.config/zere/config.lua`:
  `gpu = "amd"` (or `"nvidia"`), and `drm_devices = "/dev/dri/card1:/dev/dri/card0"` (first = the card the monitors use;
  see `ls -l /dev/dri/by-path`).
- Monitors, positions and the primary one: Settings > Monitors.
- For temperatures: `sensors` (lm_sensors) and, on NVIDIA, `nvidia-smi` must work.

## If something goes wrong
- Black screen or no login: `Ctrl+Alt+F3`, log in, then `zere greeter off` (or `sudo systemctl disable greetd`) and reboot.
  Hyprland then starts from the TTY after login.
- Config error banner in Hyprland: `zere doctor`, and `~/.local/state/zere/errors.log`.
- Shell not drawing: `qs -c zere log`.
- Hyprland config broken: your old one is `~/.config/hypr.bak.<date>`.
- Omarchy files are in `~/zere-backup-<date>/`; nothing was deleted.
- Windows: pick it in rEFInd as always; if rEFInd lost its entry for Linux, that is the bootloader's business (not touched by Zere).
