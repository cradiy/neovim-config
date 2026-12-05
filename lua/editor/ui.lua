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

local function status_git(buf)
  if vim.o.columns < 56 then
    return ""
  end
  local repo = git_status.for_buffer(buf)
  local branch = repo and repo.branch or vim.b[buf].gitsigns_head
  if not branch or branch == "" then
    return ""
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
  parts[#parts + 1] = "%#EditorStatusPath# │"
  return table.concat(parts)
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
    return "%#EditorStatusPath# %#EditorStatusEdge#"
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
  if info.dir ~= "" and vim.o.columns >= 80 then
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
  return "%#EditorStatusPath# " .. icon .. " %<" .. dir_prefix .. "%#EditorStatusFile#" .. name
    .. suffix .. git_badge .. " %#EditorStatusEdge#"
end

local function tree_statusline()
  local tree = require("editor.tree")
  local info = tree.selected_info()
  local counter = info and ("%#EditorStatusEdge#%#EditorRulerNormal# " .. info.row .. "/" .. info.total .. " ") or ""
  local action, name, running = tree.pending_transfer()
  if action then
    local right_hint = running and "%#EditorTreeHintDesc#Working…"
      or (keycap("v", "Apply", false, "EditorTreeHintKeyAccent") .. "  " .. keycap("Esc", "Cancel"))
    local counter_visual = info and ("%#EditorStatusEdge#%#EditorRulerVisual# " .. info.row .. "/" .. info.total .. " ") or ""
    return "%#EditorModeVisual# 󰆐 " .. action:upper() .. " %#EditorModeEdgeVisual#%#EditorStatusFile# "
      .. status_text(name) .. " %#EditorStatusEdge#%#StatusLine#%= " .. right_hint .. "  " .. counter_visual
  end

  local left = "%#EditorModeNormal# 󰙅 FILES %#EditorModeEdgeNormal#" .. tree_selected_segment(info)
  local show_hidden = info and info.show_hidden or false
  local show_ignored = info and info.show_ignored or false
  local hints
  if vim.o.columns >= 132 then
    hints = {
      keycap("o", "Open"),
      keycap("a", "New"),
      keycap("r", "Rename"),
      keycap("d", "Trash"),
      keycap("m/c", "Move/Copy"),
      filter_keycap(show_hidden, show_ignored, true),
      keycap("R", "Refresh"),
    }
  elseif vim.o.columns >= 106 then
    hints = {
      keycap("o", "Open"),
      keycap("a", "New"),
      keycap("r", "Rename"),
      keycap("d", "Trash"),
      keycap("m/c", "Ops"),
      filter_keycap(show_hidden, show_ignored, true),
      keycap("R", "Refresh"),
    }
  elseif vim.o.columns >= 84 then
    hints = {
      keycap("o", "Open"),
      keycap("a", "New"),
      keycap("r", "Rename"),
      keycap("d", "Trash"),
      filter_keycap(show_hidden, show_ignored, false),
      keycap("R"),
    }
  else
    hints = {
      keycap("o", "Open"),
      keycap("a/r/d"),
      keycap("q", "Close"),
    }
  end
  return left .. "%#StatusLine#%= " .. table.concat(hints, "  ") .. "  " .. counter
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
  return "%#EditorStatusRecording# 󰑋 @" .. status_text(reg) .. " %#StatusLine# "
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
  return ("%%#EditorStatusSearch# 󰍉 %d/%s%%#EditorStatusPath# │"):format(result.current, total)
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
      parts[#parts + 1] = ("%%#EditorStatusDiag%s# %s %d"):format(item[2], item[3], n)
    end
  end
  if #parts == 0 then
    return ""
  end
  parts[#parts + 1] = "%#EditorStatusPath# │"
  return table.concat(parts)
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
  local badge = ("%%#EditorMode%s# %s %%#EditorModeEdge%s#"):format(style, mode[1], style)
  local file = status_file(buf)
  local modified = vim.bo[buf].modified and "%#EditorStatusModified# ●" or ""
  local left = badge .. file .. modified .. "%#EditorStatusPath#%( %r%) %#EditorStatusEdge#%#StatusLine#"
  local ruler = vim.o.columns >= 90 and " %l:%c · %p%% " or " %l:%c "
  local right = status_recording()
    .. "%#EditorStatusEdge#"
    .. status_search()
    .. status_diagnostics(buf)
    .. status_git(buf)
    .. "%#EditorRuler" .. style .. "#" .. ruler
  return left .. "%=" .. right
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
  vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
    group = chrome,
    callback = function()
      vim.schedule(function()
        vim.cmd.redrawstatus()
      end)
    end,
  })
  local snacks = require("snacks")
  local images = require("editor.image")
  local function search(source)
    return function() snacks.picker[source]({ cwd = project.root() }) end
  end
  local find_files, grep = search("files"), search("grep")
  snacks.setup({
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
      width = 32,
      preset = {
        header = "Neovim",
        keys = {
          { icon = " ", key = "f", desc = "Find files", action = find_files },
          { icon = " ", key = "g", desc = "Search text", action = grep },
          { icon = " ", key = "r", desc = "Recent files", action = function() snacks.picker.recent() end },
          { icon = " ", key = "n", desc = "New file", action = ":enew | startinsert" },
        },
      },
      sections = { { section = "header", padding = 2 }, { section = "keys", gap = 1 } },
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
  map("n", "<leader>/", grep, { desc = "Search project text" })
  map("n", "<leader>,", function() snacks.picker.buffers() end, { desc = "Switch buffer" })
  for _, direction in ipairs({ "h", "j", "k", "l" }) do
    map("n", "<C-" .. direction .. ">", "<C-w>" .. direction, { desc = "Move to adjacent window" })
  end
  require("editor.tree").setup()
  map("n", "<leader>ut", theme.toggle_transparency, { desc = "Toggle editor transparency" })
  map("n", "<leader>un", function() snacks.notifier.hide() end, { desc = "Dismiss notifications" })
  map("n", "<leader>n", function() snacks.notifier.show_history() end, { desc = "Notification history" })
  snacks.toggle.indent():map("<leader>ug")
  snacks.toggle.option("relativenumber", { name = "Relative Number" }):map("<leader>ul")
  snacks.toggle.option("wrap", { name = "Wrap" }):map("<leader>uw")
  map({ "n", "t" }, "]]", function() snacks.words.jump(vim.v.count1) end, { desc = "Next reference" })
  map({ "n", "t" }, "[[", function() snacks.words.jump(-vim.v.count1) end, { desc = "Previous reference" })

  -- Consume Space when the menu is open so which-key does not replay it as a motion.
  local key_specs = { { "<leader><Space>", "<Nop>", hidden = true } }
  for _, group in ipairs({ { "b", "Buffers" }, { "f", "Files" }, { "g", "Git" }, { "u", "UI" } }) do
    local prefix = "<leader>" .. group[1]
    key_specs[#key_specs + 1] = { prefix, group = group[2] }
    key_specs[#key_specs + 1] = { prefix .. "<Space>", "<Nop>", hidden = true }
  end
  require("which-key").setup({
    preset = "helix",
    delay = function(ctx)
      if ctx.plugin or (ctx.mode == "n" and ctx.keys == "<Space>") then
        return 0
      end
      return 200
    end,
    win = { border = "rounded", padding = { 0, 1 }, wo = { winblend = 0 } },
    spec = key_specs,
  })
end

return M
