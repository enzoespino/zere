-- Zere defaults. Everything can be overridden from
-- ~/.config/zere/config.lua (see config/user.example.lua).
local home = os.getenv("HOME") or ""

return {
  profile = "desktop", -- "desktop" | "vm" (profiles in compositor/profiles/)

  -- Programs launched by the keybinds (see binds.lua).
  apps = {
    terminal = "ghostty",
    browser = "zen-browser",
    file_manager = "dolphin",
    passwords = "bitwarden-desktop",
    games = "steam",
    music = "spotify",
    code = "code", -- SUPER+C: Visual Studio Code (Microsoft build). Any editor works: "zeditor", "ghostty -e nvim"...
    -- AI: SUPER+A opens the terminal running this command (Settings > General).
    -- Another CLI works too: "claude", "codex", "ollama run llama3"...
    ai = "gemini",
  },

  -- Main modifier key for keybinds.
  mod = "SUPER",

  -- Monitors. Empty list = autodetect every output.
  -- Example:
  --   { output = "DP-1",    mode = "2560x1440@144", position = "0x0",    scale = 1 },
  --   { output = "HDMI-A-1", mode = "1920x1080@60", position = "2560x0", scale = 1 },
  monitors = {},

  -- Output that gets the bar (the shell falls back to its first screen when
  -- empty). Resolved in env.lua and exported as ZERE_PRIMARY_MONITOR: this
  -- value, else the monitor at position "0x0", else the first one in `monitors`.
  primary_monitor = "",

  input = {
    kb_layout = "es",
    kb_variant = "",
    follow_mouse = 1,
    sensitivity = 0,
  },

  appearance = {
    gaps_in = 5,
    gaps_out = 12,
    border_size = 2,
    rounding = 16,
    blur = { enabled = true, size = 14, passes = 3 },
    shadow = { enabled = true },
  },

  animations = { enabled = true },

  -- Night light (hyprsunset). enabled = always on at `temperature` (Kelvin);
  -- auto = only between `start` and `stop` (local time, may cross midnight;
  -- compositor/scripts/zere-nightlight checks every minute).
  -- Do not disturb schedule (the shell turns DND on at `start` and off at `stop`).
  dnd_schedule = { enabled = false, start = "22:00", stop = "07:00" },
  -- Idle (read by compositor/scripts/zere-idle from settings.json, not by Lua): lock_enabled, lock_minutes,
  -- off_enabled ("keep the lock screen on" = false), off_minutes after locking, suspend (laptops), suspend_minutes.
  nightlight = { enabled = false, temperature = 4500, auto = false, start = "20:00", stop = "07:00" },

  -- Window limit: max tiled windows per workspace; a new window opened on a
  -- full workspace goes to the next one with room. 0 = no limit.
  max_windows_per_workspace = 4,
  limit_follow = true, -- focus follows the moved window

  -- GPU: "auto" | "nvidia" | "amd" | "none". Applies the matching environment
  -- variables (never on the vm profile). drm_devices orders the GPUs for
  -- multi-GPU setups, e.g. "/dev/dri/card1:/dev/dri/card0" (sets AQ_DRM_DEVICES).
  gpu = "auto",
  drm_devices = "",

  -- Folders (read by the shell through environment variables).
  wallpaper_dir = home .. "/Pictures/Wallpapers",
  screenshot_dir = home .. "/Pictures/Screenshots",
  icon_theme = "Papirus-Dark",
  -- Mouse cursor: Bibata Modern Classic (dark). Theme name as in /usr/share/icons, size in pixels.
  cursor_theme = "Bibata-Modern-Classic",
  cursor_size = 24,

  -- Weather widget in the bar (wttr.in). Empty = detect by IP.
  -- Examples: "Madrid", "40.4,-3.7".
  weather_location = "",

  -- Reload the compositor config automatically when ~/.config/zere or the
  -- repo's compositor/ folder changes (compositor/scripts/zere-watch).
  hot_reload = true,

  -- Extra environment variables (added to the profile's GPU ones).
  env = {},

  -- Programs launched at session start.
  autostart = {},

  -- If true, the Quickshell shell is launched from autostart.
  start_shell = true,
}
