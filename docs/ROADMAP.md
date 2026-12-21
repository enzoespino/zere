# Ideas for future versions

## Window limit per workspace (max 4) · implemented in v0.6, needs real-world testing
Workflow: split the screen into at most 4 windows; if more room is needed,
switch workspace. The goal is that opening a new window on a workspace that
already has 4 automatically sends it to another workspace.

Open decisions:
- Which workspace it goes to: the next one with room, or a new empty one.
- Whether focus follows the new window or stays where it was.
- What counts as a window: do floating windows and dialogs count too?
- Configurable in `config.lua` (e.g. `max_windows_per_workspace = 4`, 0 = no limit).

Possible approaches in Hyprland 0.55 (APIs to verify in the VM):
1. A window-open event (`hl.on`) that counts the workspace's windows and moves
   the new one if the limit is exceeded.
2. A custom Lua layout capped at 4 windows.

## Liquid glass (v0.4 first pass done)
v0.4 uses translucent surfaces with a specular highlight plus Hyprland's per-layer
blur (`zere-*` namespaces, see `compositor/zere/rules.lua`). Next: study
`Quickshell.Wayland.BackgroundEffect` for blur drawn by the shell itself.

## Quickshell modules already available for later phases
`Notifications` (notification server), `Bluetooth`, `Networking`, `Mpris`,
`UPower` (laptop profile), `Polkit`, `Pam` + `WlSessionLock` (lock screen) and
`Greetd` (own login screen).

## Shortcuts
- `SUPER+F`: window alone with gaps and bar (maximized); `SUPER+SHIFT+F`: real fullscreen for games.

## Animated wallpapers (GIF / video) · implemented in v0.6 with mpvpaper, needs testing
Goal: best possible performance. Plan: use `mpvpaper` (Wayland layer surface
driven by mpv) with hardware decoding (`hwdec=auto-safe`, or `vaapi` on AMD /
`nvdec` on NVIDIA) instead of decoding in QML. Pause it while a window is
fullscreen or the session is idle/locked, and cap the frame rate. Static images
stay on the Quickshell wallpaper. The palette (matugen) would use a frame
extracted with `ffmpeg`, and the bar's text color a luminance probe of the
same frame. GIFs: convert once to a short looping video (webm/mp4) rather than
playing them as GIFs.

## Bar adaptive text
The bar is transparent; its text color follows the luminance of the top strip
of the wallpaper (ImageMagick probe in `ShellState.qml`). Later: re-probe per
monitor and follow video frames.

## After 1.0
Done and shipped in 1.0: own greeter (greetd + Quickshell), settings app, `zere upgrade` with a snapper
snapshot and migrations, boot splash, lock-screen user switch.

Next, in rough order:
- **Notch bar style** (dark rounded islands hanging from the top edge, an option next to the transparent bar). It existed in 0.13 and was taken out for 1.0; the code is in the history (`v0.13.0`).
- **Quick file preview** (hold or press Space, or a shortcut, like Quick Look or Sushi). Candidates: [Kiview](https://www.linuxlinks.com/kiview-quick-file-preview) (standalone KDE previewer, in the AUR) and the experimental [Dolphin Quick Look](https://github.com/pir0c0pter0/dolphin-quicklook) patch. Neither is wired in: Kiview is activated by a shortcut or Dolphin's service menu and that is unverified on Hyprland; the Dolphin patch compiles a patched Dolphin from source.
- **Verify on real hardware** what is still only written: the laptop profile, GRUB and systemd-boot, an
  all-Intel or all-AMD machine, `zere greeter fast on` with an encrypted disk, the user switch from the
  lock screen. A feature counts as verified only when it was run there.
- **More than one machine:** `zere status` on a clean install of each profile, in CI where possible.
- **Hyprland / Quickshell updates:** keep `versions.lock` current; test each new release in the VM
  before moving the real PC (`IgnorePkg` until then).
- Shell-drawn blur (`BackgroundEffect.blurRegion`) if Hyprland supports `ext-background-effect-v1`.
- Per-monitor luminance for the bar text (it uses the average now) and per-monitor video wallpapers.
- Btrfs rollback beyond the snapper snapshot taken by `zere upgrade`.
