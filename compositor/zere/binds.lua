-- Zere keybinds. Each bind is registered in isolation: if one fails
-- (for example an unsupported option), it is logged to errors.log and the
-- others keep working. Full list in docs/SHORTCUTS.md.
local log = require("zere.log")

local M = {}

local home = os.getenv("HOME") or ""
local screenshot = home .. "/.config/hypr/scripts/zere-screenshot"
local record = home .. "/.config/hypr/scripts/zere-record"

-- Command that talks to the shell (Quickshell) over IPC.
-- Through the zere-ipc wrapper: it logs failures and restarts the shell if it died.
local function ipc(target, fn)
  return (os.getenv("HOME") or "") .. "/.config/hypr/scripts/zere-ipc " .. target .. " " .. fn
end

local function run(cmd)
  return function()
    return hl.dsp.exec_cmd(cmd)
  end
end

function M.setup(cfg)
  -- A bad modifier would leave the session without any shortcut: fall back to SUPER.
  local mod = cfg.mod
  if type(mod) ~= "string" or not mod:match("^[A-Za-z_ ]+$") then
    log.error("invalid mod " .. tostring(mod) .. ": using SUPER")
    mod = "SUPER"
  end
  local apps = cfg.apps

  -- `make` is a function that returns the dispatcher, so an error while
  -- building it is isolated too.
  local function bind(keys, make, opts)
    local ok, err = pcall(function()
      if opts then
        hl.bind(keys, make(), opts)
      else
        hl.bind(keys, make())
      end
    end)
    if not ok and opts then
      -- Retry without options (e.g. if "locked"/"repeating" do not exist).
      ok, err = pcall(function()
        hl.bind(keys, make())
      end)
    end
    if not ok then
      log.error("bind '" .. keys .. "': " .. tostring(err))
    end
  end

  -- Applications
  bind(mod .. " + RETURN", run(apps.terminal))
  bind(mod .. " + E", run(apps.file_manager))
  bind(mod .. " + W", run(apps.browser))
  bind(mod .. " + B", run(home .. "/.config/hypr/scripts/zere-passwords"))
  bind(mod .. " + G", run(apps.games))
  bind(mod .. " + S", run(apps.music))
  bind(mod .. " + C", run(apps.code or "code"))
  bind(mod .. " + SPACE", run(ipc("launcher", "toggle")))
  -- AI: a terminal running the configured command (gemini CLI by default).
  bind(mod .. " + A", run(apps.terminal .. " -e " .. (apps.ai or "gemini")))

  -- Windows
  bind(mod .. " + Q", function()
    return hl.dsp.window.close()
  end)
  -- SUPER+F: the window alone in its workspace, keeping the gaps, the wallpaper borders and the bar
  -- (Hyprland "maximized"). SUPER+SHIFT+F: real fullscreen, for games (no bar, direct scanout, max FPS).
  bind(mod .. " + F", function()
    return hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })
  end)
  bind(mod .. " + SHIFT + F", function()
    return hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })
  end)

  -- Focus by direction
  for _, dir in ipairs({ "left", "right", "up", "down" }) do
    bind(mod .. " + " .. dir, function()
      return hl.dsp.focus({ direction = dir })
    end)
  end

  -- Workspaces 1-10
  for i = 1, 10 do
    local key = i % 10
    bind(mod .. " + " .. key, function()
      return hl.dsp.focus({ workspace = i })
    end)
    bind(mod .. " + SHIFT + " .. key, function()
      return hl.dsp.window.move({ workspace = i })
    end)
  end

  -- Mouse wheel switches workspaces
  bind(mod .. " + mouse_down", function()
    return hl.dsp.focus({ workspace = "e+1" })
  end)
  bind(mod .. " + mouse_up", function()
    return hl.dsp.focus({ workspace = "e-1" })
  end)

  -- Move / resize with the mouse
  bind(mod .. " + mouse:272", function()
    return hl.dsp.window.drag()
  end, { mouse = true })
  bind(mod .. " + mouse:273", function()
    return hl.dsp.window.resize()
  end, { mouse = true })

  -- Shell
  bind(mod .. " + V", run(ipc("clipboard", "toggle")))
  bind(mod .. " + SHIFT + W", run(ipc("wallpaper", "toggle")))

  -- Session
  bind(mod .. " + L", run(ipc("session", "lock")))
  bind(mod .. " + ESCAPE", run(ipc("session", "menu")))
  bind(mod .. " + SHIFT + M", run("uwsm stop"))

  -- Screenshots
  bind("Print", run(screenshot .. " region-clip"))
  bind("SHIFT + Print", run(screenshot .. " full-file"))
  bind(mod .. " + SHIFT + C", run("hyprpicker -a"))

  -- Screen recording (toggle: press again to stop)
  bind(mod .. " + SHIFT + R", run(record .. " region"))
  bind(mod .. " + CTRL + R", run(record .. " full"))

  -- Settings app
  bind(mod .. " + COMMA", run(ipc("settings", "toggle")))
  -- Same key by keycode (51 + 8): works whatever the keyboard layout of the VM.
  bind(mod .. " + code:59", run(ipc("settings", "toggle")))

  -- Media keys (also work while the screen is locked)
  local keys = { locked = true, repeating = true }
  bind("XF86AudioRaiseVolume", run("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), keys)
  bind("XF86AudioLowerVolume", run("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%-"), keys)
  bind("XF86AudioMute", run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
  bind("XF86AudioMicMute", run("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
  bind("XF86MonBrightnessUp", run("brightnessctl -n 1 set 5%+ && " .. ipc("osd", "brightness")), keys)
  bind("XF86MonBrightnessDown", run("brightnessctl -n 1 set 5%- && " .. ipc("osd", "brightness")), keys)
  bind("XF86AudioPlay", run("playerctl play-pause"), { locked = true })
  bind("XF86AudioNext", run("playerctl next"), { locked = true })
  bind("XF86AudioPrev", run("playerctl previous"), { locked = true })
end

return M
