-- Animations: smooth ease-out curves and a soft pop-in, in the style of the
-- shell (calm, rounded, a little springy). Syntax per the Hyprland Lua API
-- (hl.curve / hl.animation); verified only by log, so everything is in pcall.
local log = require("zere.log")

local M = {}

function M.setup(cfg)
  hl.config({
    animations = { enabled = cfg.animations.enabled },
  })

  if not cfg.animations.enabled then
    return
  end

  local ok, err = pcall(function()
    hl.curve("zereOut", { type = "bezier", points = { { 0.22, 1 }, { 0.36, 1 } } })
    hl.curve("zereSoft", { type = "bezier", points = { { 0.25, 0.8 }, { 0.25, 1 } } })
    hl.curve("zereSnap", { type = "bezier", points = { { 0.34, 1.35 }, { 0.64, 1 } } })

    hl.animation({ leaf = "global", enabled = true, speed = 5, bezier = "zereOut" })
    hl.animation({ leaf = "windowsIn", enabled = true, speed = 5, bezier = "zereSnap", style = "popin 85%" })
    hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "zereSoft", style = "popin 90%" })
    hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "zereOut" })
    hl.animation({ leaf = "fade", enabled = true, speed = 4, bezier = "zereSoft" })
    hl.animation({ leaf = "border", enabled = true, speed = 6, bezier = "zereSoft" })
    hl.animation({ leaf = "layers", enabled = true, speed = 4, bezier = "zereOut", style = "slide" })
    hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "zereOut", style = "slide" })
  end)
  if not ok then
    log.error("animations: " .. tostring(err))
  end
end

return M
