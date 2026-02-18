local api = vim.api

local instance = require("copilot.instance")

local M = {
  registered = false,
}

local function notify(msg, level)
  vim.notify(msg, level, { title = "copilot.nvim" })
end

local function handle_result(ok, err)
  if not ok and err then
    notify(err, vim.log.levels.ERROR)
  end
end

function M.register()
  if M.registered then
    return
  end

  api.nvim_create_user_command("CopilotSpawn", function()
    local session, err = instance.spawn_new_session()
    handle_result(session, err)
  end, {})

  api.nvim_create_user_command("Copilot", function(opts)
    local target = opts.args ~= "" and opts.args or nil
    local session, err = instance.activate(target)
    handle_result(session, err)
  end, { nargs = "?" })

  api.nvim_create_user_command("CopilotMenu", function()
    local sessions = instance.list_sessions()
    if #sessions == 0 then
      local session, err = instance.spawn_new_session()
      handle_result(session, err)
      return
    end

    local items = {}
    for _, session in ipairs(sessions) do
      local marker = instance.is_current(session.bufnr) and " (current)" or ""
      items[#items + 1] = ("S%d - buffer %d%s"):format(session.id, session.bufnr, marker)
    end

    vim.ui.select(items, { prompt = "Select Copilot session" }, function(_, idx)
      if not idx then
        return
      end
      local session, err = instance.activate(sessions[idx].bufnr)
      handle_result(session, err)
    end)
  end, {})

  api.nvim_create_user_command("CopilotClose", function(opts)
    local target = opts.args ~= "" and opts.args or nil
    local ok, err = instance.close_session(target)
    handle_result(ok, err)
  end, { nargs = "?" })

  api.nvim_create_user_command("CopilotCloseAll", function()
    local ok, err = instance.close_all()
    handle_result(ok, err)
  end, {})

  M.registered = true
end

return M
