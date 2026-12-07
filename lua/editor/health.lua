local M = {}

local api = vim.api
local ns = api.nvim_create_namespace("editor_health")

local state = {
  win = nil,
  buf = nil,
  origin_buf = nil,
}

local tools = {
  { name = "git", required = true, role = "vim.pack / gitsigns / Diffview" },
  { name = "rg", required = true, role = "Snacks grep & project search" },
  { name = "fd", required = false, role = "Fast file discovery" },
  { name = "yazi", required = false, role = "Floating terminal file manager" },
  { name = "gio", required = false, role = "Trash & system default opener" },
  { name = "magick", alt = "convert", required = false, role = "Image/SVG conversion for Snacks" },
  { name = "cargo", required = false, role = "Rust toolchain" },
  { name = "rust-analyzer", required = false, role = "Rust language server" },
  { name = "node", required = false, role = "JS/TS Mason servers" },
}

local function pad_right(text, width)
  local w = vim.fn.strdisplaywidth(text)
  if w < width then
    return text .. string.rep(" ", width - w)
  end
  return text
end

local function count_mason_packages()
  local dir = vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "packages")
  if not vim.uv.fs_stat(dir) then
    return 0
  end
  local n = 0
  for _, t in vim.fs.dir(dir) do
    if t == "directory" then
      n = n + 1
    end
  end
  return n
end

local function count_ts_parsers()
  local ok, ts = pcall(require, "nvim-treesitter")
  if not ok or type(ts.get_installed) ~= "function" then
    return 0
  end
  local ok2, list = pcall(ts.get_installed)
  return ok2 and type(list) == "table" and #list or 0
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

