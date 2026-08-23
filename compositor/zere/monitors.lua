local M = {}

function M.setup(cfg)
  if #cfg.monitors == 0 then
    -- Autodetect: any output, preferred mode, automatic position.
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
    return
  end
  for _, m in ipairs(cfg.monitors) do
    hl.monitor(m)
  end
end

return M
