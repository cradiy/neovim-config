local M = {}
local project = require("editor.project")
local theme = require("editor.theme")
local git_status = require("editor.git_status")

local modes = {
  n = { "NORMAL", "Normal" },
  i = { "INSERT", "Insert" },
  v = { "VISUAL", "Visual" },
  V = { "V-LINE", "Visual" },
  ["\22"] = { "V-BLOCK", "Visual" },
  s = { "SELECT", "Visual" },
  S = { "SELECT", "Visual" },
  ["\19"] = { "SELECT", "Visual" },
  R = { "REPLACE", "Replace" },
  c = { "COMMAND", "Command" },
  t = { "TERMINAL", "Terminal" },
}

local function current_mode()
  return modes[vim.fn.mode()] or modes.n
end

local function status_text(text)
  return (vim.fn.strtrans(text):gsub("%%", "%%%%"))
end

local function status_file(buf)
  if vim.bo[buf].buftype == "terminal" then
    return "%#EditorStatusFile#  %<%t"
  end

  local path = vim.api.nvim_buf_get_name(buf)
  if path == "" then
    return "%#EditorStatusFile#  [No Name]"
  end

  local name = vim.fs.basename(path)
  local icon = MiniIcons.get("file", name)
  local directory = vim.fn.fnamemodify(path, ":~:.:h")
  local prefix = ""
  if directory ~= "." and vim.o.columns >= 56 then
    local width = math.min(30, math.floor(vim.o.columns / 4))
    prefix = ("%%.%d(%s%%)"):format(width, status_text(directory:gsub("/$", "") .. "/"))
  end
  return "%#EditorStatusPath# " .. icon .. " %<" .. prefix .. "%#EditorStatusFile#" .. status_text(name)
end

local git_counts = {
  { "staged", "Staged", "+" },
  { "worktree", "Worktree", "~" },
  { "untracked", "Untracked", "?" },
  { "conflicts", "Conflict", "!" },
}

local function pill(content, edge_hl)
  edge_hl = edge_hl or "EditorPillEdge"
  return ("%%#%s#%s%%#%s#%%#StatusLine#"):format(edge_hl, content, edge_hl)
end