local function render()
  if not is_open() then
    return
  end

  local buf = state.buf
  local lines = {}
  local hl_specs = {}
  local right_marks = {}

  local function add_line(segments, right)
    local row = #lines + 1
    local chunks = {}
    for _, seg in ipairs(segments) do
      local text, group = seg[1], seg[2]
      local col = #table.concat(chunks)
      chunks[#chunks + 1] = text
      if group then
        hl_specs[#hl_specs + 1] = { row - 1, col, col + #text, group }
      end
    end
    lines[row] = table.concat(chunks)
    if right then
      right_marks[row] = right
    end
  end

  local function add_section(title)
    if #lines > 0 then
      add_line({})
    end
    add_line({ { "  " .. title, "EditorPackHeader" } })
    local w = math.max(20, api.nvim_win_get_width(state.win.win) - 4)
    add_line({ { "  " .. string.rep("─", w), "EditorPackDivider" } })
  end

  local v = vim.version()
  local all_plugs = vim.pack.get(nil, { info = false })
  local active_plugs, unused_plugs = 0, 0
  for _, p in ipairs(all_plugs) do
    if p.active then
      active_plugs = active_plugs + 1
    else
      unused_plugs = unused_plugs + 1
    end
  end
  local lock_path = vim.fs.joinpath(vim.fn.stdpath("config"), "nvim-pack-lock.json")
  local lock_ok = vim.uv.fs_stat(lock_path) ~= nil

  local origin = state.origin_buf and api.nvim_buf_is_valid(state.origin_buf) and state.origin_buf or nil
  local buf_clients = origin and vim.lsp.get_clients({ bufnr = origin }) or {}
  local all_clients = vim.lsp.get_clients()
  local client_names = {}
  for _, c in ipairs(#buf_clients > 0 and buf_clients or all_clients) do
    if c.name and not vim.tbl_contains(client_names, c.name) then
      client_names[#client_names + 1] = c.name
    end
  end

  add_section("Environment & Core")
  add_line(
    { { "  ● ", "EditorPackActive" }, { pad_right("Neovim", 18), "EditorPackName" }, { ("v%d.%d.%d"):format(v.major, v.minor, v.patch), "EditorPackRev" } },
    { { ("theme: %s  "):format(vim.g.colors_name or "default"), "EditorPackMuted" } }
  )
  add_line(
    { { "  ● ", "EditorPackActive" }, { pad_right("Plugins", 18), "EditorPackName" }, { ("%d active"):format(active_plugs), "EditorPackRev" } },
    unused_plugs > 0
      and { { ("○ %d unused  "):format(unused_plugs), "EditorPackUnused" } }
      or { { lock_ok and "󰌾 lockfile synced  " or "✗ lockfile missing  ", lock_ok and "EditorPackActive" or "EditorPackError" } }
  )
  add_line(
    { { "  ● ", "EditorPackActive" }, { pad_right("Treesitter", 18), "EditorPackName" }, { ("%d parsers"):format(count_ts_parsers()), "EditorPackRev" } },
    { { ("Mason: %d pkgs  "):format(count_mason_packages()), "EditorPackMuted" } }
  )
  add_line(
    {
      { #client_names > 0 and "  ● " or "  ○ ", #client_names > 0 and "EditorPackActive" or "EditorPackMuted" },
      { pad_right("Active LSP", 18), "EditorPackName" },
      { #client_names > 0 and table.concat(client_names, ", ") or "none attached yet", #client_names > 0 and "EditorPackRev" or "EditorPackMuted" },
    },
    { { vim.env.SNACKS_KITTY == "true" and "Kitty gfx: on  " or "Kitty gfx: auto  ", "EditorPackMuted" } }
  )

  add_section("External Tools")
  for _, tool in ipairs(tools) do
    local bin = vim.fn.executable(tool.name) == 1 and tool.name
      or (tool.alt and vim.fn.executable(tool.alt) == 1 and tool.alt or nil)
    local found = bin ~= nil
    local dot, dot_hl, badge, badge_hl
    if found then
      dot, dot_hl = "  ● ", "EditorPackActive"
      badge, badge_hl = "✓ " .. bin .. "  ", "EditorPackActive"
    elseif tool.required then
      dot, dot_hl = "  ✗ ", "EditorPackError"
      badge, badge_hl = "✗ missing (req)  ", "EditorPackError"
    else
      dot, dot_hl = "  ○ ", "EditorPackUnused"
      badge, badge_hl = "○ optional  ", "EditorPackMuted"
    end
    add_line(
      { { dot, dot_hl }, { pad_right(tool.name, 18), found and "EditorPackName" or "EditorPackMuted" }, { tool.role, "EditorPackMuted" } },
      { { badge, badge_hl } }
    )
  end

  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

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

  state.origin_buf = api.nvim_get_current_buf()
  local width = math.min(82, math.max(60, math.floor(vim.o.columns * 0.78)))
  local height = math.min(24, math.max(18, math.floor(vim.o.lines * 0.76)))

  local footer = {
    { " ", "EditorConfirmTitle" },
    { " p ", "EditorPackKey" }, { " Plugins  ", "EditorConfirmTitle" },
    { " m ", "EditorPackKey" }, { " Mason  ", "EditorConfirmTitle" },
    { " R ", "EditorPackKey" }, { " Refresh  ", "EditorConfirmTitle" },
    { " q ", "EditorPackKey" }, { " Close ", "EditorConfirmTitle" },
  }

  state.win = Snacks.win({
    title = " 󰓙 Editor Health ",
    title_pos = "left",
    footer = footer,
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
      filetype = "editor_health",
    },
    wo = {
      cursorline = false,
      number = false,
      relativenumber = false,
      signcolumn = "no",
      foldcolumn = "0",
      wrap = false,
      winblend = 0,
      winhighlight = "NormalFloat:NormalFloat,FloatBorder:EditorConfirmBorder,FloatTitle:FloatTitle,FloatFooter:EditorConfirmTitle",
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

  map("q", close, "Close health card")
  map("<Esc>", close, "Close health card")
  map("R", render, "Refresh health info")
  map("p", function()
    close()
    require("editor.pack").open()
  end, "Open plugin manager")
  map("m", function()
    close()
    vim.cmd("Mason")
  end, "Open Mason")

  render()
end

function M.setup()
  api.nvim_create_user_command("EditorHealth", M.open, { desc = "Show editor health & toolchain summary" })
  vim.keymap.set("n", "<leader>uI", M.open, { desc = "Editor health & info" })
end

return M
