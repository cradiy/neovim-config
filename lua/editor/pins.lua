local M = {}

local api = vim.api
local project = require("editor.project")
local ns = api.nvim_create_namespace("editor_pins")

local store_cache
local state = {
  win = nil,
  buf = nil,
  root = nil,
  origin_path = nil,
}

local function store_path()
  return vim.fs.joinpath(vim.fn.stdpath("state"), "editor-pins.json")
end

local function load_store()
  if store_cache then
    return store_cache
  end
  local path = store_path()
  local fd = vim.uv.fs_open(path, "r", 438)
  if fd then
    local stat = vim.uv.fs_fstat(fd)
    local raw = stat and stat.size > 0 and vim.uv.fs_read(fd, stat.size, 0) or nil
    vim.uv.fs_close(fd)
    if raw then
      local ok, decoded = pcall(vim.json.decode, raw)
      if ok and type(decoded) == "table" then
        store_cache = decoded
        return store_cache
      end
    end
  end
  store_cache = {}
  return store_cache
end

local function save_store()
  local path = store_path()
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  local ok, encoded = pcall(vim.json.encode, store_cache or {})
  if not ok then
    return
  end
  local fd = vim.uv.fs_open(path, "w", 438)
  if fd then
    vim.uv.fs_write(fd, encoded)
    vim.uv.fs_close(fd)
  end
end

local function normalize(path)
  if not path or path == "" then
    return ""
  end
  return vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
end

local function list_for(root)
  local key = normalize(root or project.root())
  local store = load_store()
  if type(store[key]) ~= "table" then
    store[key] = {}
  end
  return store[key], key
end

function M.index_of(path, root)
  local target = normalize(path)
  if target == "" then
    return nil
  end
  local items = list_for(root)
  for idx, item in ipairs(items) do
    if item == target then
      return idx
    end
  end
  return nil
end

