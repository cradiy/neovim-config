local M = {}
local project = require("editor.project")

local session_dir = vim.fs.joinpath(vim.fn.stdpath("state"), "sessions")
local skip_save = false

local function encode_root(root)
  local normalized = vim.fs.normalize(root)
  return normalized:gsub("%%", "%%25"):gsub("/", "%%") .. ".vim"
end

local function decode_name(filename)
  local base = filename:gsub("%.vim$", "")
  return base:gsub("%%25", "\0"):gsub("%%", "/"):gsub("%z", "%%")
end

local function session_path(root)
  return vim.fs.joinpath(session_dir, encode_root(root or project.root()))
end

local function has_real_buffer()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf)
      and vim.bo[buf].buflisted
      and vim.bo[buf].buftype == ""
      and vim.api.nvim_buf_get_name(buf) ~= ""
    then
      return true
    end
  end
  return false
end

local function close_ephemeral_windows()
  local dv_lib = package.loaded["diffview.lib"]
  if dv_lib and dv_lib.get_current_view() then
    pcall(vim.cmd, "DiffviewClose")
  end
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(win) then
      local buf = vim.api.nvim_win_get_buf(win)
      local ft = vim.bo[buf].filetype
      local bt = vim.bo[buf].buftype
      if bt == "nofile"
        or bt == "terminal"
        or ft == "editor_tree"
        or ft == "snacks_dashboard"
        or ft == "Trouble"
        or ft == "trouble"
        or ft == "grug-far"
        or ft == "DiffviewFiles"
        or ft == "DiffviewFileHistory"
        or ft:match("^snacks_picker_")
      then
        if #vim.api.nvim_tabpage_list_wins(vim.api.nvim_win_get_tabpage(win)) > 1 then
          pcall(vim.api.nvim_win_close, win, true)
        end
      end
    end
  end
end

function M.has_session(root)
  return vim.uv.fs_stat(session_path(root)) ~= nil
end

function M.save(root)
  if skip_save or not has_real_buffer() then
    return false
  end
  vim.fn.mkdir(session_dir, "p")
  close_ephemeral_windows()
  local path = session_path(root)
  local ok = pcall(vim.cmd, "silent! mksession! " .. vim.fn.fnameescape(path))
  return ok
end

function M.restore(root)
  local path = session_path(root)
  if not vim.uv.fs_stat(path) then
    vim.notify("No saved session for this project", vim.log.levels.INFO, { title = "Session" })
    return false
  end
  local ok, err = pcall(vim.cmd, "silent! source " .. vim.fn.fnameescape(path))
  if not ok then
    vim.notify("Failed to restore session: " .. tostring(err), vim.log.levels.ERROR, { title = "Session" })
    return false
  end
  vim.notify("Session restored", vim.log.levels.INFO, { title = "Session" })
  return true
end

function M.select()
  if not vim.uv.fs_stat(session_dir) then
    vim.notify("No saved sessions found", vim.log.levels.INFO, { title = "Session" })
    return
  end
  local items = {}
  local scan = vim.uv.fs_scandir(session_dir)
  while scan do
    local name, kind = vim.uv.fs_scandir_next(scan)
    if not name then
      break
    end
    if kind == "file" and name:sub(-4) == ".vim" then
      local full = vim.fs.joinpath(session_dir, name)
      local stat = vim.uv.fs_stat(full)
      items[#items + 1] = {
        root = decode_name(name),
        mtime = stat and stat.mtime.sec or 0,
      }
    end
  end
  if #items == 0 then
    vim.notify("No saved sessions found", vim.log.levels.INFO, { title = "Session" })
    return
  end
  table.sort(items, function(a, b) return a.mtime > b.mtime end)
  Snacks.picker.select(items, {
    prompt = "Restore Session",
    format_item = function(item)
      return vim.fn.fnamemodify(item.root, ":~")
    end,
  }, function(choice)
    if choice then
      M.restore(choice.root)
    end
  end)
end

function M.setup()
  vim.opt.sessionoptions = {
    "buffers",
    "curdir",
    "folds",
    "help",
    "tabpages",
    "winsize",
    "winpos",
    "localoptions",
  }

  local group = vim.api.nvim_create_augroup("EditorSession", { clear = true })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      M.save()
    end,
  })

  local map = vim.keymap.set
  map("n", "<leader>qs", function() M.restore() end, { desc = "Restore project session" })
  map("n", "<leader>qS", function() M.select() end, { desc = "Select saved session" })
  map("n", "<leader>qd", function()
    skip_save = true
    vim.notify("Session auto-save disabled for this run", vim.log.levels.INFO, { title = "Session" })
  end, { desc = "Don't save current session" })
end

return M
