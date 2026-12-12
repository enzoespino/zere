# Zere shortcuts

`SUPER` is the Windows key. Defined in `compositor/zere/binds.lua`;
applications are changed in `apps = {...}` of `~/.config/zere/config.lua`.

## Applications
| Shortcut | Action |
|---|---|
| `SUPER+RETURN` | Terminal (Ghostty) |
| `SUPER+SPACE` | Launcher (grid of 3, 6 or 9 pinned apps, Settings > General; type to search; right-click or Shift+Enter pins an app) |
| `SUPER+W` | Browser (Zen) |
| `SUPER+E` | Files (Dolphin) |
| `SUPER+B` | Bitwarden |
| `SUPER+G` | Steam |
| `SUPER+S` | Spotify |
| `SUPER+C` | Code editor (VS Code) |
| `SUPER+A` | AI: a terminal running the AI command (Gemini CLI by default; change it in Settings > General) |

## Windows and workspaces
| Shortcut | Action |
|---|---|
| `SUPER+Q` | Close window |
| `SUPER+F` | Window alone in its workspace (gaps and bar stay) |
| `SUPER+SHIFT+F` | Real fullscreen (hides the bar; for games) |
| `SUPER+←↑↓→` | Move focus |
| `SUPER+1..0` | Go to workspace 1 to 10 |
| `SUPER+SHIFT+1..0` | Send the window to workspace 1 to 10 |
| `SUPER+scroll` | Next or previous workspace |
| `SUPER+left click` (drag) | Move window |
| `SUPER+right click` (drag) | Resize window |

## Shell
Notifications, calendar, volume and network are dropdowns opened by clicking the bar; the shortcuts below open the same dropdowns.

| Shortcut | Action |
|---|---|
| `SUPER+N` | Notification center |
| `SUPER+V` | Clipboard history |
| `SUPER+SHIFT+W` | Wallpaper picker (arrows or scroll, Enter applies it to every monitor, `1` `2` `3`... aim at one monitor and the same key again goes back to all, R random, Home/End, Esc) |
| `SUPER+,` | Settings app |

## Session
| Shortcut | Action |
|---|---|
| `SUPER+L` | Lock screen |
| `SUPER+ESC` | Session menu (lock, log out, restart, shut down) |
| `SUPER+SHIFT+M` | Log out immediately |

## Screenshots
| Shortcut | Action |
|---|---|
| `Print` | Region to clipboard |
| `SHIFT+Print` | Full screen to file (and clipboard) |
| `SUPER+SHIFT+C` | Color picker (copies the color) |

Files go to `~/Pictures/Screenshots`.

## Screen recording
| Shortcut | Action |
|---|---|
| `SUPER+SHIFT+R` | Record a region (press again to stop) |
| `SUPER+CTRL+R` | Record the full screen (press again to stop) |

Files go to `~/Videos/Recordings`.

## Media
Volume, mute, microphone mute, play/pause, next and previous keys, and (laptop) screen brightness. The OSD appears when the
volume or brightness changes.

## From the terminal
Any shell action can be triggered over IPC:
`quickshell -c zere ipc call <module> <function>`, with
`launcher toggle`, `notifications toggleCenter|toggleDnd|clear`,
`control toggle`, `clipboard toggle`, `wallpaper toggle`,
`osd brightness`, `session lock|menu` and `theme style <name>|dump`.
