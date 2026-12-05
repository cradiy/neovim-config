local M = {}
local api = vim.api
local uv = vim.uv
local project = require("editor.project")
local git_status = require("editor.git_status")
local namespace = api.nvim_create_namespace("EditorFileTree")
local tabs = {}

local function is_open(state)
  return state and state.win and api.nvim_win_is_valid(state.win) and api.nvim_win_get_buf(state.win) == state.buf
end

local function children(state, directory)
  if state.children[directory.path] then
    return state.children[directory.path]
  end

  local entries = {}
  local scan = uv.fs_scandir(directory.path)
  while scan do
    local name, kind = uv.fs_scandir_next(scan)
    if not name then
      break
    end
    if not vim.tbl_contains(project.excluded, name) then
      local path = vim.fs.joinpath(directory.path, name)
      local real = vim.fs.joinpath(directory.real, name)
      if kind == "link" then
        real = uv.fs_realpath(path)
        local stat = real and uv.fs_stat(real)
        kind = stat and stat.type
        if kind == "directory" and vim.fs.relpath(real, directory.real) then
          kind = nil -- A directory alias may point back into its own ancestry.
        end
      end
      if kind == "directory" or kind == "file" then
        entries[#entries + 1] = { name = name, path = path, real = real, parent = directory.path, directory = kind == "directory" }
      end
    end
  end

  table.sort(entries, function(a, b)
    if a.directory ~= b.directory then
      return a.directory
    end
    local left, right = a.name:lower(), b.name:lower()
    return left == right and a.name < b.name or left < right
  end)
  state.children[directory.path] = entries
  return entries
end

local function selected(state)
  return state.rows[api.nvim_win_get_cursor(state.win)[1]]
end

local function fit_name(name, width)
  if vim.fn.strdisplaywidth(name) <= width then
    return name
  end
  local first, last = 0, vim.fn.strchars(name, true)
  while last - first > 1 do
    local mid = math.floor((first + last) / 2)
    if vim.fn.strdisplaywidth(vim.fn.strcharpart(name, 0, mid, true)) < width then
      first = mid
    else
      last = mid
    end
  end
  return vim.fn.strcharpart(name, 0, first, true) .. "…"
end

local function render(state, target)
  local previous = selected(state)
  target = target or (previous and previous.path)
  local lines, rows, highlights, badges = {}, {}, {}, {}
  local repo = git_status.for_path(state.root.path)
  local width = api.nvim_win_get_width(state.win)
  local target_row = 1

  local function add(node, depth)
    local row = #lines + 1
    local active = node.path == state.current
    local arrow = node.directory and (state.expanded[node.path] and "▾ " or "▸ ") or "  "
    local indent = (active and "▎ " or "  ") .. string.rep("  ", depth)
    local icon, icon_highlight = MiniIcons.get(node.directory and "directory" or "file", node.name)
    local prefix = indent .. arrow
    local label = prefix .. icon .. " "
    local name = vim.fn.strtrans(node.name)
    if repo then
      local file = repo.files[node.path]
      local directory = node.directory and repo.directories[node.path]
      local mark = file or directory
      if mark then
        badges[row] = { file and mark.symbol or "·", mark.group }
        name = fit_name(name, math.max(1, width - vim.fn.strdisplaywidth(label) - 3))
      end
    end
    lines[row] = label .. name
    rows[row] = node
    highlights[row] = {
      { #indent, #prefix, "EditorSidebarMuted" },
      { #prefix, #prefix + #icon, icon_highlight },
      { #label, -1, active and "EditorSidebarCurrent" or (node.directory and "EditorSidebarDirectory" or "EditorSidebar") },
    }
    if active then
      table.insert(highlights[row], { 0, #"▎", "EditorSidebarCurrent" })
    end
    if node.path == target then
      target_row = row
    end
    if node.directory and state.expanded[node.path] then
      for _, child in ipairs(children(state, node)) do
        add(child, depth + 1)
      end
    end
  end

  add(state.root, 0)
  state.rows = rows
  vim.bo[state.buf].modifiable = true
  api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
  vim.bo[state.buf].modifiable = false
  api.nvim_buf_clear_namespace(state.buf, namespace, 0, -1)
  for row, segments in ipairs(highlights) do
    for _, segment in ipairs(segments) do
      vim.hl.range(state.buf, namespace, segment[3], { row - 1, segment[1] }, { row - 1, segment[2] })
    end
  end
  for row, badge in pairs(badges) do
    api.nvim_buf_set_extmark(state.buf, namespace, row - 1, 0, {
      virt_text = { { " " .. badge[1] .. " ", badge[2] } },
      virt_text_pos = "right_align",
      hl_mode = "combine",
    })
  end
  api.nvim_win_set_cursor(state.win, { target_row, 0 })
end

local function follow(state)
  local win = api.nvim_get_current_win()
  if vim.bo.buftype ~= "" or api.nvim_win_get_config(win).relative ~= "" then
    return
  end
  state.editor = win
  local path = api.nvim_buf_get_name(0)
  local relative = path ~= "" and vim.fs.relpath(state.root.path, path)
  if relative then
    for part in relative:gmatch("[^/]+") do
      if vim.tbl_contains(project.excluded, part) then
        relative = nil
        break
      end
    end
  end
  local current = relative and path or nil
  if current == state.current then
    return
  end

  state.current = current
  if current then
    for parent in vim.fs.parents(current) do
      state.expanded[parent] = true
      if parent == state.root.path then
        break
      end
    end
  end
  render(state, current)
end

function M.focus_editor()
  local tab = api.nvim_get_current_tabpage()
  local state = tabs[tab]
  if not is_open(state) or api.nvim_get_current_win() ~= state.win then
    return
  end
  if state.editor and api.nvim_win_is_valid(state.editor) and api.nvim_win_get_tabpage(state.editor) == tab then
    api.nvim_set_current_win(state.editor)
  else
    vim.cmd("rightbelow vnew")
  end
end

local function activate(state, enter_directory)
  local node = selected(state)
  if node.directory then
    if enter_directory and state.expanded[node.path] then
      local row = api.nvim_win_get_cursor(state.win)[1]
      if state.rows[row + 1] and state.rows[row + 1].parent == node.path then
        api.nvim_win_set_cursor(state.win, { row + 1, 0 })
      end
    else
      state.expanded[node.path] = not state.expanded[node.path]
      render(state)
    end
    return
  end
  M.focus_editor()
  vim.cmd("edit " .. vim.fn.fnameescape(node.path))
end

local toggle

local function open(root)
  local tab = api.nvim_get_current_tabpage()
  local state = tabs[tab]
  if not state or state.root.path ~= root then
    state = {
      root = { path = root, real = uv.fs_realpath(root) or root, name = vim.fs.basename(root), directory = true },
      expanded = { [root] = true },
    }
    tabs[tab] = state
  end
  state.editor = api.nvim_get_current_win()
  state.current, state.rows, state.children = nil, {}, {}
  state.buf = api.nvim_create_buf(false, true)
  vim.bo[state.buf].bufhidden = "wipe"
  vim.bo[state.buf].filetype = "editor_tree"
  vim.b[state.buf].editor_project_root = root
  local width = math.min(30, math.max(18, math.floor(vim.o.columns * 0.28)))
  state.win = api.nvim_open_win(state.buf, false, { split = "left", win = -1, width = width })
  local options = {
    number = false,
    relativenumber = false,
    signcolumn = "no",
    foldcolumn = "0",
    statuscolumn = "",
    list = false,
    spell = false,
    wrap = false,
    cursorline = true,
    winfixwidth = true,
    winbar = "%#EditorSidebarTitle#  Files%*",
    winhighlight = "Normal:EditorSidebar,NormalNC:EditorSidebar,CursorLine:EditorSidebarCursor,EndOfBuffer:EditorSidebar",
  }
  for name, value in pairs(options) do
    vim.wo[state.win][0][name] = value
  end

  local function map(key, action, desc)
    vim.keymap.set("n", key, action, { buffer = state.buf, desc = desc })
  end
  map("<CR>", function() activate(state, false) end, "Open file or toggle directory")
  map("l", function() activate(state, true) end, "Open file or enter directory")
  map("h", function()
    local node = selected(state)
    if state.expanded[node.path] then
      state.expanded[node.path] = nil
      render(state)
    elseif node.parent then
      render(state, node.parent)
    end
  end, "Collapse directory or select parent")
  map("R", function()
    state.children = {}
    render(state)
  end, "Refresh tree")
  map("q", toggle, "Close tree")
  follow(state)
  if #state.rows == 0 then
    render(state)
  end
  api.nvim_set_current_win(state.win)
end

toggle = function()
  local state = tabs[api.nvim_get_current_tabpage()]
  if is_open(state) then
    if #api.nvim_tabpage_list_wins(0) == 1 then
      vim.cmd("rightbelow vnew")
    end
    api.nvim_win_close(state.win, false)
  else
    open(project.root())
  end
end

function M.setup()
  vim.keymap.set("n", "<leader>e", toggle, { desc = "Toggle file tree" })
  local group = api.nvim_create_augroup("EditorFileTree", { clear = true })
  api.nvim_create_autocmd("User", {
    group = group,
    pattern = "EditorGitStatusUpdated",
    callback = function(event)
      for _, state in pairs(tabs) do
        if is_open(state) and vim.fs.relpath(event.data.root, state.root.path) then
          state.children = {}
          render(state)
        end
      end
    end,
  })
  api.nvim_create_autocmd("WinResized", {
    group = group,
    callback = function()
      local state = tabs[api.nvim_get_current_tabpage()]
      if is_open(state) and vim.tbl_contains(vim.v.event.windows or {}, state.win) then
        render(state)
      end
    end,
  })
  api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
    group = group,
    callback = function()
      local state = tabs[api.nvim_get_current_tabpage()]
      if is_open(state) then
        follow(state)
      end
    end,
  })
  api.nvim_create_autocmd("BufEnter", {
    group = group,
    callback = function(event)
      local path = api.nvim_buf_get_name(event.buf)
      if vim.bo[event.buf].buftype ~= "" or path == "" or vim.fn.isdirectory(path) == 0 then
        return
      end
      vim.schedule(function()
        if api.nvim_get_current_buf() ~= event.buf then
          return
        end
        api.nvim_win_set_buf(0, api.nvim_create_buf(true, false))
        api.nvim_buf_delete(event.buf, {})
        local state = tabs[api.nvim_get_current_tabpage()]
        if is_open(state) then
          api.nvim_win_close(state.win, false)
        end
        open(vim.fs.normalize(path))
      end)
    end,
  })
  api.nvim_create_autocmd("TabClosed", {
    group = group,
    callback = function()
      for tab in pairs(tabs) do
        if not api.nvim_tabpage_is_valid(tab) then
          tabs[tab] = nil
        end
      end
    end,
  })
end

return M
