-- ~/.config/zere/config.lua · your personal configuration.
-- Return a table with ONLY what you want to change.
-- All available options are in compositor/zere/defaults.lua.
return {
  profile = "vm", -- "vm" | "desktop" | "laptop"

  -- Applications for the shortcuts (SUPER+RETURN, +W, +E, +B, +G, +S):
  -- apps = { terminal = "ghostty", browser = "zen-browser" },

  -- wallpaper_dir = os.getenv("HOME") .. "/Pictures/Wallpapers",
  -- icon_theme = "Papirus-Dark",
  -- cursor_theme = "Bibata-Modern-Classic", cursor_size = 24,
  -- weather_location = "Madrid", -- bar weather (empty = detect by IP)

  -- max_windows_per_workspace = 4, -- 0 = no limit; extra windows go to the next workspace
  -- limit_follow = true,
  -- gpu = "auto",                  -- "auto" | "nvidia" | "amd" | "none"
  -- drm_devices = "/dev/dri/card1:/dev/dri/card0", -- GPU order (NVIDIA + AMD)

  -- primary_monitor = "DP-1",     -- output that gets the bar (default: the one at 0x0)
  -- nightlight = { enabled = false, temperature = 4500, auto = true, start = "20:00", stop = "07:00" },

  -- monitors = {
  --   { output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = 1 },
  -- },
  -- input = { kb_layout = "es" },
}
