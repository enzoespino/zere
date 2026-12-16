-- Layer and window rules (Hyprland Lua API: hl.layer_rule / hl.window_rule).
-- Each rule is isolated in pcall so one bad field cannot break the others.
local log = require("zere.log")

local M = {}

local function try(label, fn)
  local ok, err = pcall(fn)
  if not ok then
    log.error("rule '" .. label .. "': " .. tostring(err))
  end
end

function M.setup(_cfg)
  -- Frosted glass: blur what is behind the shell's translucent layer surfaces
  -- (overlays, OSD, notifications; the bar stays unblurred). ignore_alpha keeps fully transparent
  -- areas (the click-catcher of overlays) sharp. The Settings window is a normal
  -- window: Hyprland blurs it by itself because it is translucent.
  -- Needs decoration.blur.enabled (off in the vm profile).
  try("blur shell", function()
    hl.layer_rule({
      name = "zere-glass",
      match = { namespace = "^zere-(overlay|osd|notifications)$" },
      blur = true,
      ignore_alpha = 0.05,
    })
  end)

  -- Ignore maximize requests from clients (some terminals ask to be maximized,
  -- which makes them swallow the whole workspace without being fullscreen).
  try("suppress maximize", function()
    hl.window_rule({
      name = "zere-no-maximize",
      match = { class = ".*" },
      suppress_event = "maximize",
    })
  end)

  -- Qt/KDE apps (Dolphin) cannot be translucent by themselves: the compositor makes the
  -- window translucent (and blurs behind it) with the opacity of the current material.
  try("translucent qt apps", function()
    local home = os.getenv("HOME") or ""
    local state = (os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")) .. "/zere"
    local ok, theme = pcall(dofile, state .. "/theme.lua")
    local a = (ok and type(theme) == "table" and tonumber(theme.app_opacity)) or 1.0
    if a < 1.0 then
      hl.window_rule({
        name = "zere-qt-translucent",
        match = { class = "^(org\\.kde\\.(dolphin|ark|okular|gwenview|kate))$" },
        -- Third value: fullscreen (otherwise a fullscreen Dolphin turns opaque).
        opacity = string.format("%.2f %.2f %.2f", a, a, a),
      })
    end
  end)

  -- Small utility windows open floating and centered.
  try("float utilities", function()
    hl.window_rule({
      name = "zere-float-utils",
      match = { class = "^(pavucontrol|org.pulseaudio.pavucontrol|nm-connection-editor|blueman-manager|org.kde.polkit-kde-authentication-agent-1|hyprpolkitagent)$" },
      float = true,
      center = true,
    })
  end)
end

return M
