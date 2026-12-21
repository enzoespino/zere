# Themes

One **fixed dark gray palette** for the whole system. Only two things change:

- the **accent**: the color the wallpaper picker shows for that picture (`bin/zere-thumbs` takes the most vivid color of it), always darkened. The picker's name and frame, the active window border, the folders and the apps all use that same hue. A gray picture gets a neutral, near-white accent and gray folders. If a picture has no thumbnail yet, matugen's source color is used instead
  (lightness 0.38, saturation 0.40-0.65), or one you pick in Settings > Colors;
- the **style**: how the surfaces look. `zere style paper|liquid|frosted`, the
  control panel or Settings > Theme.

| Style | Surfaces | Blur | Radius |
|---|---|---|---|
| paper | opaque, no transparency | none | small |
| liquid | iOS-like dark glass, bright specular rim | medium (14, 3 passes) | large |
| frosted | dense light tint, hairline border | strong (24, 4 passes) | medium |

`bin/zere-theme apply` (run by the shell on every wallpaper/style/accent change, at
login and by the installer) writes:

- `~/.local/state/zere/theme.json` (the shell) and `theme.lua` (Hyprland: solid accent
  border for the focused window, gray for the rest, per-style blur and rounding);
- **Ghostty**: `~/.config/ghostty/zere-theme` (colors, cursor and selection in the accent,
  background opacity per style); `config-file = ?zere-theme` is added to your config;
- **GTK 3/4** (libadwaita): a managed block in `~/.config/gtk-{3,4}.0/gtk.css`
- **Qt 6 / KDE (Dolphin)**: a KDE color scheme `~/.local/share/color-schemes/Zere-<material>.colors` and the matching keys in `~/.config/kdeglobals` (`[UiSettings] ColorScheme`, Breeze widget style, Zere icons). Apps read it through `plasma-integration` (`QT_QPA_PLATFORMTHEME=kde`); a translucent window comes from a Hyprland rule. Restart Dolphin to see a new theme.
  (accent and gray surfaces; works best with `adw-gtk-theme`, set as dark);
- **Cursor**: Bibata Modern Classic (the dark one; Modern Ice is the white one), installed from the AUR (`bibata-cursor-theme-bin`). Hyprland gets it through `XCURSOR_THEME` / `HYPRCURSOR_THEME` and `hyprctl setcursor`; GTK through gsettings. Change it with `cursor_theme` and `cursor_size` in `~/.config/zere/config.lua`.
- **Folders**: a user icon theme `Zere` (Papirus-Dark with the folder color closest to
  the accent hue);
- **Vesktop / Vencord**: `themes/zere.theme.css` (enable it once in the client's Themes tab).

Spotify, Qt-only apps and Zen are not themed.
