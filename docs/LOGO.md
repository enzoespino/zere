# Branding

The mark is an eye (two chevrons around a ring and a pupil); the lockup adds the
"ripples" and the ZERE wordmark. Variant chosen: **k-ripples**.

| Where | What | Files |
|---|---|---|
| Bar (focused workspace) | eye mark, white or black by bar text color | `shell/assets/brand/mark-{white,black}.svg`, `shell/bar/Logo.qml` |
| Settings sidebar (top left) | eye mark + "Zere" | `shell/settings/SettingsWindowImpl.qml` |
| Settings > About | full lockup, version, system facts | `shell/assets/brand/logo-{white,black}.svg` |
| Terminal (Ghostty, fish) | block-character eye + system info | `bin/zere-banner`, `branding/ascii/` |
| Boot | Plymouth animation | `branding/plymouth/zere-k-ripples`, `install/splash.sh` |

Originals (PNG/SVG/GIF preview, splash frames for the terminal) are in `branding/`.

## Commands

- `zere splash status|on|off`: Plymouth theme. `on` installs `plymouth` if missing, copies the
  theme, makes it default, rebuilds the initramfs and adds `splash` to the kernel command line.
  With mkinitcpio the `plymouth` hook must be in `HOOKS` (the script tells you; it does not edit
  that file). Never run by the normal install. Keep a snapshot.
- `zere banner [on|off]`: banner when a terminal opens (fish `conf.d/zere-banner.fish`, written
  by the installer). `ZERE_BANNER=0` or `~/.config/zere/banner.off` disables it.
