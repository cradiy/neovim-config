local M = {}
local api = vim.api
local uv = vim.uv
local project = require("editor.project")
local git_status = require("editor.git_status")
local files = require("editor.tree_files")
local namespace = api.nvim_create_namespace("EditorFileTree")
local tabs = {}
local transfer

function M.pending_transfer()
  if transfer then
    return transfer.action, transfer.name, transfer.running
  end
end

local function is_open(state)
  return state and state.win and api.nvim_win_is_valid(state.win) and api.nvim_win_get_buf(state.win) == state.buf
end

local function root_node(path)
  return { path = path, real = uv.fs_realpath(path) or path, name = vim.fs.basename(path), directory = true }
end

local function filter_labels(state)
  if state.show_hidden and state.show_ignored then
    return "H  I"
  end
  return state.show_hidden and "H" or state.show_ignored and "I" or ""
end

function M.tabline_header()
  local state = tabs[api.nvim_get_current_tabpage()]
  local title = "Files"
  if not is_open(state) then
    return title
  end
  local filters = filter_labels(state)
  if filters == "" then
    return title
  end
  local width = api.nvim_win_get_width(state.win) - 2
  return title .. string.rep(" ", math.max(1, width - #title - #filters)) .. filters
end

local function top_window(layout)
  while layout[1] == "col" do
    layout = layout[2][1]
  end
  return layout
end

local function uses_tabline_heading(state)
  if vim.o.showtabline ~= 2 or vim.o.tabline ~= "%!v:lua.nvim_bufferline()" then
    return false
  end
  local tab = api.nvim_win_get_tabpage(state.win)
  local layout = top_window(vim.fn.winlayout(api.nvim_tabpage_get_number(tab)))
  if layout[1] ~= "row" then
    return false
  end
  local splits = layout[2]
  local left, right = top_window(splits[1]), top_window(splits[#splits])
  return (left[1] == "leaf" and left[2] == state.win) or (right[1] == "leaf" and right[2] == state.win)
end

local function update_heading(state)
  local heading = uses_tabline_heading(state) and ""
    or "%#EditorSidebarTitle# Files%=" .. filter_labels(state) .. " "
  if vim.wo[state.win].winbar ~= heading then
    vim.wo[state.win].winbar = heading
  end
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
    if name ~= ".git" then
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
  local ignored = repo and repo.ignored or {}
  local root_ignored = ignored[state.root.path]
  if repo and state.root.path ~= repo.root and not root_ignored then
    for parent in vim.fs.parents(state.root.path) do
      if parent == repo.root or ignored[parent] then
        root_ignored = ignored[parent]
        break
      end
    end
  end
  local width = api.nvim_win_get_width(state.win)
  local target_row, parent_row = nil, 1
  update_heading(state)

  local function add(node, depth, is_ignored)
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
    local text_group = node.directory and "EditorSidebarDirectory" or "EditorSidebar"
    if active then
      text_group = "EditorSidebarCurrent"
    elseif is_ignored then
      text_group = "EditorSidebarMuted"
    end
    highlights[row] = {
      { #indent, #prefix, "EditorSidebarMuted" },
      { #prefix, #prefix + #icon, icon_highlight },
      { #label, -1, text_group },
    }
    if active then
      table.insert(highlights[row], { 0, #"▎", "EditorSidebarCurrent" })
    end
    if node.path == target then
      target_row = row
    elseif target and node.directory and vim.startswith(target, node.path .. "/") then
      parent_row = row
    end
    if node.directory and state.expanded[node.path] then
      for _, child in ipairs(children(state, node)) do
        local hidden = child.name:sub(1, 1) == "."
        local ignored_child = is_ignored or ignored[child.path]
        if (state.show_hidden or not hidden) and (state.show_ignored or not ignored_child) then
          add(child, depth + 1, ignored_child)
        end
      end
    end
  end

  add(state.root, 0, root_ignored)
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
  api.nvim_win_set_cursor(state.win, { target_row or parent_row, 0 })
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
      if part == ".git" then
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

local function refresh(state)
  state.children = {}
  render(state)
  git_status.refresh(state.buf)
end

function M.refresh()
  for _, state in pairs(tabs) do
    if is_open(state) then
      refresh(state)
    end
  end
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

local function activate(state)
  local node = selected(state)
  if node.directory then
    state.expanded[node.path] = not state.expanded[node.path]
    render(state)
    return
  end
  M.focus_editor()
  vim.cmd("edit " .. vim.fn.fnameescape(node.path))
end

local function create_entry(state)
  local node = selected(state)
  local parent = node.directory and node.path or node.parent
  vim.ui.input({ prompt = "New file or folder (end with /): " }, function(input)
    if not input or input == "" or not is_open(state) then
      return
    end
    local directory = input:sub(-1) == "/"
    local name = directory and input:sub(1, -2) or input
    if not files.valid_name(name) then
      vim.notify("Enter a single file or folder name", vim.log.levels.WARN)
      return
    end
    local path = vim.fs.joinpath(parent, name)
    local ok, err = files.create(path, directory)
    if not ok then
      vim.notify(err, vim.log.levels.ERROR)
      return
    end
    state.expanded[parent] = true
    state.children[parent] = nil
    render(state, path)
    git_status.refresh(state.buf)
    if not directory then
      M.focus_editor()
      vim.cmd.edit(vim.fn.fnameescape(path))
    end
  end)
end

local function update_renamed_trees(origin, source, target)
  for _, state in pairs(tabs) do
    local new_root = files.rebase(state.root.path, source, target)
    if new_root or vim.fs.relpath(state.root.path, source) or vim.fs.relpath(state.root.path, target) then
      local entry = is_open(state) and selected(state)
      local cursor_path = state == origin and target or entry and (files.rebase(entry.path, source, target) or entry.path)
      if new_root then
        state.root = root_node(new_root)
      end
      local expanded = {}
      for path in pairs(state.expanded) do
        expanded[files.rebase(path, source, target) or path] = true
      end
      state.expanded, state.children = expanded, {}
      state.current = state.current and (files.rebase(state.current, source, target) or state.current)
      if is_open(state) then
        vim.b[state.buf].editor_project_root = state.root.path
        render(state, cursor_path)
        git_status.refresh(state.buf)
      end
    end
  end
end

local function rename_entry(state)
  local node = selected(state)
  if not node.parent then
    vim.notify("Select a file or folder inside the project", vim.log.levels.WARN)
    return
  end
  vim.ui.input({ prompt = "Rename to: ", default = node.name }, function(name)
    if not name or name == "" or name == node.name or not is_open(state) then
      return
    end
    if not files.valid_name(name) then
      vim.notify("Enter a single file or folder name", vim.log.levels.WARN)
      return
    end
    local target = vim.fs.joinpath(node.parent, name)
    local renamed, err = files.rename(node.path, target)
    if renamed then
      update_renamed_trees(state, node.path, target)
    end
    if err then
      vim.notify(err, vim.log.levels.ERROR)
    end
  end)
end

local function confirmation(title, destination, callback)
  Snacks.picker.select({ "No", "Yes" }, {
    prompt = title,
    snacks = {
      prompt = "❯ ",
      layout = {
        hidden = { "preview" },
        layout = {
          backdrop = false,
          width = 0.6,
          min_width = 36,
          max_width = 76,
          height = 4,
          box = "vertical",
          border = "rounded",
          title = "{title}",
          title_pos = "center",
          footer = destination,
          footer_pos = "left",
          wo = { winhighlight = "FloatBorder:EditorConfirmBorder,FloatTitle:EditorConfirmTitle,FloatFooter:EditorConfirmTitle" },
          { win = "input", height = 1, border = "bottom", wo = { winhighlight = "FloatBorder:EditorConfirmBorder" } },
          { win = "list", height = 2, border = "none" },
        },
      },
    },
  }, function(choice)
    callback(choice == "Yes")
  end)
end

local function display_path(path)
  return vim.fn.strtrans(vim.fn.fnamemodify(path, ":~:."))
end

local function trash(state, node, target)
  local moved, err = files.trash(node.path)
  if moved then
    local function removed(path)
      return path and (path == node.path or (node.directory and vim.startswith(path, node.path .. "/")))
    end
    for _, tree in pairs(tabs) do
      if removed(tree.root.path) then
        tree.root = root_node(node.parent)
        tree.expanded = { [node.parent] = true }
        tree.children, tree.current = {}, nil
        if is_open(tree) then
          vim.b[tree.buf].editor_project_root = node.parent
          render(tree, node.parent)
          git_status.refresh(tree.buf)
        end
      elseif vim.fs.relpath(tree.root.path, node.path) then
        tree.children = {}
        for path in pairs(tree.expanded) do
          if removed(path) then
            tree.expanded[path] = nil
          end
        end
        if removed(tree.current) then
          tree.current = nil
        end
        if is_open(tree) then
          render(tree, tree == state and target or nil)
        end
      end
    end
    if is_open(state) then
      git_status.refresh(state.buf)
    end
  end
  if err then
    vim.notify(err, vim.log.levels.ERROR)
  end
end

local function trash_entry(state)
  local node = selected(state)
  if not node.parent then
    vim.notify("Select a file or folder inside the project", vim.log.levels.WARN)
    return
  end
  local row = api.nvim_win_get_cursor(state.win)[1]
  local next_row = row + 1
  while state.rows[next_row] and vim.startswith(state.rows[next_row].path, node.path .. "/") do
    next_row = next_row + 1
  end
  local next_entry, previous_entry = state.rows[next_row], state.rows[row - 1]
  local target = next_entry and next_entry.parent == node.parent and next_entry.path
    or previous_entry and previous_entry.parent == node.parent and previous_entry.path
    or node.parent
  local name = vim.fn.strtrans(node.name) .. (node.directory and "/" or "")
  confirmation("Delete " .. name .. "?", nil, function(confirmed)
    if confirmed and is_open(state) then
      trash(state, node, target)
    end
  end)
end

local function stage_transfer(state, action)
  if transfer and transfer.running then
    return
  end
  local node = selected(state)
  if not node.parent then
    vim.notify("Select a file or folder inside the project", vim.log.levels.WARN)
    return
  end
  transfer = { action = action, path = node.path, name = node.name }
  vim.cmd.redrawstatus()
end

local function cancel_transfer()
  if transfer and not transfer.running then
    transfer = nil
    vim.cmd.redrawstatus()
  end
end

local function refresh_copied_entry(origin, parent, target)
  for _, state in pairs(tabs) do
    if vim.fs.relpath(state.root.path, target) then
      state.children[parent] = nil
      if is_open(state) then
        render(state, state == origin and target or nil)
        git_status.refresh(state.buf)
      end
    end
  end
end

local function execute_transfer(state, pending, parent, target)
  local copying = pending.action == "Copy"
  pending.running = true
  vim.cmd.redrawstatus()
  files.transfer(pending.path, target, copying, function(ok, err)
    if ok then
      transfer = nil
      state.expanded[parent] = true
      if copying then
        refresh_copied_entry(state, parent, target)
      else
        update_renamed_trees(state, pending.path, target)
      end
    else
      pending.running = false
    end
    if err then
      vim.notify(err, vim.log.levels.ERROR)
    end
    vim.cmd.redrawstatus()
  end)
end

local function apply_transfer(state)
  local pending = transfer
  if not pending or pending.running then
    return
  end
  local node = selected(state)
  local parent = node.directory and node.path or node.parent
  local target = vim.fs.joinpath(parent, pending.name)
  if pending.action == "Copy" then
    execute_transfer(state, pending, parent, target)
    return
  end
  confirmation(pending.action .. " " .. vim.fn.strtrans(pending.name) .. "?", " → " .. display_path(parent) .. " ", function(confirmed)
    if transfer ~= pending then
      return
    end
    if confirmed and is_open(state) then
      execute_transfer(state, pending, parent, target)
    else
      cancel_transfer()
    end
  end)
end

local toggle

local function open(root)
  local tab = api.nvim_get_current_tabpage()
  local state = tabs[tab]
  if not state or state.root.path ~= root then
    state = {
      root = root_node(root),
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
    winhighlight = "Normal:EditorSidebar,NormalNC:EditorSidebar,CursorLine:EditorSidebarCursor,EndOfBuffer:EditorSidebar",
  }
  for name, value in pairs(options) do
    vim.wo[state.win][0][name] = value
  end

  local function map(key, action, desc)
    vim.keymap.set("n", key, action, { buffer = state.buf, desc = desc })
  end
  map("<CR>", function() activate(state) end, "Open file or toggle directory")
  map("l", function() activate(state) end, "Open file or toggle directory")
  map("h", function()
    local node = selected(state)
    if state.expanded[node.path] then
      state.expanded[node.path] = nil
      render(state)
    elseif node.parent then
      render(state, node.parent)
    end
  end, "Collapse directory or select parent")
  map("a", function() create_entry(state) end, "Create file or folder")
  map("r", function() rename_entry(state) end, "Rename file or folder")
  map("d", function() trash_entry(state) end, "Move file or folder to Trash")
  map("m", function() stage_transfer(state, "Move") end, "Mark for moving")
  map("c", function() stage_transfer(state, "Copy") end, "Mark for copying")
  map("x", function() stage_transfer(state, "Cut") end, "Cut file or folder")
  map("v", function() apply_transfer(state) end, "Apply marked operation here")
  map("<Esc>", cancel_transfer, "Cancel marked operation")
  map("H", function()
    state.show_hidden = not state.show_hidden
    render(state)
    vim.cmd.redrawtabline()
  end, "Toggle hidden files")
  map("I", function()
    state.show_ignored = not state.show_ignored
    render(state)
    vim.cmd.redrawtabline()
  end, "Toggle Git-ignored files")
  map("R", function() refresh(state) end, "Refresh tree")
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
  api.nvim_create_autocmd("DirChanged", {
    group = group,
    pattern = "global",
    callback = function()
      if vim.v.event.changed_window then
        return
      end
      local root = vim.v.event.cwd
      for _, state in pairs(tabs) do
        if is_open(state) and state.root.path ~= root then
          state.root = root_node(root)
          state.expanded, state.children = { [root] = true }, {}
          state.current = nil
          vim.b[state.buf].editor_project_root = root
          render(state, root)
          git_status.refresh(state.buf)
        end
      end
    end,
  })
  local function refresh_heading(event)
    vim.schedule(function()
      local state = tabs[api.nvim_get_current_tabpage()]
      if is_open(state) then
        if event.event == "BufDelete" then
          vim.cmd.redrawtabline()
        end
        update_heading(state)
      end
    end)
  end
  api.nvim_create_autocmd({ "BufDelete", "TabEnter", "WinNew", "WinClosed" }, {
    group = group,
    callback = refresh_heading,
  })
  api.nvim_create_autocmd("OptionSet", {
    group = group,
    pattern = { "showtabline", "tabline" },
    callback = refresh_heading,
  })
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
