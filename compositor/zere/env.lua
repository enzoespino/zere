local log = require("zere.log")

local M = {}

local NVIDIA_ENV = {
  LIBVA_DRIVER_NAME = "nvidia",
  __GLX_VENDOR_LIBRARY_NAME = "nvidia",
  GBM_BACKEND = "nvidia-drm",
  NVD_BACKEND = "direct",
  ELECTRON_OZONE_PLATFORM_HINT = "auto",
}

-- True when the proprietary/open NVIDIA kernel driver is loaded.
local function nvidia_present()
  local f = io.open("/proc/driver/nvidia/version", "r")
  if f then
    f:close()
    return true
  end
  return false
end

-- GPU-specific environment (isolated: a failure only skips this block).
local function gpu_env(cfg)
  if cfg.profile == "vm" then
    return
  end
  local gpu = cfg.gpu or "auto"
  if gpu == "auto" then
    gpu = nvidia_present() and "nvidia" or "amd"
  end
  if gpu == "nvidia" then
    for name, value in pairs(NVIDIA_ENV) do
      hl.env(name, value)
    end
  end
  if cfg.drm_devices and cfg.drm_devices ~= "" then
    hl.env("AQ_DRM_DEVICES", cfg.drm_devices)
  end
end

-- Primary monitor for the bar: explicit setting, else the output placed at
-- "0x0", else the first configured output, else "" (shell picks its first screen).
local function primary_monitor(cfg)
  if type(cfg.primary_monitor) == "string" and cfg.primary_monitor ~= "" then
    return cfg.primary_monitor
  end
  local mons = cfg.monitors or {}
  for _, m in ipairs(mons) do
    if m.output and m.position == "0x0" then
      return m.output
    end
  end
  if mons[1] and mons[1].output then
    return mons[1].output
  end
  return ""
end

function M.setup(cfg)
  hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
  hl.env("XDG_SESSION_TYPE", "wayland")
  hl.env("XDG_SESSION_DESKTOP", "Hyprland")
  hl.env("QT_QPA_PLATFORM", "wayland")
  hl.env("PATH", (os.getenv("HOME") or "") .. "/.local/bin:" .. (os.getenv("PATH") or "/usr/local/bin:/usr/bin:/bin"))
  -- KDE apps (Dolphin) get colors/icons from kdeglobals through plasma-integration.
  hl.env("QT_QPA_PLATFORMTHEME", "kde")
  -- Dolphin's "Open with" needs the application menu outside Plasma (archlinux-xdg-menu).
  hl.env("XDG_MENU_PREFIX", "arch-")
  local cursor_size = tostring(cfg.cursor_size or 24)
  hl.env("XCURSOR_SIZE", cursor_size)
  hl.env("HYPRCURSOR_SIZE", cursor_size)
  if cfg.cursor_theme and cfg.cursor_theme ~= "" then
    hl.env("XCURSOR_THEME", cfg.cursor_theme)
    hl.env("HYPRCURSOR_THEME", cfg.cursor_theme)
  end

  -- Minimal bridge to the shell: Quickshell reads these variables.
  hl.env("ZERE_WALLPAPER_DIR", cfg.wallpaper_dir)
  hl.env("ZERE_SCREENSHOT_DIR", cfg.screenshot_dir)
  hl.env("ZERE_TERMINAL", tostring(cfg.apps.terminal or "ghostty"))
  hl.env("ZERE_AI", tostring(cfg.apps.ai or "gemini"))
  hl.env("ZERE_PASSWORDS", tostring(cfg.apps.passwords or "bitwarden-desktop"))
  hl.env("QS_ICON_THEME", cfg.icon_theme)
  hl.env("ZERE_WEATHER_LOCATION", cfg.weather_location or "")
  -- Profile name ("desktop" | "laptop" | "vm"): the shell hides laptop-only
  -- widgets (network indicator, power profiles) on desktops.
  hl.env("ZERE_PROFILE", cfg.profile or "desktop")
  -- Night light temperature (Kelvin) used by the bar toggle.
  do
    local d = cfg.dnd_schedule or {}
    hl.env("ZERE_DND_SCHEDULE", d.enabled and ((d.start or "22:00") .. "-" .. (d.stop or "07:00")) or "")
  end
  hl.env("ZERE_NIGHT_TEMP", tostring((cfg.nightlight and cfg.nightlight.temperature) or 4500))
  local okp, primary = pcall(primary_monitor, cfg)
  hl.env("ZERE_PRIMARY_MONITOR", okp and primary or "")

  local ok, err = pcall(gpu_env, cfg)
  if not ok then
    log.error("env (gpu): " .. tostring(err))
  end

  -- Extra variables from the profile / user: { NAME = "value" }
  for name, value in pairs(cfg.env or {}) do
    hl.env(name, tostring(value))
  end
end

return M
