local M = {}
local uv = vim.uv
local pipe

local function release()
  if pipe then
    -- Mirix releases this connection's pause when it disconnects.
    pipe:close()
    pipe = nil
  end
end

local function frame(message)
  local json = vim.json.encode(message)
  local size = #json
  local header = string.char(
    size % 256,
    math.floor(size / 256) % 256,
    math.floor(size / 65536) % 256,
    math.floor(size / 16777216),
    1,
    0
  )
  return header .. json
end

local function pause(path)
  if pipe then
    return
  end

  local connection = uv.new_pipe(false)
  pipe = connection
  local function failed(err)
    if pipe == connection and err then
      release()
    end
  end

  connection:connect(path, function(err)
    if pipe ~= connection then
      return
    end
    if err then
      release()
      return
    end

    local pending, context = "", nil
    connection:read_start(function(read_err, chunk)
      if pipe ~= connection then
        return
      end
      if read_err or not chunk then
        release()
        return
      end

      pending = pending .. chunk
      while #pending >= 6 do
        local a, b, c, d, major, minor = pending:byte(1, 6)
        local size = a + b * 256 + c * 65536 + d * 16777216
        if size > 1048576 or major ~= 1 or minor ~= 0 then
          release()
          return
        end
        if #pending < size + 6 then
          return
        end

        local ok, reply = pcall(vim.json.decode, pending:sub(7, size + 6))
        pending = pending:sub(size + 7)
        local state = ok and type(reply) == "table" and reply.ImeState
        if type(state) ~= "table" or type(state.context_id) ~= "number" then
          release()
          return
        end
        if not context then
          context = state.context_id
          connection:write(frame({ SetImeEnabled = { id = context, enabled = false } }), failed)
        elseif state.context_id ~= context or state.enabled ~= false then
          release()
          return
        end
      end
    end)
    connection:write(frame("GetImeState"), failed)
  end)
end

function M.setup()
  local path = vim.env.NVIM_MIRIX_SOCKET or vim.fs.joinpath(vim.env.XDG_RUNTIME_DIR or "/tmp", "mirix", "mirix.sock")
  local focused
  local group = vim.api.nvim_create_augroup("EditorInputMethod", { clear = true })

  local function has_tui()
    return vim.iter(vim.api.nvim_list_uis()):any(function(ui) return ui.stdin_tty and ui.stdout_tty end)
  end

  local function sync()
    if focused and vim.fn.mode(1):sub(1, 1) == "n" then
      pause(path)
    else
      release()
    end
  end

  vim.api.nvim_create_autocmd("UIEnter", {
    group = group,
    callback = function()
      -- Some terminals report focus only after it changes; the initial TUI starts in the foreground.
      if focused == nil and has_tui() then
        focused = true
        sync()
      end
    end,
  })
  vim.api.nvim_create_autocmd("FocusGained", {
    group = group,
    callback = function()
      focused = has_tui()
      sync()
    end,
  })
  vim.api.nvim_create_autocmd("ModeChanged", { group = group, callback = sync })
  vim.api.nvim_create_autocmd({ "FocusLost", "VimSuspend", "VimLeavePre" }, {
    group = group,
    callback = function()
      focused = false
      release()
    end,
  })
end

return M
