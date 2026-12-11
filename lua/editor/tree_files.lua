local M = {}
local api, uv = vim.api, vim.uv

function M.valid_name(name)
  return name ~= "" and name ~= "." and name ~= ".." and not name:find("[/%z]")
end

function M.create(path, directory)
  if directory then
    return uv.fs_mkdir(path, 493)
  end
  local fd, err = uv.fs_open(path, "wx", 438)
  if not fd then
    return nil, err
  end
  return uv.fs_close(fd)
end

function M.rebase(path, source, target)
  if path == source or vim.startswith(path, source .. "/") then
    return target .. path:sub(#source + 1)
  end
end

local function rename_buffer(buf, name)
  api.nvim_buf_set_name(buf, name)
  if not api.nvim_buf_is_loaded(buf) or not uv.fs_stat(name) then
    return
  end
  api.nvim_buf_call(buf, function()
    local view = vim.fn.winsaveview()
    local modified = vim.bo.modified
    local contents = modified and api.nvim_buf_get_lines(buf, 0, -1, false)
    local undo_limit = vim.o.undoreload
    vim.o.undoreload = -1
    -- Reassociate the loaded buffer with the file so a normal :write works under its new name.
    local ok, err = pcall(vim.cmd, "silent keepalt keepjumps edit!")
    vim.o.undoreload = undo_limit
    if modified then
      if ok then
        pcall(vim.cmd, "silent undo")
      end
      if not vim.deep_equal(contents, api.nvim_buf_get_lines(buf, 0, -1, false)) then
        local modifiable = vim.bo.modifiable
        vim.bo.modifiable = true
        api.nvim_buf_set_lines(buf, 0, -1, false, contents)
        vim.bo.modifiable = modifiable
      end
      vim.bo.modified = true
    end
    vim.fn.winrestview(view)
    if not ok then
      error(err)
    end
  end)
end

local function plan_buffer_rename(source, target)
  local names, renamed = {}, {}
  for _, buf in ipairs(api.nvim_list_bufs()) do
    local path = api.nvim_buf_get_name(buf)
    if path ~= "" then
      names[path] = buf
      if vim.bo[buf].buftype == "" then
        renamed[buf] = M.rebase(path, source, target)
      end
    end
  end
  for _, name in pairs(renamed) do
    local existing = names[name]
    if existing and (api.nvim_buf_is_loaded(existing) or vim.bo[existing].buflisted) then
      return nil, "The destination already has an open buffer"
    end
  end
  return renamed
end

local function command_result(result)
  if result.code ~= 0 then
    local message = vim.trim(result.stderr or "")
    return nil, message ~= "" and message or ("File operation exited with status %d"):format(result.code)
  end
  return true
end

local function run(command, callback)
  local done = callback and vim.schedule_wrap(function(result) callback(command_result(result)) end)
  local ok, job = pcall(vim.system, command, { text = true }, done)
  if not ok then
    if callback then
      callback(nil, tostring(job))
      return
    end
    return nil, tostring(job)
  end
  if not callback then
    return command_result(job:wait())
  end
end

local function moved_to_target(source, target, ok, err)
  if not ok then
    return nil, err
  end
  if uv.fs_lstat(source) then
    return nil, "The destination already exists"
  end
  if not uv.fs_lstat(target) then
    return nil, "The destination disappeared after the move"
  end
  return true
end

local function update_moved_buffers(source, target)
  local renamed, err = plan_buffer_rename(source, target)
  if not renamed then
    return true, "Moved on disk. " .. err
  end
  local failures = {}
  for buf, name in pairs(renamed) do
    local ok, err = pcall(rename_buffer, buf, name)
    if not ok then
      failures[#failures + 1] = tostring(err)
    end
  end
  return true, #failures > 0 and table.concat(failures, "\n") or nil
end

local function lsp_will_rename(source, target)
  local changes = {
    files = { { oldUri = vim.uri_from_fname(source), newUri = vim.uri_from_fname(target) } },
  }
  for _, client in ipairs(vim.lsp.get_clients()) do
    if client:supports_method("workspace/willRenameFiles") then
      local resp = client:request_sync("workspace/willRenameFiles", changes, 1000, 0)
      if resp and resp.result ~= nil then
        vim.lsp.util.apply_workspace_edit(resp.result, client.offset_encoding)
      end
    end
  end
  return changes
end

local function lsp_did_rename(changes)
  for _, client in ipairs(vim.lsp.get_clients()) do
    if client:supports_method("workspace/didRenameFiles") then
      client:notify("workspace/didRenameFiles", changes)
    end
  end
end

function M.rename(source, target, callback)
  local err
  if uv.fs_lstat(target) then
    err = "The destination already exists"
  else
    local _
    _, err = plan_buffer_rename(source, target)
  end
  if err then
    if callback then
      callback(nil, err)
      return
    end
    return nil, err
  end

  local command = { "mv", "-n", "-T", "--", source, target }
  local function finish(ok, failure)
    ok, failure = moved_to_target(source, target, ok, failure)
    if not ok then
      return nil, failure
    end
    local updated, err_msg = update_moved_buffers(source, target)
    local ok_pins, pins = pcall(require, "editor.pins")
    if ok_pins then
      pcall(pins.rebase, source, target)
    end
    return updated, err_msg
  end
  if callback then
    local ok_will, changes = pcall(lsp_will_rename, source, target)
    run(command, function(...)
      local ok, failure = finish(...)
      if ok and ok_will then
        pcall(lsp_did_rename, changes)
      end
      callback(ok, failure)
    end)
    return
  end
  local ok_will, changes = pcall(lsp_will_rename, source, target)
  local ok, failure = finish(run(command))
  if ok and ok_will then
    pcall(lsp_did_rename, changes)
  end
  return ok, failure
end

local function copy_entry(source, target, callback)
  -- Prepare the copy on the destination filesystem, then publish it without replacing an existing entry.
  local staging, err = uv.fs_mkdtemp(vim.fs.joinpath(vim.fs.dirname(target), ".nvim-copy-XXXXXX"))
  if not staging then
    callback(nil, err)
    return
  end
  local staged = vim.fs.joinpath(staging, "entry")
  local function finish(ok, failure)
    local cleaned, cleanup_err = pcall(vim.fs.rm, staging, { recursive = true, force = true })
    if not cleaned then
      failure = (failure and failure .. "\n" or "") .. tostring(cleanup_err)
    end
    callback(ok, failure)
  end
  run({ "cp", "-a", "-T", "--", source, staged }, function(ok, failure)
    if not ok then
      finish(nil, failure)
      return
    end
    run({ "mv", "-n", "-T", "--", staged, target }, function(...)
      finish(moved_to_target(staged, target, ...))
    end)
  end)
end

function M.transfer(source, target, copy, callback)
  local stat, err = uv.fs_lstat(source)
  if not stat then
    callback(nil, err)
    return
  end
  local directory = uv.fs_realpath(vim.fs.dirname(target))
  if not directory then
    callback(nil, "The destination folder no longer exists")
    return
  end
  local real_source = stat.type == "directory" and uv.fs_realpath(source)
  if real_source and vim.fs.relpath(real_source, directory) then
    callback(nil, "A folder cannot be placed inside itself")
    return
  end
  if uv.fs_lstat(target) then
    callback(nil, "The destination already exists")
    return
  end
  if copy then
    copy_entry(source, target, callback)
  else
    M.rename(source, target, callback)
  end
end

function M.trash(path)
  local stat, err = uv.fs_lstat(path)
  if not stat then
    return nil, err
  end
  if stat.type ~= "file" and stat.type ~= "directory" and stat.type ~= "link" then
    return nil, "Select a file or folder to move to Trash"
  end
  local target = stat.type == "link" and uv.fs_stat(path)
  local directory = stat.type == "directory" or (target and target.type == "directory")

  local moved, failure = run({ "gio", "trash", "--", path })
  if not moved then
    return nil, failure
  end

  local kept, failures = 0, {}
  for _, buf in ipairs(api.nvim_list_bufs()) do
    local name = api.nvim_buf_get_name(buf)
    if vim.bo[buf].buftype == "" and (name == path or (directory and vim.startswith(name, path .. "/"))) then
      local ok, failure
      if vim.bo[buf].modified then
        ok, failure = pcall(api.nvim_buf_set_name, buf, "")
        if ok then
          kept = kept + 1
        end
      else
        ok, failure = pcall(Snacks.bufdelete, { buf = buf, wipe = true })
      end
      if not ok then
        failures[#failures + 1] = tostring(failure)
      end
    end
  end
  if kept > 0 then
    vim.notify(("Unsaved changes kept in %d unnamed buffer(s)"):format(kept), vim.log.levels.INFO)
  end
  local ok_pins, pins = pcall(require, "editor.pins")
  if ok_pins then
    pcall(pins.remove_path, path)
  end
  return true, #failures > 0 and table.concat(failures, "\n") or nil
end

function M.open_system(path)
  if not path or path == "" then
    return nil, "No file or folder selected"
  end
  if not uv.fs_stat(path) then
    return nil, "The selected path no longer exists"
  end
  local ok, handle, err = pcall(vim.ui.open, path)
  if ok and handle then
    return true
  end
  if vim.fn.executable("gio") == 1 then
    local started, job = pcall(vim.system, { "gio", "open", "--", path }, { detach = true, stdout = false, stderr = false })
    if started and job then
      return true
    end
    return nil, tostring(job)
  end
  return nil, (ok and err) or tostring(handle) or "No system opener available"
end

return M
