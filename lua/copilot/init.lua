local commands = require("copilot.commands")
local config = require("copilot.config")

local M = {
  initialized = false,
}

function M.setup(opts)
  config.setup(opts or {})
  commands.register()
  M.initialized = true
  return M
end

function M._autoload()
  if not M.initialized then
    M.setup({})
  end
end

return M
