local M = {}

M.defaults = {
  cli_command = "copilot",
  split_direction = "horizontal",
  split_size = nil,
  editor = "nvim",
}

M.values = vim.deepcopy(M.defaults)

function M.setup(opts)
  M.values = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), opts or {})
  return M.values
end

function M.get()
  return M.values
end

return M
