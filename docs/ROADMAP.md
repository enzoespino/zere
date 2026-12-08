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

## Phase 7 leftovers
- Own login screen (greetd + a Quickshell greeter).
- Graphical settings app (the control panel covers the basics for now).
- `zere update` with Btrfs snapshots.
- Brightness OSD and battery details in the control panel.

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

## Still open after v0.6
- Own greeter (Quickshell) on top of greetd; `--with-login` currently uses tuigreet.
- Graphical settings app.
- Shell-drawn blur via `BackgroundEffect.blurRegion` on each PanelWindow, if Hyprland supports `ext-background-effect-v1`.
- Per-monitor luminance probe and per-monitor wallpapers.

## Status after v0.7
All planned features exist in code. Left on purpose: shell-drawn blur (`BackgroundEffect`),
per-monitor luminance for the bar text (it uses the average), Btrfs rollback beyond the
`snapper` snapshot in `zere update`. The next phase is testing and style tuning, then v1.0.
