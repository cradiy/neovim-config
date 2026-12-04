local M = {}
local project = require("editor.project")

local modes = {
  n = { "NORMAL", "EditorMode" },
  i = { "INSERT", "EditorModeInsert" },
  v = { "VISUAL", "EditorModeVisual" },
  V = { "V-LINE", "EditorModeVisual" },
  ["\22"] = { "V-BLOCK", "EditorModeVisual" },
  s = { "SELECT", "EditorModeVisual" },
  S = { "SELECT", "EditorModeVisual" },
  ["\19"] = { "SELECT", "EditorModeVisual" },
  R = { "REPLACE", "EditorModeInsert" },
  c = { "COMMAND", "EditorMode" },
  t = { "TERMINAL", "EditorMode" },
}

function M.statusline()
  local win = tonumber(vim.g.statusline_winid) or 0
  local buf = vim.api.nvim_win_get_buf(win)
  local filetype = vim.bo[buf].filetype
  if filetype == "snacks_dashboard" or filetype:match("^snacks_picker_") then
    return ""
  end
  if filetype == "editor_tree" then
    return "%#StatusLine#  Files%=%#EditorPosition# Enter Open   R Refresh "
  end

  local mode = modes[vim.fn.mode()] or modes.n
  local file = vim.bo[buf].buftype == "terminal" and "%t" or "%f"
  local branch = vim.b[buf].gitsigns_head
  local git = ""
  if branch and branch ~= "" then
    local width = math.min(24, math.floor(vim.o.columns / 3))
    git = ("%%#EditorBranch#  %%.%d(%s%%)  "):format(width, branch:gsub("%%", "%%%%"))
  end
  return ("%%#%s# %s %%#StatusLine#  %%<%s %%m%%r%%=%s%%#EditorPosition# %%l:%%c ")
    :format(mode[2], mode[1], file, git)
end

function M.setup()
  vim.o.laststatus = 3
  vim.o.cmdheight = 0
  vim.o.showcmd = false
  vim.o.statusline = "%!v:lua.require'editor.ui'.statusline()"
  vim.opt.fillchars:append({ eob = " " })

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
  map("n", "<leader>ut", require("editor.theme").toggle_transparency, { desc = "Toggle editor transparency" })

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
