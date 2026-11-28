# Encrypted disk and fast login

Zere does not encrypt your disk (that is decided when installing the system), but it is built to work well with it.

## Why encrypt
- A password at boot (LUKS) protects the data on the disk. Without it, anyone with physical access can read the disk from a USB.
- With an encrypted disk, that one password is the real login. Then **fast login** (`zere greeter fast on`) is the clean setup:
  boot splash -> type the disk password on the splash -> the session starts by itself, locked -> unlock with the same
  password (Zere lock screen, fades into the running desktop). Omarchy works this way (it has no login screen at all).

## Installing with encryption
- CachyOS installer (Calamares): in the partition step choose the option to **encrypt the system / use LUKS** and set a passphrase.
- Dual boot (Windows): encrypt only the Linux partition(s); Windows is untouched.
- Then run the Zere installer as usual.

## What Zere checks
- `zere splash status` shows `disk: encrypted (LUKS)` and whether the passphrase prompt will appear **on the splash**.
  That needs `plymouth` before `encrypt` (or `sd-encrypt`) in the mkinitcpio HOOKS; `zere splash on` puts it right after `udev`/`systemd`,
  which is before them. The theme already draws a minimal password prompt (dots).
- `zere greeter fast on` warns when the disk is not encrypted and continues (your choice).

## Not encrypted (this PC today)
Use the normal greeter (`zere greeter on`), or fast login accepting the trade-off above.
