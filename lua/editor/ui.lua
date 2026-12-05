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

function M.statusline()
  local win = tonumber(vim.g.statusline_winid) or vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local filetype = vim.bo[buf].filetype
  if filetype == "snacks_dashboard" or filetype:match("^snacks_picker_") then
    return ""
  end
  if filetype == "editor_tree" then
    local action, name, running = require("editor.tree").pending_transfer()
    if action then
      local hint = running and "Working…" or "v Apply   Esc Cancel"
      return "%#EditorModeVisual# " .. action .. " %#StatusLine#  %<" .. status_text(name)
        .. "%=%#EditorPosition# " .. hint .. " "
    end
    local filters = vim.o.columns >= 94 and "   H Hidden   I Ignored   R Refresh" or ""
    return "%#StatusLine#  Files%=%#EditorPosition# a New   r Rename   d Trash   m Move   c Copy   x Cut" .. filters .. " "
  end

  local mode = current_mode()
  local style = mode[2]
  local badge = ("%%#EditorMode%s# %s %%#EditorModeEdge%s#"):format(style, mode[1], style)
  local file = status_file(buf)
  local modified = vim.bo[buf].modified and "%#EditorStatusModified# ●" or ""
  local left = badge .. file .. modified .. "%#EditorStatusPath#%( %r%) %#EditorStatusEdge#%#StatusLine#"
  local right = "%#EditorStatusEdge#" .. status_git(buf) .. "%#EditorRuler" .. style .. "# %l:%c "
  return left .. "%=" .. right
end

function M.setup()
  vim.o.laststatus = 3
  vim.o.cmdheight = 0
  vim.o.showcmd = false
  vim.o.statusline = "%!v:lua.require'editor.ui'.statusline()"
  vim.opt.fillchars:append({ eob = " " })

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
  local snacks = require("snacks")
  local function search(source)
    return function() snacks.picker[source]({ cwd = project.root() }) end
  end
  local find_files, grep = search("files"), search("grep")
  snacks.setup({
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

  local map = vim.keymap.set
  map("n", "<leader>ff", find_files, { desc = "Find files" })
  map("n", "<leader>/", grep, { desc = "Search project text" })
  map("n", "<leader>,", function() snacks.picker.buffers() end, { desc = "Switch buffer" })
  for _, direction in ipairs({ "h", "j", "k", "l" }) do
    map("n", "<C-" .. direction .. ">", "<C-w>" .. direction, { desc = "Move to adjacent window" })
  end
  require("editor.tree").setup()
  map("n", "<leader>ut", theme.toggle_transparency, { desc = "Toggle editor transparency" })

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
