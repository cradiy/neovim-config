local M = {}
local api = vim.api
local uv = vim.uv
local project = require("editor.project")
local git_status = require("editor.git_status")
local files = require("editor.tree_files")
local namespace = api.nvim_create_namespace("EditorFileTree")
local active_line_ns = api.nvim_create_namespace("EditorFileTreeActiveLine")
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

local function filter_labels(state, compact)
  local parts = {}
  if state.show_hidden then
    parts[#parts + 1] = compact and "H" or "󰈈 H"
  end
  if state.show_ignored then
    parts[#parts + 1] = compact and "I" or "󰜺 I"
  end
  return table.concat(parts, " ")
end

function M.tabline_header()
  local state = tabs[api.nvim_get_current_tabpage()]
  local title = "󰙅 Files"
  if not is_open(state) then
    return title
  end
  local filters = filter_labels(state, false)
  if filters == "" then
    return title
  end
  local width = api.nvim_win_get_width(state.win) - 2
  local gap = width - vim.fn.strdisplaywidth(title) - vim.fn.strdisplaywidth(filters)
  if gap < 1 then
    filters = filter_labels(state, true)
    gap = width - vim.fn.strdisplaywidth(title) - vim.fn.strdisplaywidth(filters)
  end
  return title .. string.rep(" ", math.max(1, gap)) .. filters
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
  local filters = filter_labels(state, false)
  local badge = filters ~= "" and ("%#EditorSidebarTitleBadge#" .. filters .. " ") or " "
  local heading = uses_tabline_heading(state) and ""
    or ("%#EditorSidebarTitle# 󰙅 Files%=" .. badge)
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
      local is_link = kind == "link"
      if is_link then
        real = uv.fs_realpath(path)
        local stat = real and uv.fs_stat(real)
        kind = stat and stat.type
        if kind == "directory" and vim.fs.relpath(real, directory.real) then
          kind = nil -- A directory alias may point back into its own ancestry.
        end
      end
      if kind == "directory" or kind == "file" then
        entries[#entries + 1] = {
          name = name,
          path = path,
          real = real,
          parent = directory.path,
          directory = kind == "directory",
          is_link = is_link,
        }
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

local function update_active_line(state)
  if not is_open(state) then
    return
  end
  api.nvim_buf_clear_namespace(state.buf, active_line_ns, 0, -1)
  if not state.active_row then
    return
  end
  local cursor_row = api.nvim_win_get_cursor(state.win)[1]
  if cursor_row ~= state.active_row then
    api.nvim_buf_set_extmark(state.buf, active_line_ns, state.active_row - 1, 0, {
      line_hl_group = "EditorSidebarActiveLine",
      priority = 10,
    })
  end
end

local function selected(state)
  return state.rows[api.nvim_win_get_cursor(state.win)[1]]
end

function M.selected_info()
  local state = tabs[api.nvim_get_current_tabpage()]
  if not is_open(state) then
    return nil
  end
  local cursor_row = api.nvim_win_get_cursor(state.win)[1]
  local node = state.rows[cursor_row]
  if not node then
    return nil
  end
  local is_root = node.parent == nil
  local rel = vim.fs.relpath(state.root.path, node.path)
  local dir = ""
  if not is_root and rel and rel ~= "." then
    local parent_rel = vim.fs.dirname(rel)
    if parent_rel and parent_rel ~= "." then
      dir = parent_rel .. "/"
    end
  end
  return {
    name = node.name,
    dir = dir,
    path = node.path,
    directory = node.directory,
    expanded = node.directory and state.expanded[node.path] == true or false,
    is_root = is_root,
    is_link = node.is_link == true,
    row = cursor_row,
    total = #state.rows,
    show_hidden = state.show_hidden == true,
    show_ignored = state.show_ignored == true,
  }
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
    or (state.project_root and git_status.for_path(state.project_root))
  local ignored = repo and repo.ignored or {}
  local root_in_repo = repo and (state.root.path == repo.root or vim.fs.relpath(repo.root, state.root.path) ~= nil)
  local root_ignored = root_in_repo and ignored[state.root.path] or false
  if root_in_repo and state.root.path ~= repo.root and not root_ignored then
    for parent in vim.fs.parents(state.root.path) do
      if parent == repo.root or ignored[parent] then
        root_ignored = ignored[parent]
        break
      end
    end
  end
  local active_ancestors = {}
  if state.current then
    for parent in vim.fs.parents(state.current) do
      active_ancestors[parent] = true
      if parent == state.root.path then
        break
      end
    end
  end
  local default_dir_icon = MiniIcons.get("directory", "__default__")
  local width = api.nvim_win_get_width(state.win)
  local target_row, parent_row, active_row = nil, 1, nil
  update_heading(state)

  local function add(node, depth, is_ignored, guides)
    local row = #lines + 1
    local is_root = depth == 0
    local active = node.path == state.current
    local is_hidden = not is_root and node.name:sub(1, 1) == "."
    local is_transfer = transfer and transfer.path == node.path
    local is_transfer_move = is_transfer and transfer.action ~= "Copy"
    local expanded = node.directory and state.expanded[node.path]
    local chunks, row_hl = {}, {}
    local col = 0
    local function push(text, hl)
      if text == "" then
        return
      end
      chunks[#chunks + 1] = text
      local next_col = col + #text
      if hl then
        row_hl[#row_hl + 1] = { col, next_col, hl }
      end
      col = next_col
    end

    if active then
      push("▎ ", "EditorSidebarCurrent")
      active_row = row
    else
      push("  ")
    end

    for _, is_active_guide in ipairs(guides) do
      push("│ ", is_active_guide and "EditorSidebarIndentActive" or "EditorSidebarIndent")
    end

    if not is_root then
      if node.directory then
        local chevron = expanded and " " or " "
        local chevron_hl = active_ancestors[node.path] and "EditorSidebarChevronActive" or "EditorSidebarChevron"
        push(chevron, chevron_hl)
      else
        push("  ")
      end
    end

    local icon, icon_highlight
    if is_root then
      icon = expanded and "󱉭" or "󰉋"
      icon_highlight = "EditorSidebarRootIcon"
    elseif node.directory then
      icon, icon_highlight = MiniIcons.get("directory", node.name)
      if icon == default_dir_icon then
        icon = expanded and "" or ""
        icon_highlight = is_ignored and "EditorSidebarIgnored" or "EditorSidebarFolderIcon"
      elseif is_ignored then
        icon_highlight = "EditorSidebarIgnored"
      end
    else
      icon, icon_highlight = MiniIcons.get("file", node.name)
      if is_ignored then
        icon_highlight = "EditorSidebarIgnored"
      end
    end
    push(icon, icon_highlight)
    push(" ")

    local right_chunks = {}
    local badge_width = 0
    local function add_badge(text, hl)
      right_chunks[#right_chunks + 1] = { text, hl }
      badge_width = badge_width + vim.fn.strdisplaywidth(text)
    end

    local file_mark = repo and repo.files[node.path] or nil
    if is_transfer then
      local symbol = transfer.action == "Copy" and "󰆏 " or "󰆐 "
      local badge_hl = transfer.action == "Copy" and "EditorSidebarTransferCopyBadge" or "EditorSidebarTransferMoveBadge"
      add_badge(" " .. symbol .. transfer.action .. " ", badge_hl)
    elseif is_root and root_in_repo and repo and repo.branch and repo.branch ~= "" and width >= 24 then
      local branch = fit_name(vim.fn.strtrans(repo.branch), math.max(6, math.floor(width * 0.38)))
      add_badge("  " .. branch .. " ", "EditorSidebarBranch")
    elseif not is_root and not root_in_repo and repo and node.path == repo.root and repo.branch and repo.branch ~= "" and width >= 24 then
      local branch = fit_name(vim.fn.strtrans(repo.branch), math.max(6, math.floor(width * 0.34)))
      add_badge("  " .. branch .. " ", "EditorSidebarBranch")
    elseif repo then
      local dir_mark = not is_root and node.directory and repo.directories[node.path] or nil
      local mark = file_mark or dir_mark
      if mark then
        add_badge(" " .. (file_mark and mark.symbol or "•") .. " ", mark.group)
      end
    end

    local prefix_width = vim.fn.strdisplaywidth(table.concat(chunks))
    local link_suffix = node.is_link and " ↗" or ""
    local link_width = node.is_link and vim.fn.strdisplaywidth(link_suffix) or 0
    local reserved = badge_width > 0 and (badge_width + 1) or 1
    local name = fit_name(vim.fn.strtrans(node.name), math.max(1, width - prefix_width - link_width - reserved))

    local text_group = "EditorSidebar"
    if is_root then
      text_group = "EditorSidebarRoot"
    elseif active then
      text_group = "EditorSidebarCurrent"
    elseif is_transfer_move then
      text_group = "EditorSidebarTransferMove"
    elseif is_ignored then
      text_group = "EditorSidebarIgnored"
    elseif file_mark then
      text_group = file_mark.group
    elseif node.directory then
      text_group = "EditorSidebarDirectory"
    elseif is_hidden then
      text_group = "EditorSidebarHidden"
    end
    push(name, text_group)
    if node.is_link then
      push(link_suffix, "EditorSidebarSymlink")
    end

    lines[row] = table.concat(chunks)
    rows[row] = node
    highlights[row] = row_hl
    if #right_chunks > 0 then
      badges[row] = right_chunks
    end
    if node.path == target then
      target_row = row
    elseif target and node.directory and vim.startswith(target, node.path .. "/") then
      parent_row = row
    end
    if expanded then
      local child_guides = guides
      if not is_root then
        child_guides = vim.list_extend(vim.deepcopy(guides), { active_ancestors[node.path] == true })
      end
      for _, child in ipairs(children(state, node)) do
        local hidden = child.name:sub(1, 1) == "."
        local ignored_child = is_ignored or ignored[child.path]
        if (state.show_hidden or not hidden) and (state.show_ignored or not ignored_child) then
          add(child, depth + 1, ignored_child, child_guides)
        end
      end
    end
  end

  add(state.root, 0, root_ignored, {})
  state.rows = rows
  state.active_row = active_row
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
      virt_text = badge,
      virt_text_pos = "right_align",
      hl_mode = "combine",
    })
  end
  api.nvim_win_set_cursor(state.win, { target_row or parent_row, 0 })
  update_active_line(state)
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

local function preview_image(state)
  local node = selected(state)
  local image = require("editor.image")
  if not node or node.directory or not image.can_preview(node.path) then
    vim.notify("Select an image to preview", vim.log.levels.INFO)
    return
  end
  image.preview(node.path)
end

local function open_system(state)
  local node = selected(state)
  if not node then
    return
  end
  local ok, err = files.open_system(node.path)
  if not ok then
    vim.notify(err, vim.log.levels.ERROR)
    return
  end
  local label = vim.fn.strtrans(node.name) .. (node.directory and "/" or "")
  vim.notify("Opened " .. label, vim.log.levels.INFO)
end

local function open_split(state, command)
  local node = selected(state)
  if not node or node.directory then
    return
  end
  M.focus_editor()
  vim.cmd(command .. " " .. vim.fn.fnameescape(node.path))
end

local function copy_path(state, absolute)
  local node = selected(state)
  if not node then
    return
  end
  local value = absolute and node.path or (vim.fs.relpath(state.root.path, node.path) or node.name)
  vim.fn.setreg("+", value)
  vim.fn.setreg('"', value)
  vim.notify("Copied " .. vim.fn.strtrans(value), vim.log.levels.INFO)
end

local function target_directory(state)
  local node = selected(state)
  if not node then
    return state.root.path
  end
  return node.directory and node.path or node.parent or state.root.path
end

local function search_in_directory(state, source)
  local dir = target_directory(state)
  M.focus_editor()
  Snacks.picker[source]({ cwd = dir, hidden = true, exclude = project.excluded })
end

local function set_root(state, new_root, focus_path)
  if not new_root or new_root == "" or new_root == state.root.path then
    return
  end
  state.root = root_node(new_root)
  state.project_root = new_root
  state.expanded = { [new_root] = true }
  state.children = {}
  state.current = nil
  vim.b[state.buf].editor_project_root = new_root
  render(state, focus_path or new_root)
  git_status.refresh(state.buf)
end

local function expand_parent(state)
  local old_root = state.root.path
  local parent = vim.fs.dirname(old_root)
  if not parent or parent == "" or parent == old_root then
    return
  end
  local cursor = selected(state)
  state.project_root = state.project_root or old_root
  state.root = root_node(parent)
  state.expanded[parent] = true
  state.expanded[old_root] = true
  state.children[parent] = nil
  render(state, (cursor and cursor.path) or old_root)
  git_status.refresh(state.buf)
end

local function show_help()
  local sections = {
    {
      title = "Navigation & Open",
      rows = {
        { "<CR> / l", "Open file or toggle folder" },
        { "h", "Collapse folder or select parent" },
        { "<BS>", "Expand parent directory (keep tree)" },
        { "s / S", "Open in horizontal / vertical split" },
        { "o", "Open with system default app" },
        { "p", "Preview selected image" },
        { ". / -", "Set folder as root / switch to parent" },
      },
    },
    {
      title = "File Operations",
      rows = {
        { "a", "Create file or folder (end with /)" },
        { "r", "Rename file or folder" },
        { "d", "Move file or folder to Trash" },
        { "m / c", "Mark for Move / Copy" },
        { "v / Esc", "Apply / cancel marked operation" },
        { "y / Y", "Copy relative / absolute path" },
      },
    },
    {
      title = "Search & View",
      rows = {
        { "gf / g/", "Find files / grep in selected folder" },
        { "H / I", "Toggle hidden / Git-ignored entries" },
        { "R / q", "Refresh tree / close tree" },
      },
    },
  }

  local lines, spans = {}, {}
  for idx, section in ipairs(sections) do
    if idx > 1 then
      lines[#lines + 1] = ""
    end
    local header = "  " .. section.title
    lines[#lines + 1] = header
    spans[#spans + 1] = { #lines - 1, 2, #header, "EditorSidebarRoot" }
    for _, item in ipairs(section.rows) do
      local key_pad = item[1] .. string.rep(" ", math.max(1, 12 - vim.fn.strdisplaywidth(item[1])))
      local line = "    " .. key_pad .. item[2]
      lines[#lines + 1] = line
      spans[#spans + 1] = { #lines - 1, 4, 4 + #item[1], "SnacksDashboardKey" }
      spans[#spans + 1] = { #lines - 1, 4 + #key_pad, #line, "NormalFloat" }
    end
  end

  local help_ns = api.nvim_create_namespace("EditorTreeHelp")
  local win = Snacks.win({
    position = "float",
    width = 56,
    height = #lines + 2,
    border = "rounded",
    title = " 󰙅 File Tree Shortcuts ",
    title_pos = "center",
    footer = " q / Esc / ?  Close ",
    footer_pos = "center",
    enter = true,
    minimal = true,
    bo = { filetype = "editor_tree_help", modifiable = true, bufhidden = "wipe" },
    wo = {
      winblend = 0,
      cursorline = false,
      winhighlight = "NormalFloat:NormalFloat,FloatBorder:EditorConfirmBorder,FloatTitle:FloatTitle,FloatFooter:EditorConfirmTitle",
    },
    keys = {
      q = "close",
      ["<Esc>"] = "close",
      ["?"] = "close",
    },
  })
  api.nvim_buf_set_lines(win.buf, 0, -1, false, lines)
  vim.bo[win.buf].modifiable = false
  for _, span in ipairs(spans) do
    vim.hl.range(win.buf, help_ns, span[4], { span[1], span[2] }, { span[1], span[3] })
  end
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

local function render_open_trees()
  for _, state in pairs(tabs) do
    if is_open(state) then
      render(state)
    end
  end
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
  render_open_trees()
  vim.cmd.redrawstatus()
end

local function cancel_transfer()
  if transfer and not transfer.running then
    transfer = nil
    render_open_trees()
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
      render_open_trees()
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

local function default_root()
  local cwd = vim.fn.getcwd(-1)
  if cwd and cwd ~= "" and vim.fn.isdirectory(cwd) == 1 then
    return vim.fs.normalize(cwd)
  end
  return vim.fs.normalize(project.root())
end

local function open(root)
  local tab = api.nvim_get_current_tabpage()
  local state = tabs[tab]
  if not state or state.root.path ~= root then
    state = {
      root = root_node(root),
      project_root = root,
      expanded = { [root] = true },
    }
    tabs[tab] = state
  end
  state.project_root = state.project_root or root
  state.editor = api.nvim_get_current_win()
  state.current, state.rows, state.children = nil, {}, {}
  state.buf = api.nvim_create_buf(false, true)
  vim.bo[state.buf].bufhidden = "wipe"
  vim.bo[state.buf].filetype = "editor_tree"
  vim.b[state.buf].editor_project_root = state.project_root
  local width = math.min(34, math.max(22, math.floor(vim.o.columns * 0.26)))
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
    winhighlight = "Normal:EditorSidebar,NormalNC:EditorSidebar,CursorLine:EditorSidebarCursor,EndOfBuffer:EditorSidebar,WinSeparator:EditorSidebarSeparator",
  }
  for name, value in pairs(options) do
    vim.wo[state.win][0][name] = value
  end

  local function map(key, action, desc)
    vim.keymap.set("n", key, action, { buffer = state.buf, desc = desc })
  end
  map("<CR>", function() activate(state) end, "Open file or toggle directory")
  map("l", function() activate(state) end, "Open file or toggle directory")
  map("s", function() open_split(state, "belowright split") end, "Open file in horizontal split")
  map("S", function() open_split(state, "rightbelow vsplit") end, "Open file in vertical split")
  map("y", function() copy_path(state, false) end, "Copy relative path")
  map("Y", function() copy_path(state, true) end, "Copy absolute path")
  map("o", function() open_system(state) end, "Open with system default app")
  map("p", function() preview_image(state) end, "Preview selected image")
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
  map("v", function() apply_transfer(state) end, "Apply marked operation here")
  map("<Esc>", cancel_transfer, "Cancel marked operation")
  map("H", function()
    state.show_hidden = not state.show_hidden
    render(state)
    vim.cmd.redrawtabline()
    vim.cmd.redrawstatus()
  end, "Toggle hidden files")
  map("I", function()
    state.show_ignored = not state.show_ignored
    render(state)
    vim.cmd.redrawtabline()
    vim.cmd.redrawstatus()
  end, "Toggle Git-ignored files")
  map("R", function() refresh(state) end, "Refresh tree")
  map("gf", function() search_in_directory(state, "files") end, "Find files in selected folder")
  map("g/", function() search_in_directory(state, "grep") end, "Search text in selected folder")
  map("<BS>", function() expand_parent(state) end, "Expand parent directory")
  map(".", function() set_root(state, target_directory(state)) end, "Set selected folder as tree root")
  map("-", function()
    local parent = vim.fs.dirname(state.root.path)
    if parent and parent ~= state.root.path then
      set_root(state, parent, state.root.path)
    end
  end, "Switch to parent directory")
  map("?", show_help, "Show file tree shortcuts")
  map("q", toggle, "Close tree")
  api.nvim_create_autocmd("CursorMoved", {
    buffer = state.buf,
    callback = function()
      update_active_line(state)
    end,
  })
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
    local saved = state and state.root and state.root.path
    if saved and vim.fn.isdirectory(saved) == 1 then
      open(saved)
    else
      open(default_root())
    end
  end
end

M.toggle = toggle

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
      local root = vim.fs.normalize(vim.v.event.cwd)
      for _, state in pairs(tabs) do
        if state.root.path ~= root then
          state.root = root_node(root)
          state.project_root = root
          state.expanded, state.children = { [root] = true }, {}
          state.current = nil
          if is_open(state) then
            vim.b[state.buf].editor_project_root = root
            render(state, root)
            git_status.refresh(state.buf)
          end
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
        if not api.nvim_buf_is_valid(event.buf) or api.nvim_get_current_buf() ~= event.buf then
          return
        end
        local root = vim.fs.normalize(path)
        local editor_win = api.nvim_get_current_win()
        local state = tabs[api.nvim_get_current_tabpage()]
        if is_open(state) then
          api.nvim_win_close(state.win, false)
        end
        local other_buf
        for _, b in ipairs(api.nvim_list_bufs()) do
          if b ~= event.buf and vim.bo[b].buflisted and api.nvim_buf_get_name(b) ~= "" then
            other_buf = b
            break
          end
        end
        if other_buf then
          api.nvim_win_set_buf(editor_win, other_buf)
          pcall(api.nvim_buf_delete, event.buf, { force = true })
          open(root)
          return
        end

        pcall(vim.cmd.cd, vim.fn.fnameescape(root))
        local dash_buf = api.nvim_create_buf(false, true)
        api.nvim_win_set_buf(editor_win, dash_buf)
        pcall(api.nvim_buf_delete, event.buf, { force = true })
        open(root)
        if api.nvim_win_is_valid(editor_win) and api.nvim_buf_is_valid(dash_buf) then
          local saved_wo = {
            number = vim.wo[editor_win].number,
            relativenumber = vim.wo[editor_win].relativenumber,
            cursorline = vim.wo[editor_win].cursorline,
            signcolumn = vim.wo[editor_win].signcolumn,
            statuscolumn = vim.wo[editor_win].statuscolumn,
            winhighlight = vim.wo[editor_win].winhighlight,
            foldmethod = vim.wo[editor_win].foldmethod,
            sidescrolloff = vim.wo[editor_win].sidescrolloff,
          }
          Snacks.dashboard.open({ buf = dash_buf, win = editor_win })
          api.nvim_create_autocmd("BufWinLeave", {
            buffer = dash_buf,
            once = true,
            callback = function()
              vim.schedule(function()
                if not api.nvim_win_is_valid(editor_win) then
                  return
                end
                local cur = api.nvim_win_get_buf(editor_win)
                if vim.bo[cur].filetype == "snacks_dashboard" then
                  return
                end
                for k, v in pairs(saved_wo) do
                  pcall(api.nvim_set_option_value, k, v, { scope = "local", win = editor_win })
                end
              end)
            end,
          })
        end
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
