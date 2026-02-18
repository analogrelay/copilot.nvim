local api = vim.api

local config = require("copilot.config")

local M = {
  sessions = {},
  current_session = nil,
  next_session_id = 1,
}

local function is_buf_valid(bufnr)
  return bufnr ~= nil and api.nvim_buf_is_valid(bufnr)
end

local function open_split()
  local cfg = config.get()
  local split_size = tonumber(cfg.split_size)
  local cmd

  if cfg.split_direction == "vertical" then
    cmd = split_size and (split_size .. "vsplit") or "vsplit"
  else
    cmd = split_size and (split_size .. "split") or "split"
  end

  vim.cmd(cmd)
  vim.cmd("enew")
end

local function setup_terminal_navigation(bufnr)
  local opts = { buffer = bufnr, silent = true, noremap = true }
  vim.keymap.set("t", "<C-w>", [[<C-\><C-n><C-w>]], opts)
  vim.keymap.set("t", "<C-h>", [[<C-\><C-n><C-w>h]], opts)
  vim.keymap.set("t", "<C-j>", [[<C-\><C-n><C-w>j]], opts)
  vim.keymap.set("t", "<C-k>", [[<C-\><C-n><C-w>k]], opts)
  vim.keymap.set("t", "<C-l>", [[<C-\><C-n><C-w>l]], opts)

  api.nvim_create_autocmd("BufEnter", {
    buffer = bufnr,
    callback = function()
      if is_buf_valid(bufnr) then
        vim.cmd("startinsert")
      end
    end,
  })
end

function M.prune()
  for bufnr, _ in pairs(M.sessions) do
    if not is_buf_valid(bufnr) then
      M.sessions[bufnr] = nil
    end
  end

  if M.current_session and not M.sessions[M.current_session] then
    M.current_session = nil
  end
end

function M.list_sessions()
  M.prune()
  local out = {}

  for _, session in pairs(M.sessions) do
    out[#out + 1] = session
  end

  table.sort(out, function(a, b)
    return a.id < b.id
  end)

  return out
end

function M.is_current(bufnr)
  return M.current_session == bufnr
end

function M.resolve_session(target)
  M.prune()

  if target == nil or target == "" then
    if M.current_session and M.sessions[M.current_session] then
      return M.sessions[M.current_session]
    end
    return nil, "No active Copilot session."
  end

  local normalized = tostring(target)

  for _, session in pairs(M.sessions) do
    if tostring(session.id) == normalized or tostring(session.bufnr) == normalized then
      return session
    end
  end

  return nil, ("Copilot session '%s' not found."):format(normalized)
end

function M.activate_session(session)
  if not session or not is_buf_valid(session.bufnr) then
    return nil, "Copilot session is no longer valid."
  end

  local winid = vim.fn.bufwinid(session.bufnr)

  if winid ~= -1 then
    api.nvim_set_current_win(winid)
  else
    open_split()
    api.nvim_win_set_buf(0, session.bufnr)
  end

  session.winid = api.nvim_get_current_win()
  M.current_session = session.bufnr
  vim.cmd("startinsert")
  return session
end

function M.spawn_new_session()
  M.prune()

  local cfg = config.get()
  if vim.fn.executable(cfg.cli_command) ~= 1 then
    return nil, ("Copilot CLI not found on PATH: %s"):format(cfg.cli_command)
  end

  open_split()
  local bufnr = api.nvim_get_current_buf()
  local env = vim.tbl_extend("force", vim.fn.environ(), { EDITOR = cfg.editor or "nvim" })
  local job_id = vim.fn.termopen(cfg.cli_command, { env = env })

  if not job_id or job_id <= 0 then
    return nil, "Failed to start Copilot CLI."
  end

  local session = {
    id = M.next_session_id,
    bufnr = bufnr,
    job_id = job_id,
    winid = api.nvim_get_current_win(),
    created_at = os.time(),
  }

  M.next_session_id = M.next_session_id + 1
  M.sessions[bufnr] = session
  M.current_session = bufnr
  setup_terminal_navigation(bufnr)

  api.nvim_create_autocmd({ "BufWipeout", "TermClose" }, {
    buffer = bufnr,
    once = true,
    callback = function()
      M.sessions[bufnr] = nil
      if M.current_session == bufnr then
        M.current_session = nil
      end
    end,
  })

  vim.cmd("startinsert")
  return session
end

function M.activate(target)
  if target == nil or target == "" then
    local session, err = M.resolve_session(nil)
    if session then
      return M.activate_session(session)
    end
    if err and err ~= "No active Copilot session." then
      return nil, err
    end
    return M.spawn_new_session()
  end

  local session, err = M.resolve_session(target)
  if not session then
    return nil, err
  end

  return M.activate_session(session)
end

function M.close_session(target)
  M.prune()
  local session

  if target ~= nil and target ~= "" then
    local err
    session, err = M.resolve_session(target)
    if not session then
      return nil, err
    end
  else
    local current_buf = api.nvim_get_current_buf()
    session = M.sessions[current_buf]
      or (M.current_session and M.sessions[M.current_session] or nil)

    if not session then
      return nil, "No active Copilot session to close."
    end
  end

  if is_buf_valid(session.bufnr) then
    api.nvim_buf_delete(session.bufnr, { force = true })
  end

  M.sessions[session.bufnr] = nil
  if M.current_session == session.bufnr then
    M.current_session = nil
  end

  return true
end

function M.close_all()
  M.prune()
  local bufs = {}

  for bufnr, _ in pairs(M.sessions) do
    bufs[#bufs + 1] = bufnr
  end

  for _, bufnr in ipairs(bufs) do
    if is_buf_valid(bufnr) then
      api.nvim_buf_delete(bufnr, { force = true })
    end
    M.sessions[bufnr] = nil
  end

  M.current_session = nil
  return true
end

return M
