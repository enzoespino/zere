# Bootloaders and dual boot

Zere never touches the bootloader or the EFI partition. The installer only edits
your home folder, installs packages and (optionally) greetd. A dual boot with
Windows therefore keeps working exactly as before.

- **VM:** Limine. Boot, log in on tty1, Hyprland starts by itself (`zere autostart on`).
- **Real PC:** rEFInd picks the system (Windows or CachyOS); CachyOS then boots to
  tty1 and Hyprland starts after login. Nothing to configure in rEFInd.
- **Login:** by default Zere installs its own greeter (greetd), which starts after the bootloader menu. `zere greeter off` goes back to the TTY login.
- **Autostart:** `zere autostart status|on|off` (edits only `~/.bash_profile` and
  `~/.config/fish/conf.d/zere-autostart.fish`). If you enable a greeter
  (`--with-greeter`), it takes over the login and autostart is not needed.

## NVIDIA and kernel parameters
Kernel parameters live in the bootloader config, which Zere does not edit. On an
NVIDIA machine check them once:

    cat /sys/module/nvidia_drm/parameters/modeset     # should print Y

If it prints N, add `nvidia-drm.modeset=1` to the kernel command line: Limine
(`/etc/default/limine`, then `sudo limine-update`) or rEFInd (`/boot/refind_linux.conf`).

## Quiet boot (no console flash)
Between the CachyOS splash and the greeter, and after typing the password, the Linux
console can show for a few seconds. `zere quiet-boot apply` adds
`quiet loglevel=3 systemd.show_status=false rd.udev.log_level=3 vt.global_cursor_default=0`
to the kernel command line (Limine, rEFInd or GRUB; a backup is made, `zere quiet-boot revert`
undoes it). It is the only Zere step that edits the bootloader and runs only when you ask.
The greeter also starts the session with its output discarded.

quiet boot is now applied by default by `install.sh` and `zere greeter on` (opt out with `--no-quiet-boot`; undo with `zere quiet-boot revert`). `/usr/local/bin/zere-session` also blanks the console (black on black, no cursor) right before Hyprland starts.
