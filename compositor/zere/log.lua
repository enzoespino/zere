-- Config error log. It must never raise errors by itself.
local M = {}

local count = 0
local home = os.getenv("HOME") or ""
local dir = (os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")) .. "/zere"
local path = dir .. "/errors.log"

-- Keep errors.log small: when it passes ~100 KB, only the last half is kept.
pcall(function()
  local f = io.open(path, "r")
  if f then
    local size = f:seek("end")
    if size and size > 100000 then
      f:seek("set", size - 50000)
      f:read("*l") -- drop the partial first line
      local tail = f:read("*a")
      f:close()
      local w = io.open(path, "w")
      if w then
        w:write(tail)
        w:close()
      end
    else
      f:close()
    end
  end
end)

function M.error(msg)
  count = count + 1
  pcall(function()
    os.execute("mkdir -p '" .. dir .. "'")
    local f = io.open(path, "a")
    if f then
      f:write(os.date("%Y-%m-%d %H:%M:%S"), "  ", msg, "\n")
      f:close()
    end
  end)
end

-- On-screen notice inside Hyprland if there were errors. The signature of
-- hl.notification.create is unverified: it is wrapped in pcall on purpose.
function M.flush_notice()
  if count == 0 then
    return
  end
  pcall(function()
    hl.notification.create({
      text = "Zere: " .. count .. " config error(s). See " .. path,
      duration = 8000,
    })
  end)
end

M.path = path

return M
