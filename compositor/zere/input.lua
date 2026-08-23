local log = require("zere.log")

local M = {}

function M.setup(cfg)
  hl.config({
    input = {
      kb_layout = cfg.input.kb_layout,
      kb_variant = cfg.input.kb_variant,
      follow_mouse = cfg.input.follow_mouse,
      sensitivity = cfg.input.sensitivity,
    },
  })

  -- Touchpad options (laptop profile). Separate and in pcall: if an option
  -- does not exist, the keyboard and mouse settings above are unaffected.
  if cfg.input.touchpad then
    local ok, err = pcall(function()
      hl.config({ input = { touchpad = cfg.input.touchpad } })
    end)
    if not ok then
      log.error("input.touchpad: " .. tostring(err))
    end
  end

  -- Three-finger horizontal swipe changes workspace. Syntax unverified.
  if cfg.input.workspace_swipe then
    local ok, err = pcall(function()
      hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
    end)
    if not ok then
      log.error("workspace swipe gesture: " .. tostring(err))
    end
  end
end

return M
