local M = {}
local project = require("editor.project")
local repositories = {}

local paths = {
  ["1"] = "^" .. string.rep("%S+ ", 8) .. "(.+)$",
  ["2"] = "^" .. string.rep("%S+ ", 9) .. "(.+)$",
  u = "^" .. string.rep("%S+ ", 10) .. "(.+)$",
}

local function record(snapshot, kind, xy, path)
  local counts = snapshot.counts
  local symbol, group, priority
  if kind == "?" then
    counts.untracked = counts.untracked + 1
    symbol, group, priority = "?", "EditorGitUntracked", 1
  elseif kind == "u" then
    counts.conflicts = counts.conflicts + 1
    symbol, group, priority = "!", "EditorGitConflict", 5
  else
    local index, worktree = xy:sub(1, 1), xy:sub(2, 2)
    local staged, changed = index ~= ".", worktree ~= "."
    counts.staged = counts.staged + (staged and 1 or 0)
    counts.worktree = counts.worktree + (changed and 1 or 0)
    if staged and changed then
      symbol, group, priority = "±", "EditorGitWorktree", 4
    elseif changed then
      symbol, group, priority = worktree, "EditorGitWorktree", 3
    else
      symbol, group, priority = index, "EditorGitStaged", 2
    end
  end

  local mark = { symbol = symbol, group = group, priority = priority }
  local full_path = vim.fs.joinpath(snapshot.root, path)
  snapshot.files[full_path] = mark
  for parent in vim.fs.parents(full_path) do
    local previous = snapshot.directories[parent]
    if not previous or previous.priority < priority then
      snapshot.directories[parent] = mark
    end
    if parent == snapshot.root then
      break
    end
  end
end

local function parse(root, output)
  local snapshot = {
    root = root,
    files = {},
    directories = {},
    ignored = {},
    counts = { staged = 0, worktree = 0, untracked = 0, conflicts = 0 },
  }
  local oid, skip_source
  for entry in output:gmatch("([^%z]+)%z") do
    local kind = entry:sub(1, 1)
    if skip_source then
      skip_source = false
    elseif kind == "#" then
      snapshot.branch = entry:match("^# branch%.head (.+)$") or snapshot.branch
      oid = entry:match("^# branch%.oid (.+)$") or oid
    elseif kind == "?" then
      record(snapshot, kind, nil, entry:sub(3))
    elseif kind == "!" then
      local path = entry:sub(3):gsub("/$", "")
      snapshot.ignored[vim.fs.joinpath(root, path)] = true
    elseif paths[kind] then
      local path = entry:match(paths[kind])
      if path then
        record(snapshot, kind, entry:sub(3, 4), path)
      end
      skip_source = kind == "2"
    end
  end
  if snapshot.branch == "(detached)" and oid then
    snapshot.branch = oid:sub(1, 7)
  end
  return snapshot
end

function M.for_path(path)
  if path == "" or path:sub(1, 1) ~= "/" then
    return
  end
  if repositories[path] then
    return repositories[path].snapshot
  end
  for parent in vim.fs.parents(path) do
    if repositories[parent] then
      return repositories[parent].snapshot
    end
  end
end

function M.for_buffer(buf)
  local repo = repositories[vim.b[buf].editor_git_root]
  return repo and repo.snapshot
end

local function update(root, repo, force)
  if repo.running then
    repo.retry = repo.retry or force
    return
  end
  if repo.queued or (not force and repo.started and vim.uv.now() - repo.started < 1000) then
    return
  end
  repo.queued = true
  vim.defer_fn(function()
    repo.queued, repo.running, repo.started = false, true, vim.uv.now()
    local function finish(result)
      repo.running = false
      local output = result.code == 0 and result.stdout or nil
      if output ~= repo.output then
        repo.output = output
        repo.snapshot = output and parse(root, output)
        vim.api.nvim_exec_autocmds("User", { pattern = "EditorGitStatusUpdated", data = { root = root } })
        vim.api.nvim__redraw({ statusline = true, tabline = true, flush = true })
      end
      if repo.retry then
        repo.retry = false
        update(root, repo, true)
      end
    end
    local ok = pcall(vim.system, {
      "git", "--no-optional-locks", "status", "--porcelain=v2", "-z", "--branch", "--no-ahead-behind",
      "--untracked-files=all", "--ignored=matching",
    }, { cwd = root, timeout = 5000 }, vim.schedule_wrap(finish))
    if not ok then
      finish({ code = -1 })
    end
  end, 80)
end

local function refresh(buf, force)
  local root
  if vim.b[buf].editor_project_root or (vim.bo[buf].buftype == "" and vim.bo[buf].buflisted) then
    root = vim.fs.root(project.buffer_root(buf), ".git")
  end
  vim.b[buf].editor_git_root = root
  if root then
    repositories[root] = repositories[root] or {}
    update(root, repositories[root], force)
  end
end

function M.refresh(buf)
  if vim.fn.executable("git") == 1 then
    refresh(buf, true)
  end
end

function M.setup()
  if vim.fn.executable("git") ~= 1 then
    return
  end
  local group = vim.api.nvim_create_augroup("EditorRepositoryStatus", { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
    group = group,
    callback = function() refresh(vim.api.nvim_get_current_buf(), false) end,
  })
  vim.api.nvim_create_autocmd({ "BufWritePost", "BufFilePost" }, {
    group = group,
    callback = function(event) refresh(event.buf, true) end,
  })
  vim.api.nvim_create_autocmd({ "DirChanged", "FocusGained", "ShellCmdPost", "TermLeave", "CursorHold" }, {
    group = group,
    callback = function() refresh(vim.api.nvim_get_current_buf(), true) end,
  })
  refresh(vim.api.nvim_get_current_buf(), false)
end

return M
