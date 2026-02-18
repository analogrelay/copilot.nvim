if vim.g.loaded_copilot_nvim == 1 then
  return
end

vim.g.loaded_copilot_nvim = 1

require("copilot")._autoload()