local function status_git_pill(buf)
  if vim.o.columns < 56 then
    return ""
  end
  local repo = git_status.for_buffer(buf)
  local branch = repo and repo.branch or vim.b[buf].gitsigns_head
  if not branch or branch == "" then
    local root = vim.fs.basename(project.buffer_root(buf))
    if root == "" then
      return ""
    end
    return pill("%#EditorStatusMeta# 󱉭 " .. status_text(root) .. " ")
  end

  local width = math.min(24, math.floor(vim.o.columns / 4))
  local parts = { ("%%#EditorBranch#  %%.%d(%s%%)"):format(width, status_text(branch)) }
  if repo and vim.o.columns >= 76 then
    for _, count in ipairs(git_counts) do
      local value = repo.counts[count[1]]
      if value > 0 then
        parts[#parts + 1] = ("%%#EditorGitStatus%s# %s%d"):format(count[2], count[3], value)
      end
    end
  end
  parts[#parts + 1] = " "
  return pill(table.concat(parts))
end

local function status_meta_pill(buf)
  if vim.o.columns < 72 or vim.bo[buf].buftype ~= "" then
    return ""
  end
  local parts = {}
  local ft = vim.bo[buf].filetype
  if ft ~= "" then
    local name = vim.fs.basename(vim.api.nvim_buf_get_name(buf))
    local icon = name ~= "" and MiniIcons.get("file", name) or MiniIcons.get("filetype", ft)
    parts[#parts + 1] = "%#EditorStatusFile#" .. icon .. " " .. status_text(ft)
  end
  local sw = vim.bo[buf].shiftwidth > 0 and vim.bo[buf].shiftwidth or vim.bo[buf].tabstop
  local indent = vim.bo[buf].expandtab and (sw .. "sp") or (vim.bo[buf].tabstop .. "tab")
  parts[#parts + 1] = "%#EditorStatusMeta#" .. indent
  if vim.o.columns >= 96 then
    local clients = vim.lsp.get_clients({ bufnr = buf })
    if #clients > 0 then
      local names = {}
      for _, client in ipairs(clients) do
        if client.name and not vim.tbl_contains(names, client.name) then
          names[#names + 1] = client.name
          if #names == 2 then
            break
          end
        end
      end
      if #names > 0 then
        parts[#parts + 1] = "%#EditorStatusLsp#󰒋 " .. status_text(table.concat(names, ","))
      end
    end
  end
  if vim.o.columns >= 108 then
    local enc = vim.bo[buf].fileencoding
    if enc == "" then
      enc = vim.o.encoding
    end
    local ff = vim.bo[buf].fileformat
    local meta = enc .. (ff ~= "unix" and (" · " .. ff) or "")
    parts[#parts + 1] = "%#EditorStatusMeta#" .. status_text(meta)
  end
  if #parts == 0 then
    return ""
  end
  return pill("%#EditorStatusMeta# " .. table.concat(parts, " %#EditorStatusSep#· ") .. " ")
end

local function keycap(key, desc, active, key_group)
  local kgroup = key_group or (active and "EditorTreeHintKeyActive" or "EditorTreeHintKey")
  local dgroup = active and "EditorTreeHintDescActive" or "EditorTreeHintDesc"
  local chip = ("%%#%s# %s %%#StatusLine#"):format(kgroup, key)
  if desc and desc ~= "" then
    return chip .. ("%%#%s# %s"):format(dgroup, desc)
  end
  return chip
end

local function filter_keycap(show_hidden, show_ignored, with_desc)
  local chip
  if show_hidden and show_ignored then
    chip = "%#EditorTreeHintKeyActive# H/I %#StatusLine#"
  elseif not show_hidden and not show_ignored then
    chip = "%#EditorTreeHintKey# H/I %#StatusLine#"
  else
    local h_hl = show_hidden and "EditorTreeHintKeyPartial" or "EditorTreeHintKey"
    local i_hl = show_ignored and "EditorTreeHintKeyPartial" or "EditorTreeHintKey"
    chip = ("%%#%s# H%%#EditorTreeHintKeySep#/%%#%s#I %%#StatusLine#"):format(h_hl, i_hl)
  end
  if not with_desc then
    return chip
  end
  local h_desc = show_hidden and "EditorTreeHintDescActive" or "EditorTreeHintDesc"
  local i_desc = show_ignored and "EditorTreeHintDescActive" or "EditorTreeHintDesc"
  return chip .. (" %%#%s#Hidden%%#EditorTreeHintDesc#/%%#%s#Ignored"):format(h_desc, i_desc)
end

local function tree_selected_segment(info)
  if not info or vim.o.columns < 64 then
    return ""
  end
  local icon
  if info.is_root then
    icon = info.expanded and "󱉭" or "󰉋"
  elseif info.directory then
    local default_dir_icon = MiniIcons.get("directory", "__default__")
    local dir_icon = MiniIcons.get("directory", info.name)
    icon = dir_icon == default_dir_icon and (info.expanded and "" or "") or dir_icon
  else
    icon = MiniIcons.get("file", info.name)
  end
  local dir_prefix = ""
  if info.dir ~= "" and vim.o.columns >= 96 then
    local max_dir = math.min(26, math.floor(vim.o.columns / 5))
    dir_prefix = ("%%.%d(%s%%)"):format(max_dir, status_text(info.dir))
  end
  local name = status_text(info.name) .. (info.directory and "/" or "")
  local suffix = info.is_link and "%#EditorStatusPath# ↗" or ""
  local git_badge = ""
  local repo = git_status.for_path(info.path)
  if repo then
    local mark = repo.files[info.path] or (not info.is_root and info.directory and repo.directories[info.path])
    if mark then
      local state_name = mark.group:gsub("^EditorGit", "")
      local symbol = repo.files[info.path] and mark.symbol or "•"
      git_badge = (" %%#EditorGitStatus%s#%s"):format(state_name, symbol)
    end
  end
  return " " .. pill("%#EditorStatusPath# " .. icon .. " %<" .. dir_prefix .. "%#EditorStatusFile#" .. name
    .. suffix .. git_badge .. " ")
end

local function tree_statusline()
  local tree = require("editor.tree")
  local info = tree.selected_info()
  local counter = info and pill("%#EditorRulerNormal# " .. info.row .. "/" .. info.total .. " ") or ""
  local action, name, running = tree.pending_transfer()
  if action then
    local right_hint = running and "%#EditorTreeHintDesc#Working…"
      or (keycap("v", "Apply", false, "EditorTreeHintKeyAccent") .. "  " .. keycap("Esc", "Cancel"))
    local counter_visual = info and pill("%#EditorRulerVisual# " .. info.row .. "/" .. info.total .. " ") or ""
    return " " .. pill("%#EditorModeVisual# 󰆐 " .. action:upper() .. " ", "EditorModePillEdgeVisual")
      .. " " .. pill("%#EditorStatusFile# " .. status_text(name) .. " ")
      .. "%=%#StatusLine#" .. right_hint .. "  " .. counter_visual .. " "
  end

  local left = " " .. pill("%#EditorModeNormal# 󰙅 FILES ", "EditorModePillEdgeNormal") .. tree_selected_segment(info)
  local show_hidden = info and info.show_hidden or false
  local show_ignored = info and info.show_ignored or false
  local hints
  if vim.o.columns >= 152 then
    hints = {
      keycap("o/R", "Open/Refresh"),
      keycap("a/r/d", "New/Rename/Trash"),
      keycap("m/c", "Move/Copy"),
      filter_keycap(show_hidden, show_ignored, true),
    }
  elseif vim.o.columns >= 136 then
    hints = {
      keycap("o/R", "Open/Refresh"),
      keycap("a/r/d", "New/Ren/Del"),
      keycap("m/c", "Move/Copy"),
      filter_keycap(show_hidden, show_ignored, true),
    }
  elseif vim.o.columns >= 94 then
    hints = {
      keycap("o", "Open"),
      keycap("a/r/d", "New/Ren/Del"),
      keycap("m/c"),
      filter_keycap(show_hidden, show_ignored, false),
      keycap("R"),
    }
  else
    hints = {
      keycap("o", "Open"),
      keycap("a/r/d/m/c"),
      filter_keycap(show_hidden, show_ignored, false),
    }
  end
  return left .. "%#StatusLine#%= " .. table.concat(hints, "  ") .. "  " .. counter .. " "
end

local diag_items = {
  { vim.diagnostic.severity.ERROR, "Error", "" },
  { vim.diagnostic.severity.WARN, "Warn", "" },
  { vim.diagnostic.severity.INFO, "Info", "" },
  { vim.diagnostic.severity.HINT, "Hint", "" },
}

local function status_recording()
  local reg = vim.fn.reg_recording()
  if reg == "" then
    return ""
  end
  return pill("%#EditorStatusRecording# 󰑋 @" .. status_text(reg) .. " ", "EditorRecordingPillEdge")
end

local function status_search()
  if vim.v.hlsearch == 0 then
    return ""
  end
  local ok, result = pcall(vim.fn.searchcount, { recompute = 1, maxcount = 999, timeout = 40 })
  if not ok or not result or (result.total or 0) == 0 then
    return ""
  end
  local total = result.incomplete == 1 and "?"
    or (result.total > result.maxcount and (result.maxcount .. "+") or tostring(result.total))
  return pill(("%%#EditorStatusSearch# 󰍉 %d/%s "):format(result.current, total))
end

local function status_diagnostics(buf)
  if vim.o.columns < 64 then
    return ""
  end
  local counts = vim.diagnostic.count(buf)
  local parts = {}
  for _, item in ipairs(diag_items) do
    local n = counts[item[1]] or 0
    if n > 0 then
      parts[#parts + 1] = ("%%#EditorStatusDiag%s#%s %d"):format(item[2], item[3], n)
    end
  end
  if #parts == 0 then
    return ""
  end
  return pill("%#EditorStatusMeta# " .. table.concat(parts, " ") .. " ")
end

function M.statusline()
  local win = tonumber(vim.g.statusline_winid) or vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local filetype = vim.bo[buf].filetype
  if filetype == "snacks_dashboard" or filetype:match("^snacks_picker_") then
    return ""
  end
  if filetype == "editor_tree" then
    return tree_statusline()
  end

  local mode = current_mode()
  local style = mode[2]
  local left_parts = {
    pill(("%%#EditorMode%s#  %s "):format(style, mode[1]), "EditorModePillEdge" .. style),
  }
  if vim.bo[buf].buftype == "terminal" then
    left_parts[#left_parts + 1] = pill(status_file(buf) .. " ")
  else
    local git_pill = status_git_pill(buf)
    if git_pill ~= "" then
      left_parts[#left_parts + 1] = git_pill
    end
    if vim.bo[buf].readonly then
      left_parts[#left_parts + 1] = pill("%#EditorStatusModified#  RO ")
    end
  end

  local right_parts = {}
  for _, part in ipairs({
    status_recording(),
    status_search(),
    status_diagnostics(buf),
    status_meta_pill(buf),
  }) do
    if part ~= "" then
      right_parts[#right_parts + 1] = part
    end
  end
  local ruler = vim.o.columns >= 78 and " %l:%c · %p%% " or " %l:%c "
  right_parts[#right_parts + 1] = pill("%#EditorRuler" .. style .. "#" .. ruler)

  return " " .. table.concat(left_parts, " ") .. "%#StatusLine#%=" .. table.concat(right_parts, " ") .. " "
end

local function is_normal_editor_win(win)
  if not vim.api.nvim_win_is_valid(win) then
    return false
  end
  if vim.api.nvim_win_get_config(win).relative ~= "" then
    return false
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].buftype ~= "" then
    return false
  end
  if vim.wo[win].diff then
    local ok, lib = pcall(require, "diffview.lib")
    if ok and lib.get_current_view() then
      return false
    end
  end
  local ft = vim.bo[buf].filetype
  return ft ~= "editor_tree"
    and ft ~= "snacks_dashboard"
    and ft ~= "DiffviewFiles"
    and ft ~= "DiffviewFileHistory"
    and not ft:match("^snacks_picker_")
end

local function normal_editor_windows()
  local list = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if is_normal_editor_win(win) then
      list[#list + 1] = win
    end
  end
  return list
end

local symbol_kinds = {
  function_declaration = "󰊕",
  function_definition = "󰊕",
  function_item = "󰊕",
  local_function = "󰊕",
  method_declaration = "󰊕",
  method_definition = "󰊕",
  class_declaration = "",
  class_definition = "",
  struct_item = "󰆼",
  struct_specifier = "󰆼",
  impl_item = "",
  trait_item = "",
  interface_declaration = "",
  enum_item = "",
  enum_declaration = "",
  mod_item = "",
  module = "",
  atx_heading = "󰉫",
}

local function extract_symbol_name(buf, node, kind)
  if kind == "atx_heading" then
    local row = node:start()
    local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
    return vim.trim(line:gsub("^#+%s*", ""))
  end
  local target = node:field("name")[1] or (kind == "impl_item" and node:field("type")[1])
  if not target then
    return nil
  end
  local ok, text = pcall(vim.treesitter.get_node_text, target, buf)
  if not ok or not text then
    return nil
  end
  text = vim.trim(text:gsub("%s+", " "))
  return text ~= "" and text or nil
end

local function winbar_symbols(buf, win)
  if not vim.treesitter.highlighter.active[buf] or vim.api.nvim_win_get_width(win) < 56 then
    return ""
  end
  local cursor = vim.api.nvim_win_get_cursor(win)
  local ok, node = pcall(vim.treesitter.get_node, { bufnr = buf, pos = { cursor[1] - 1, cursor[2] } })
  if not ok or not node then
    return ""
  end
  local found = {}
  while node do
    local kind = node:type()
    local icon = symbol_kinds[kind]
    if icon then
      local name = extract_symbol_name(buf, node, kind)
      if name then
        if vim.fn.strdisplaywidth(name) > 26 then
          name = vim.fn.strcharpart(name, 0, 25, true) .. "…"
        end
        table.insert(found, 1, { icon = icon, name = name })
        if #found == 2 then
          break
        end
      end
    end
    node = node:parent()
  end
  if #found == 0 then
    return ""
  end
  local segs = {}
  for _, item in ipairs(found) do
    segs[#segs + 1] = "%#EditorWinbarSep#  %#EditorWinbarSymbolIcon#" .. item.icon
      .. " %#EditorWinbarSymbol#" .. status_text(item.name)
  end
  return table.concat(segs)
end

function M.winbar()
  local win = tonumber(vim.g.statusline_winid) or vim.api.nvim_get_current_win()
  if not is_normal_editor_win(win) then
    return ""
  end
  local buf = vim.api.nvim_win_get_buf(win)
  local active = win == vim.api.nvim_get_current_win()
  local base_hl = active and "EditorWinbar" or "EditorWinbarNC"
  local file_hl = active and "EditorWinbarFile" or "EditorWinbarFileNC"
  local sep_hl = active and "EditorWinbarSep" or "EditorWinbarSepNC"
  local mod_hl = active and "EditorWinbarModified" or "EditorWinbarModifiedNC"
  local mark = active and "%#EditorWinbarMark#▎ " or ("%#" .. base_hl .. "#  ")

  local path = vim.api.nvim_buf_get_name(buf)
  if path == "" then
    local mod = vim.bo[buf].modified and ("%#" .. mod_hl .. "# ●") or ""
    return mark .. "%#" .. file_hl .. "#[No Name]" .. mod .. "%#" .. base_hl .. "#"
  end

  local name = vim.fs.basename(path)
  local icon = MiniIcons.get("file", name)
  local rel = vim.fn.fnamemodify(path, ":~:.")
  local dir = vim.fn.fnamemodify(rel, ":h")
  local crumbs = {}
  if dir ~= "." and dir ~= "" then
    local parts = vim.split(dir:gsub("/$", ""), "/", { plain = true, trimempty = true })
    if #parts > 3 then
      parts = { "…", parts[#parts - 1], parts[#parts] }
    end
    for _, part in ipairs(parts) do
      crumbs[#crumbs + 1] = "%#" .. base_hl .. "#" .. status_text(part)
    end
  end
  local prefix = #crumbs > 0
    and (table.concat(crumbs, "%#" .. sep_hl .. "#  ") .. "%#" .. sep_hl .. "#  ")
    or ""
  local mod = vim.bo[buf].modified and ("%#" .. mod_hl .. "# ●") or ""
  local pin_badge = ""
  if active then
    local ok_pins, pins = pcall(require, "editor.pins")
    local idx = ok_pins and pins.index_of(path, project.buffer_root(buf)) or nil
    if idx then
      pin_badge = (" %%#EditorWinbarPin#󰐃%d"):format(idx)
    end
  end
  local git_mark = ""
  local repo = git_status.for_path(path)
  local file_state = repo and repo.files[path]
  if file_state and active then
    local state_name = file_state.group:gsub("^EditorGit", "")
    git_mark = (" %%#EditorGitWinbar%s#%s"):format(state_name, file_state.symbol)
  end

  local diag = ""
  if active then
    local counts = vim.diagnostic.count(buf)
    local dparts = {}
    if (counts[vim.diagnostic.severity.ERROR] or 0) > 0 then
      dparts[#dparts + 1] = "%#DiagnosticError# " .. counts[vim.diagnostic.severity.ERROR]
    end
    if (counts[vim.diagnostic.severity.WARN] or 0) > 0 then
      dparts[#dparts + 1] = "%#DiagnosticWarn# " .. counts[vim.diagnostic.severity.WARN]
    end
    if #dparts > 0 then
      diag = "%=" .. table.concat(dparts, " ") .. " "
    end
  end

  local symbol = active and winbar_symbols(buf, win) or ""

  return mark .. "%#" .. base_hl .. "#" .. icon .. " %<" .. prefix
    .. "%#" .. file_hl .. "#" .. status_text(name) .. mod .. pin_badge .. git_mark .. symbol .. "%#" .. base_hl .. "#" .. diag
end

local function update_winbars()
  local expr = "%!v:lua.require'editor.ui'.winbar()"
  for _, win in ipairs(normal_editor_windows()) do
    if vim.wo[win].winbar ~= expr then
      vim.wo[win].winbar = expr
    end
  end
end

function M.setup()
  vim.o.laststatus = 3
  vim.o.cmdheight = 0
  vim.o.showcmd = false
  vim.o.statusline = "%!v:lua.require'editor.ui'.statusline()"
  vim.opt.fillchars:append({
    eob = " ",
    vert = "│",
    horiz = "─",
    fold = " ",
    foldopen = "",
    foldclose = "",
    foldsep = " ",
    diff = "╱",
  })

  local style = current_mode()[2]
  theme.set_mode(style)
  local chrome = vim.api.nvim_create_augroup("EditorDecorations", { clear = true })
  vim.api.nvim_create_autocmd({ "ModeChanged", "ColorScheme" }, {
    group = chrome,
    callback = function(event)
      local next_style = current_mode()[2]
      if next_style ~= style or event.event == "ColorScheme" then
        style = next_style
        theme.set_mode(style)
      end
    end,
  })
  vim.api.nvim_create_autocmd("TextYankPost", {
    group = chrome,
    callback = function()
      vim.hl.on_yank({ higroup = "EditorYank", timeout = 160 })
    end,
  })
  vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave", "LspAttach", "LspDetach" }, {
    group = chrome,
    callback = function()
      vim.schedule(function()
        vim.cmd.redrawstatus()
      end)
    end,
  })
  vim.api.nvim_create_autocmd({
    "WinEnter", "WinLeave", "WinNew", "WinClosed", "BufWinEnter", "BufEnter", "BufReadPost", "TabEnter",
  }, {
    group = chrome,
    callback = function()
      vim.schedule(update_winbars)
    end,
  })
  vim.api.nvim_create_autocmd("User", {
    group = chrome,
    pattern = "SnacksDashboardClosed",
    callback = function()
      vim.schedule(update_winbars)
    end,
  })
  vim.schedule(update_winbars)
  local snacks = require("snacks")
  local images = require("editor.image")
  local function search(source)
    return function() snacks.picker[source]({ cwd = project.root() }) end
  end
  local find_files, grep = search("files"), search("grep")
  snacks.setup({
    bigfile = { enabled = true },
    quickfile = { enabled = true },
    scratch = { enabled = true },
    image = images.config,
    input = {
      enabled = true,
      icon = " ",
      icon_hl = "SnacksInputIcon",
    },
    notifier = {
      enabled = true,
      timeout = 3000,
      style = "compact",
      top_down = true,
      margin = { top = 1, right = 1, bottom = 0 },
      padding = true,
      icons = {
        error = " ",
        warn = " ",
        info = " ",
        debug = " ",
        trace = " ",
      },
    },
    indent = {
      enabled = true,
      indent = { char = "│" },
      scope = { enabled = true, char = "│", underline = false },
      animate = { duration = { step = 12, total = 120 }, easing = "outQuad" },
      filter = function(buf)
        return vim.g.snacks_indent ~= false
          and vim.b[buf].snacks_indent ~= false
          and vim.bo[buf].buftype == ""
          and vim.bo[buf].filetype ~= "editor_tree"
      end,
    },
    scope = { enabled = true },
    statuscolumn = {
      enabled = true,
      left = { "mark", "sign" },
      right = { "fold", "git" },
      folds = { open = true, git_hl = true },
      git = { patterns = { "GitSign", "MiniDiffSign" } },
      refresh = 50,
    },
    scroll = {
      enabled = true,
      animate = { duration = { step = 12, total = 160 }, easing = "linear" },
    },
    words = { enabled = true, debounce = 150 },
    dim = {
      enabled = true,
      animate = { duration = { step = 15, total = 180 } },
    },
    zen = {
      enabled = true,
      toggles = { dim = true, git_signs = false, diagnostics = false },
      show = { statusline = false, tabline = false },
      win = {
        width = 110,
        backdrop = { transparent = false, blend = 40 },
        wo = { number = true, relativenumber = false },
      },
      zoom = {
        toggles = {},
        show = { statusline = true, tabline = true },
        win = { backdrop = false, width = 0 },
      },
    },
    styles = {
      snacks_image = { relative = "editor" },
      notification = { wo = { wrap = true, winblend = 0 } },
      notification_history = { border = "rounded", wo = { winblend = 0 } },
      input = {
        relative = "editor",
        row = 0.22,
        width = 46,
        min_width = 32,
        border = "rounded",
        title_pos = "left",
        wo = {
          winblend = 0,
          winhighlight = "NormalFloat:NormalFloat,FloatBorder:SnacksInputBorder,FloatTitle:SnacksInputTitle",
        },
        keys = {
          i_esc = { "<Esc>", "cancel", mode = "i" },
        },
      },
    },
    dashboard = {
      width = 54,
      preset = {
        header = table.concat({
          [[   _   __                 _         ]],
          [[  / | / /__  ____  _   __(_)___ ___ ]],
          [[ /  |/ / _ \/ __ \| | / / / __ `__ \]],
          [[/ /|  /  __/ /_/ /| |/ / / / / / / /]],
          [[/_/ |_/\___/\____/ |___/_/_/ /_/ /_/]],
        }, "\n"),
        keys = {
          { icon = " ", key = "f", desc = "Find Files", action = find_files },
          { icon = " ", key = "g", desc = "Search Text", action = grep },
          { icon = "󰙅 ", key = "e", desc = "File Tree", action = function() require("editor.tree").toggle() end },
          { icon = " ", key = "l", desc = "Restore Session", action = function() require("editor.session").restore() end },
          { icon = " ", key = "r", desc = "Recent Files", action = function() snacks.picker.recent() end },
          { icon = " ", key = "s", desc = "Git Changes", action = function() require("editor.git").open_changes() end },
          { icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
          { icon = " ", key = "q", desc = "Quit", action = ":qa" },
        },
      },
      sections = {
        { section = "header", padding = 1 },
        function()
          local v = vim.version()
          local root = vim.fs.basename(project.root())
          return {
            align = "center",
            padding = 1,
            text = {
              { "󱉭 " .. root, hl = "SnacksDashboardTitle" },
              { ("   ·   Neovim v%d.%d.%d"):format(v.major, v.minor, v.patch), hl = "SnacksDashboardFooter" },
            },
          }
        end,
        { icon = " ", title = "Actions", section = "keys", indent = 2, padding = 1 },
        { icon = " ", title = "Recent Files", section = "recent_files", limit = 4, indent = 2, padding = 0 },
      },
    },
    picker = {
      enabled = true,
      layout = {
        preset = function()
          return vim.o.columns >= 115 and "editor_wide" or "editor_narrow"
        end,
      },
      layouts = {
        editor_wide = {
          preset = "default",
          layout = { width = 0.85, min_width = 0, max_width = 168, height = 0.73, backdrop = 62 },
        },
        editor_narrow = {
          preset = "vertical",
          layout = { width = 0.88, min_width = 0, max_width = 80, min_height = 0, height = 0.82, backdrop = 62 },
        },
      },
      sources = {
        files = { hidden = true, exclude = project.excluded },
        grep = { hidden = true, exclude = project.excluded },
      },
      win = { input = { keys = { ["<Esc>"] = { "close", mode = { "n", "i" } } } } },
    },
  })
  images.setup()

  local map = vim.keymap.set
  map("n", "<leader>ff", find_files, { desc = "Find files" })
  map("n", "<leader>fr", function() snacks.picker.recent() end, { desc = "Recent files" })
  map("n", "<leader>fp", function() snacks.picker.projects() end, { desc = "Switch project" })
  map("n", "<leader>/", grep, { desc = "Search project text" })
  map("n", "<leader>,", function() snacks.picker.buffers() end, { desc = "Switch buffer" })
  map("n", "<leader>.", function() snacks.scratch() end, { desc = "Toggle scratch buffer" })
  map("n", "<leader>S", function() snacks.scratch.select() end, { desc = "Select scratch buffer" })
  map({ "n", "x" }, "<leader>sw", function() snacks.picker.grep_word({ cwd = project.root() }) end, { desc = "Search word or selection" })
  map("n", "<leader>sR", function() snacks.picker.resume() end, { desc = "Resume last search" })
  map("n", "<leader>su", function() snacks.picker.undo() end, { desc = "Undo history" })
  map("n", "<leader>sk", function() snacks.picker.keymaps() end, { desc = "Keymaps" })
  map("n", "<leader>sh", function() snacks.picker.help() end, { desc = "Help pages" })
  for _, direction in ipairs({ "h", "j", "k", "l" }) do
    map("n", "<C-" .. direction .. ">", "<C-w>" .. direction, { desc = "Move to adjacent window" })
  end
  require("editor.tree").setup()
  map("n", "<leader>ut", theme.toggle_transparency, { desc = "Toggle editor transparency" })
  map("n", "<leader>un", function() snacks.notifier.hide() end, { desc = "Dismiss notifications" })
  map("n", "<leader>n", function() snacks.notifier.show_history() end, { desc = "Notification history" })
  map("n", "<leader>z", function() snacks.zen() end, { desc = "Toggle Zen mode" })
  map("n", "<leader>Z", function() snacks.zen.zoom() end, { desc = "Toggle window zoom" })
  snacks.toggle.indent():map("<leader>ug")
  snacks.toggle.dim():map("<leader>uD")
  snacks.toggle.option("relativenumber", { name = "Relative Number" }):map("<leader>ul")
  snacks.toggle.option("wrap", { name = "Wrap" }):map("<leader>uw")
  map({ "n", "t" }, "]]", function() snacks.words.jump(vim.v.count1) end, { desc = "Next reference" })
  map({ "n", "t" }, "[[", function() snacks.words.jump(-vim.v.count1) end, { desc = "Previous reference" })

  -- Consume Space when the menu is open so which-key does not replay it as a motion.
  local key_specs = {
    { "<leader><Space>", "<Nop>", hidden = true },
    { "gs", group = "Surround", icon = { icon = "󰅪 ", color = "cyan" } },
  }
  for _, group in ipairs({
    { "b", "Buffers", "󰓩 ", "blue" },
    { "c", "Code", " ", "orange" },
    { "f", "Files", "󰈞 ", "blue" },
    { "g", "Git", " ", "green" },
    { "gc", "Conflicts", " ", "red" },
    { "gh", "Hunks", " ", "yellow" },
    { "h", "Pins", "󰐃 ", "orange" },
    { "m", "Markdown", " ", "purple" },
    { "q", "Session", " ", "cyan" },
    { "r", "Rust", " ", "orange" },
    { "s", "Search", " ", "blue" },
    { "u", "UI", "󰙵 ", "orange" },
    { "x", "Diagnostics", " ", "red" },
  }) do
    local prefix = "<leader>" .. group[1]
    key_specs[#key_specs + 1] = {
      prefix,
      group = group[2],
      icon = { icon = group[3], color = group[4] },
    }
    key_specs[#key_specs + 1] = { prefix .. "<Space>", "<Nop>", hidden = true }
  end
  require("which-key").setup({
    preset = "helix",
    icons = {
      separator = "➜",
      group = "+",
      rules = {
        { pattern = "file tree", icon = "󰙅 ", color = "blue" },
        { pattern = "yazi", icon = "󰇥 ", color = "yellow" },
        { pattern = "terminal", icon = " ", color = "cyan" },
        { pattern = "zen", icon = "󰚀 ", color = "purple" },
        { pattern = "zoom", icon = "󰊓 ", color = "blue" },
        { pattern = "scratch", icon = "󱓧 ", color = "orange" },
        { pattern = "notification", icon = "󰂚 ", color = "yellow" },
        { pattern = "buffer", icon = "󰓩 ", color = "blue" },
        { pattern = "search", icon = " ", color = "blue" },
        { pattern = "project", icon = "󱉭 ", color = "blue" },
        { pattern = "plugin", icon = "󰏗 ", color = "blue" },
        { pattern = "update", icon = "󰚰 ", color = "cyan" },
        { pattern = "diffview", icon = " ", color = "blue" },
        { pattern = "conflict", icon = " ", color = "red" },
        { pattern = "rust", icon = " ", color = "orange" },
        { pattern = "crate", icon = " ", color = "orange" },
        { pattern = "pin", icon = "󰐃 ", color = "orange" },
        { pattern = "health", icon = "󰓙 ", color = "green" },
        { pattern = "pick", icon = "󰌧 ", color = "orange" },
        { pattern = "run", icon = " ", color = "green" },
        { pattern = "colorscheme", icon = " ", color = "magenta" },
        { pattern = "theme", icon = " ", color = "magenta" },
      },
    },
    delay = function(ctx)
      if ctx.plugin or (ctx.mode == "n" and ctx.keys == "<Space>") then
        return 0
      end
      return 200
    end,
    win = { border = "rounded", padding = { 0, 1 }, wo = { winblend = 0 } },
    spec = key_specs,
  })

  require("satellite").setup({
    current_only = false,
    winblend = 25,
    zindex = 40,
    excluded_filetypes = {
      "editor_tree",
      "editor_tree_help",
      "editor_pack",
      "editor_pack_detail",
      "editor_pins",
      "editor_health",
      "editor_theme",
      "nvim-pack",
      "DiffviewFiles",
      "DiffviewFileHistory",
      "snacks_dashboard",
      "snacks_notif",
      "snacks_notif_history",
      "snacks_input",
      "snacks_win",
      "snacks_terminal",
      "snacks_picker_list",
      "snacks_picker_input",
      "snacks_picker_preview",
      "Trouble",
      "trouble",
      "noice",
      "which_key",
      "yazi",
      "grug-far",
      "mason",
      "image",
    },
    handlers = {
      cursor = { enable = true },
      search = { enable = true },
      diagnostic = { enable = true, signs = { "-", "=", "≡" } },
      gitsigns = { enable = true, signs = { add = "│", change = "│", delete = "-" } },
      marks = { enable = false },
      quickfix = { enable = true },
    },
  })
end

return M
