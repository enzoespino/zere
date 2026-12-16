local M = {}

function M.setup(cfg)
  hl.on("hyprland.start", function()
    -- The shell goes first: it paints the wallpaper and the bar, so the gap
    -- between the login screen and the desktop is as short as possible. It is
    -- started directly (no `uwsm app` wrapper, which costs a Python start).
    if cfg.start_shell then
      -- ~/.local/bin must be in the shell's PATH (it runs `zere stats`, `zere-theme`...).
      hl.exec_cmd("sh -c 'PATH=\"$HOME/.local/bin:$PATH\" exec quickshell -c zere'")
    end

    -- The compositor's own cursor (the env variables only reach the apps it starts).
    if cfg.cursor_theme and cfg.cursor_theme ~= "" then
      hl.exec_cmd("hyprctl setcursor " .. cfg.cursor_theme .. " " .. tostring(cfg.cursor_size or 24))
    end

    -- Palette/theme files for the apps (Ghostty, GTK, Vesktop...) before they start.
    hl.exec_cmd("sh -c 'command -v zere-theme >/dev/null && zere-theme apply'")
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP QT_QPA_PLATFORMTHEME XDG_MENU_PREFIX")

    -- Polkit agent (administrator password prompts)
    hl.exec_cmd("systemctl --user start hyprpolkitagent.service")

    -- Automatic lock and screen-off. zere-idle starts hypridle with what Settings > Power and lock
    -- produced, or with compositor/hypridle.conf (hypridle-laptop.conf, which also suspends) until then.
    hl.exec_cmd((os.getenv("HOME") or "") .. "/.config/hypr/scripts/zere-idle run " .. tostring(cfg.profile or "desktop"))

    -- Desktops always run at full performance (no power-saving profiles to choose).
    if cfg.profile == "desktop" then
      hl.exec_cmd("sh -c 'command -v powerprofilesctl >/dev/null && powerprofilesctl set performance'")
    end

    -- Night light (hyprsunset); the daemon switches it by time of day when auto.
    local nl = cfg.nightlight or {}
    -- Values go into a shell command: accept only HH:MM times and a plain number.
    local function hhmm(v, d)
      v = tostring(v or d)
      return v:match("^%d%d?:%d%d$") and v or d
    end
    nl.temperature = tostring(nl.temperature or 4500):match("^%d+$") and tostring(nl.temperature or 4500) or "4500"
    nl.start = hhmm(nl.start, "20:00")
    nl.stop = hhmm(nl.stop, "07:00")
    if nl.enabled or nl.auto then
      hl.exec_cmd("uwsm app -- hyprsunset" .. (nl.enabled and not nl.auto and (" -t " .. tostring(nl.temperature or 4500)) or ""))
      if nl.auto then
        hl.exec_cmd("uwsm app -- " .. (os.getenv("HOME") or "") .. "/.config/hypr/scripts/zere-nightlight "
          .. tostring(nl.temperature or 4500) .. " " .. tostring(nl.start or "20:00") .. " " .. tostring(nl.stop or "07:00"))
      end
    end

    -- Clipboard history (text and images)
    -- (through zere-clip-store: password-manager entries are not recorded)
    local clip = (os.getenv("HOME") or "") .. "/.config/hypr/scripts/zere-clip-store"
    hl.exec_cmd("wl-paste --type text --watch " .. clip)
    hl.exec_cmd("wl-paste --type image --watch " .. clip)

    -- Hot reload of the config (needs inotify-tools; the script exits quietly without it)
    if cfg.hot_reload then
      hl.exec_cmd("uwsm app -- " .. (os.getenv("HOME") or "") .. "/.config/hypr/scripts/zere-watch")
    end

    for _, cmd in ipairs(cfg.autostart or {}) do
      hl.exec_cmd(cmd)
    end
  end)
end

return M
