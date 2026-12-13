-- Loads the whole compositor config (compositor/hyprland.lua) against a fake Hyprland `hl`, so a typo,
-- a missing require or a wrong field in any module shows up without Hyprland.
-- Run by tests/test_lua_config.py (HOME and XDG_STATE_HOME point to a temporary directory).
-- hyprland.lua loads each module inside pcall and writes failures to errors.log, so the test reads that file.
-- Prints "SMOKE OK" at the end; the calls made to hl.* are counted so an empty run cannot pass.
local calls = 0

-- Any hl.<something>(...) works and returns another fake; only what the modules iterate over is real.
local function fake(name)
  return setmetatable({}, {
    __index = function(_, k)
      return fake(name .. "." .. tostring(k))
    end,
    __call = function()
      calls = calls + 1
      return fake(name .. "()")
    end,
  })
end

hl = fake("hl")
hl.get_windows = function()
  calls = calls + 1
  return {}
end
hl.get_monitors = function()
  calls = calls + 1
  return {}
end

local root = arg[1]
package.path = root .. "/compositor/?.lua;" .. root .. "/compositor/zere/?.lua;" .. package.path
-- hyprland.lua expects ~/.config/hypr to be the compositor folder: require("zere.x") resolves to compositor/zere/x.lua.
dofile(root .. "/compositor/hyprland.lua")

if calls == 0 then
  io.stderr:write("SMOKE FAIL: the modules never called Hyprland\n")
  os.exit(1)
end
print("SMOKE OK " .. calls)