function M.toggle(buf)
  buf = buf or api.nvim_get_current_buf()
  if vim.bo[buf].buftype ~= "" then
    vim.notify("Only normal files can be pinned", vim.log.levels.WARN)
    return
  end
  local path = normalize(api.nvim_buf_get_name(buf))
  if path == "" then
    vim.notify("Save the file before pinning", vim.log.levels.WARN)
    return
  end
  local root = project.buffer_root(buf)
  local items = list_for(root)
  local rel = vim.fs.relpath(root, path) or vim.fn.fnamemodify(path, ":~:.")
  for idx, item in ipairs(items) do
    if item == path then
      table.remove(items, idx)
      save_store()
      vim.notify("Unpinned: " .. rel, vim.log.levels.INFO)
      vim.cmd.redrawstatus()
      return
    end
  end
  items[#items + 1] = path
  save_store()
  vim.notify(("Pinned #%d: %s"):format(#items, rel), vim.log.levels.INFO)
  vim.cmd.redrawstatus()
end

function M.jump(index)
  local root = project.root()
  local items = list_for(root)
  local target = items[index]
  if not target then
    vim.notify(("No file pinned at slot #%d"):format(index), vim.log.levels.INFO)
    return
  end
  if not vim.uv.fs_stat(target) then
    vim.notify("Pinned file no longer exists: " .. vim.fn.fnamemodify(target, ":t"), vim.log.levels.WARN)
    return
  end
  require("editor.tree").focus_editor()
  vim.cmd("edit " .. vim.fn.fnameescape(target))
end

local function is_open()
  return state.win ~= nil and state.win:valid() and state.buf ~= nil and api.nvim_buf_is_valid(state.buf)
end

local function close()
  if state.win and state.win:valid() then
    state.win:close()
  end
  state.win = nil
  state.buf = nil
end

local function build_footer(width)
  local presets = {
    {
      { "CR/1-9", "Jump" },
      { "J/K", "Move" },
      { "d", "Remove" },
      { "a", "Pin Cur" },
      { "C", "Clear" },
      { "q", "Close" },
    },
    {
      { "CR/1-9", "Jump" },
      { "J/K", "Move" },
      { "d", "Del" },
      { "C", "Clr" },
      { "q", "Quit" },
    },
  }
  local function to_chunks(items)
    local chunks = { { " ", "EditorConfirmTitle" } }
    local total = 1
    for i, item in ipairs(items) do
      local k = " " .. item[1] .. " "
      local d = " " .. item[2] .. (i < #items and "  " or " ")
      chunks[#chunks + 1] = { k, "EditorPackKey" }
      chunks[#chunks + 1] = { d, "EditorConfirmTitle" }
      total = total + vim.fn.strdisplaywidth(k) + vim.fn.strdisplaywidth(d)
    end
    return chunks, total
  end
  local limit = math.max(20, width - 4)
  for _, preset in ipairs(presets) do
    local chunks, total = to_chunks(preset)
    if total <= limit then
      return chunks
    end
  end
  return (to_chunks(presets[#presets]))
end

local function render()
  if not is_open() then
    return
  end
  local items = list_for(state.root)
  local buf = state.buf
  local lines = {}
  local hl_specs = {}
  local right_marks = {}

  if #items == 0 then
    lines[1] = ""
    lines[2] = "  No pinned files in this project yet."
    lines[3] = "  Press <Space>ha in any file to pin it here."
    hl_specs[#hl_specs + 1] = { 1, 0, #lines[2], "EditorPackMuted" }
    hl_specs[#hl_specs + 1] = { 2, 0, #lines[3], "EditorPackMuted" }
  else
    for idx, path in ipairs(items) do
      local exists = vim.uv.fs_stat(path) ~= nil
      local name = vim.fs.basename(path)
      local rel = vim.fs.relpath(state.root, path) or vim.fn.fnamemodify(path, ":~:.")
      local dir = vim.fn.fnamemodify(rel, ":h")
      local icon, icon_hl = MiniIcons.get("file", name)
      local is_cur = path == state.origin_path
      local chunks = {}

      local function push(text, group)
        local col = #table.concat(chunks)
        chunks[#chunks + 1] = text
        if group then
          hl_specs[#hl_specs + 1] = { idx - 1, col, col + #text, group }
        end
      end

      push("  ", nil)
      local slot = idx <= 9 and (" " .. idx .. " ") or " · "
      push(slot, is_cur and "EditorPackSelected" or "EditorPackKey")
      push("  ", nil)
      push(icon .. " ", icon_hl)
      push(name, not exists and "EditorPackError" or (is_cur and "EditorPackSelected" or "EditorPackHeader"))
      if dir ~= "." and dir ~= "" then
        push("  " .. dir, "EditorPackMuted")
      end

      lines[idx] = table.concat(chunks)
      if not exists then
        right_marks[idx] = { { "✗ missing  ", "EditorPackError" } }
      elseif is_cur then
        right_marks[idx] = { { "● current  ", "EditorPackActive" } }
      end
    end
  end

  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.wo[state.win.win].cursorline = #items > 0

  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, h in ipairs(hl_specs) do
    api.nvim_buf_set_extmark(buf, ns, h[1], h[2], { end_col = h[3], hl_group = h[4] })
  end
  for row, virt in pairs(right_marks) do
    api.nvim_buf_set_extmark(buf, ns, row - 1, 0, {
      virt_text = virt,
      virt_text_pos = "right_align",
      hl_mode = "combine",
    })
  end
end

function M.open()
  if is_open() then
    api.nvim_set_current_win(state.win.win)
    render()
    return
  end
  local origin_buf = api.nvim_get_current_buf()
  state.root = project.root()
  state.origin_path = vim.bo[origin_buf].buftype == "" and normalize(api.nvim_buf_get_name(origin_buf)) or nil

  local items = list_for(state.root)
  local width = math.min(78, math.max(54, math.floor(vim.o.columns * 0.72)))
  local height = math.min(18, math.max(7, #items + 2))
  local title = " 󰐃 Pins · " .. vim.fs.basename(state.root) .. " "

  state.win = Snacks.win({
    title = title,
    title_pos = "left",
    footer = build_footer(width),
    footer_pos = "center",
    border = "rounded",
    width = width,
    height = height,
    backdrop = 55,
    bo = {
      buftype = "nofile",
      bufhidden = "wipe",
      swapfile = false,
      modifiable = false,
      filetype = "editor_pins",
    },
    wo = {
      cursorline = true,
      number = false,
      relativenumber = false,
      signcolumn = "no",
      foldcolumn = "0",
      wrap = false,
      winblend = 0,
      winhighlight = "NormalFloat:NormalFloat,FloatBorder:EditorConfirmBorder,FloatTitle:FloatTitle,FloatFooter:EditorConfirmTitle,CursorLine:EditorPackCursorLine",
    },
    on_close = function()
      state.win = nil
      state.buf = nil
    end,
  })
  state.buf = state.win.buf

  local function map(lhs, rhs, desc)
    vim.keymap.set("n", lhs, rhs, { buffer = state.buf, silent = true, nowait = true, desc = desc })
  end

  local function jump_index(idx)
    close()
    M.jump(idx)
  end

  map("q", close, "Close pin panel")
  map("<Esc>", close, "Close pin panel")
  map("<CR>", function()
    local list = list_for(state.root)
    local row = api.nvim_win_get_cursor(state.win.win)[1]
    if list[row] then
      jump_index(row)
    end
  end, "Jump to selected pin")
  map("l", function()
    local list = list_for(state.root)
    local row = api.nvim_win_get_cursor(state.win.win)[1]
    if list[row] then
      jump_index(row)
    end
  end, "Jump to selected pin")

  for i = 1, 9 do
    map(tostring(i), function()
      local list = list_for(state.root)
      if list[i] then
        jump_index(i)
      end
    end, "Jump to pin #" .. i)
  end

  local function remove_current()
    local list = list_for(state.root)
    local row = api.nvim_win_get_cursor(state.win.win)[1]
    if not list[row] then
      return
    end
    table.remove(list, row)
    save_store()
    render()
    if #list > 0 then
      api.nvim_win_set_cursor(state.win.win, { math.min(row, #list), 0 })
    end
    vim.cmd.redrawstatus()
  end

  map("d", remove_current, "Remove pin")
  map("x", remove_current, "Remove pin")

  map("J", function()
    local list = list_for(state.root)
    local row = api.nvim_win_get_cursor(state.win.win)[1]
    if row >= #list or not list[row] then
      return
    end
    list[row], list[row + 1] = list[row + 1], list[row]
    save_store()
    render()
    api.nvim_win_set_cursor(state.win.win, { row + 1, 0 })
    vim.cmd.redrawstatus()
  end, "Move pin down")

  map("K", function()
    local list = list_for(state.root)
    local row = api.nvim_win_get_cursor(state.win.win)[1]
    if row <= 1 or not list[row] then
      return
    end
    list[row], list[row - 1] = list[row - 1], list[row]
    save_store()
    render()
    api.nvim_win_set_cursor(state.win.win, { row - 1, 0 })
    vim.cmd.redrawstatus()
  end, "Move pin up")

  map("a", function()
    if not state.origin_path or state.origin_path == "" then
      vim.notify("No file buffer to pin", vim.log.levels.WARN)
      return
    end
    local list = list_for(state.root)
    if not vim.tbl_contains(list, state.origin_path) then
      list[#list + 1] = state.origin_path
      save_store()
      render()
      vim.cmd.redrawstatus()
    end
  end, "Pin current file")

  map("C", function()
    local list = list_for(state.root)
    if #list == 0 then
      return
    end
    for i = #list, 1, -1 do
      list[i] = nil
    end
    save_store()
    render()
    vim.cmd.redrawstatus()
  end, "Clear project pins")

  render()
end

function M.rebase(source, target)
  local src, dst = normalize(source), normalize(target)
  if src == "" or dst == "" or src == dst then
    return
  end
  local store = load_store()
  local changed = false
  local prefix = src .. "/"
  for _, items in pairs(store) do
    if type(items) == "table" then
      for i, item in ipairs(items) do
        if item == src then
          items[i] = dst
          changed = true
        elseif vim.startswith(item, prefix) then
          items[i] = dst .. item:sub(#src + 1)
          changed = true
        end
      end
    end
  end
  if changed then
    save_store()
    if is_open() then
      render()
    end
    vim.cmd.redrawstatus()
  end
end

function M.remove_path(path)
  local target = normalize(path)
  if target == "" then
    return
  end
  local store = load_store()
  local changed = false
  local prefix = target .. "/"
  for _, items in pairs(store) do
    if type(items) == "table" then
      for i = #items, 1, -1 do
        local item = items[i]
        if item == target or vim.startswith(item, prefix) then
          table.remove(items, i)
          changed = true
        end
      end
    end
  end
  if changed then
    save_store()
    if is_open() then
      render()
    end
    vim.cmd.redrawstatus()
  end
end

function M.setup()
  vim.keymap.set("n", "<leader>ha", function() M.toggle() end, { desc = "Toggle pin current file" })
  vim.keymap.set("n", "<leader>hh", M.open, { desc = "Open pinned files" })
  for i = 1, 5 do
    vim.keymap.set("n", "<leader>" .. i, function() M.jump(i) end, { desc = "Jump to pinned file #" .. i })
  end
end

return M
