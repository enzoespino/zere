-- Project Zere · compositor entry point (Hyprland >= 0.55)
--
-- This file only loads modules. ~/.config/hypr is expected to be a symlink
-- to this folder (created by install/install.sh), so that
-- require("zere.xxx") resolves relative to the config directory.

local home = os.getenv("HOME") or ""
package.path = home .. "/.config/zere/?.lua;" .. package.path

local log = require("zere.log")
local ok_cfg, cfg = pcall(function()
  return require("zere.config").load()
end)
if not ok_cfg then
  -- A broken user file must not take the whole session down: defaults only.
  log.error("config: " .. tostring(cfg))
  cfg = require("zere.defaults")
end

-- Each module is loaded in isolation: if one fails, the rest keep loading
-- and the error is recorded in ~/.local/state/zere/errors.log.
local modules = {
  "env",
  "monitors",
  "input",
  "appearance",
  "animations",
  "rules",
  "limits",
  "binds",
  "autostart",
}

for _, name in ipairs(modules) do
  local ok, err = pcall(function()
    require("zere." .. name).setup(cfg)
  end)
  if not ok then
    log.error("module '" .. name .. "' failed: " .. tostring(err))
  end
end

log.flush_notice()
