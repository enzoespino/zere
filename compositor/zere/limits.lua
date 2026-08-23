-- Window limit per workspace.
--
-- Workflow: at most N tiled windows per workspace (default 4). When a new
-- window opens on a workspace that is already full, it is sent to the next
-- workspace (1..10) that has room, and focus follows it (limit_follow).
-- Floating windows (dialogs, utilities) never count and are never moved.
--
-- Uses hl.on("window.open"), hl.get_windows() and hl.dsp.window.move()
-- from the Hyprland Lua API; everything runs in pcall and is logged.
local log = require("zere.log")

local M = {}

local MAX_WORKSPACE = 10

-- Number of tiled windows on workspace `id`, ignoring the window at `skip`.
local function tiled_count(id, skip)
  local n = 0
  for _, w in ipairs(hl.get_windows() or {}) do
    local ws = w.workspace
    if ws and ws.id == id and not w.floating and w.address ~= skip then
      n = n + 1
    end
  end
  return n
end

-- First workspace after `from` (wrapping around 1..10) with room.
local function find_room(from, limit, skip)
  for step = 1, MAX_WORKSPACE - 1 do
    local id = ((from - 1 + step) % MAX_WORKSPACE) + 1
    if tiled_count(id, skip) < limit then
      return id
    end
  end
  return nil
end

local function send(win, id, follow)
  -- Preferred: address the new window explicitly. If that field is not
  -- accepted, fall back to the focused window (a new window is focused).
  local ok = pcall(function()
    hl.dispatch(hl.dsp.window.move({
      workspace = tostring(id),
      follow = follow,
      window = "address:" .. tostring(win.address),
    }))
  end)
  if not ok then
    hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = follow }))
  end
end

function M.setup(cfg)
  local limit = tonumber(cfg.max_windows_per_workspace) or 0
  if limit <= 0 then
    return
  end
  local follow = cfg.limit_follow ~= false

  hl.on("window.open", function(win)
    local ok, err = pcall(function()
      if not win or win.floating then
        return
      end
      local ws = win.workspace
      if not ws or type(ws.id) ~= "number" or ws.id < 1 or ws.id > MAX_WORKSPACE then
        return -- special workspaces and out-of-range ids are left alone
      end
      -- Count the others: the new window is already in the list.
      if tiled_count(ws.id, win.address) < limit then
        return
      end
      local target = find_room(ws.id, limit, win.address)
      if target then
        send(win, target, follow)
      end
    end)
    if not ok then
      log.error("limits (window.open): " .. tostring(err))
    end
  end)
end

return M
