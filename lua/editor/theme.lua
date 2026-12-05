local M = {}

local transparent = false
local background = {}

local accents = {
  Normal = "blue",
  Insert = "green",
  Visual = "mauve",
  Replace = "peach",
  Command = "yellow",
  Terminal = "teal",
}

function M.set_mode(style)
  vim.api.nvim_set_hl(0, "CursorLine", { link = "EditorLine" .. style })
  vim.api.nvim_set_hl(0, "CursorLineNr", { link = "EditorLineNumber" .. style })
end

local function apply_background()
  for name, original in pairs(background) do
    local highlight = vim.deepcopy(original)
    if transparent then
      highlight.bg = nil
      highlight.ctermbg = nil
    end
    vim.api.nvim_set_hl(0, name, highlight)
  end
end

function M.toggle_transparency()
  transparent = not transparent
  apply_background()
end

function M.setup()
  local blend = require("catppuccin.utils.colors").blend
  require("catppuccin").setup({
    flavour = "mocha",
    auto_integrations = false,
    integrations = { snacks = { enabled = true }, mini = { enabled = true }, gitsigns = true },
    color_overrides = {
      mocha = {
        base = "#191c22",
        mantle = "#15181e",
        crust = "#111419",
        surface0 = "#282e38",
        surface1 = "#353e4b",
        surface2 = "#465261",
        overlay0 = "#788491",
        overlay1 = "#8e9aaa",
        text = "#d5dbe5",
        blue = "#a2bcdc",
      },
    },
    custom_highlights = function(c)
      local popup = "#21262f"
      local accent = { fg = c.blue, bold = true }
      local highlights = {
        Normal = { fg = c.text, bg = c.base },
        NormalNC = { link = "Normal" },
        NormalFloat = { fg = c.text, bg = popup },
        FloatBorder = { fg = c.surface2, bg = popup },
        FloatTitle = { fg = c.blue, bg = popup, bold = true },
        WhichKeyNormal = { link = "NormalFloat" },
        WhichKeyBorder = { link = "FloatBorder" },
        WhichKeyTitle = { link = "FloatTitle" },
        WinSeparator = { fg = c.surface1 },
        LineNr = { fg = c.overlay0 },
        SignColumn = { link = "Normal" },
        EndOfBuffer = { fg = c.base },
        Comment = { fg = c.overlay1, italic = true },
        Pmenu = { link = "NormalFloat" },
        PmenuSel = { fg = c.text, bg = c.surface1, bold = true },
        NoiceCmdlinePopup = { link = "NormalFloat" },
        NoiceCmdlinePopupBorder = { fg = c.blue, bg = popup },
        NoiceCmdlineIcon = accent,
        NoicePopupmenuMatch = accent,
        StatusLine = { fg = c.text, bg = c.mantle },
        EditorPosition = { fg = c.overlay1, bg = c.mantle },
        EditorStatusEdge = { fg = c.surface0, bg = c.mantle },
        EditorStatusPath = { fg = c.overlay1, bg = c.surface0 },
        EditorStatusFile = { fg = c.text, bg = c.surface0, bold = true },
        EditorStatusModified = { fg = c.yellow, bg = c.surface0 },
        EditorBranch = { fg = c.blue, bg = c.surface0 },
        GitSignsCurrentLineBlame = { fg = c.overlay0 },
        GitSignsChange = { fg = c.blue },
        GitSignsChangedelete = { fg = c.red },
        SnacksDashboardHeader = accent,
        SnacksDashboardDesc = { fg = c.text },
        SnacksDashboardIcon = { fg = c.overlay1 },
        SnacksDashboardKey = accent,
        SnacksPickerDir = { fg = c.overlay1 },
        SnacksPickerPrompt = accent,
        SnacksPickerMatch = accent,
        SnacksPickerListCursorLine = { bg = c.surface1 },
        SnacksPickerGitStatusAdded = { link = "GitSignsAdd" },
        SnacksPickerGitStatusModified = { link = "GitSignsChange" },
        SnacksPickerGitStatusDeleted = { link = "GitSignsDelete" },
        SnacksPickerGitStatusStaged = { fg = c.teal },
        SnacksPickerTitle = { link = "FloatTitle" },
        SnacksPickerPreviewTitle = { link = "FloatTitle" },
        EditorConfirmBorder = { fg = c.blue, bg = popup },
        EditorConfirmTitle = { fg = c.overlay1, bg = popup },
        EditorTerminal = { fg = c.text, bg = c.mantle },
        EditorSidebar = { fg = c.text, bg = c.mantle },
        EditorSidebarTitle = { fg = c.blue, bg = c.crust, bold = true },
        EditorSidebarTitleBadge = { fg = c.peach, bg = c.crust, bold = true },
        EditorSidebarRoot = { fg = c.blue, bold = true },
        EditorSidebarRootIcon = { fg = c.blue },
        EditorSidebarBranch = { fg = c.overlay1, italic = true },
        EditorSidebarDirectory = { fg = c.text, bold = true },
        EditorSidebarFolderIcon = { fg = blend(c.blue, c.text, 0.72) },
        EditorSidebarChevron = { fg = c.overlay0 },
        EditorSidebarChevronActive = { fg = c.blue },
        EditorSidebarIndent = { fg = c.surface1 },
        EditorSidebarIndentActive = { fg = blend(c.blue, c.surface1, 0.45) },
        EditorSidebarMuted = { fg = c.overlay1 },
        EditorSidebarHidden = { fg = c.overlay1 },
        EditorSidebarIgnored = { fg = c.overlay0, italic = true },
        EditorSidebarSymlink = { fg = c.teal },
        EditorSidebarCurrent = { fg = c.blue, bold = true },
        EditorSidebarActiveLine = { bg = blend(c.blue, c.mantle, 0.085) },
        EditorSidebarCursor = { bg = blend(c.blue, c.surface0, 0.16) },
        EditorSidebarSeparator = { fg = c.surface0, bg = c.mantle },
        EditorSidebarTransferMove = { fg = c.mauve, italic = true },
        EditorSidebarTransferMoveBadge = { fg = c.mauve, bold = true },
        EditorSidebarTransferCopyBadge = { fg = c.teal, bold = true },
        EditorTreeHintKey = { fg = c.blue, bg = c.surface0, bold = true },
        EditorTreeHintKeySep = { fg = c.overlay0, bg = c.surface0 },
        EditorTreeHintKeyPartial = { fg = c.peach, bg = c.surface0, bold = true },
        EditorTreeHintKeyActive = { fg = c.crust, bg = c.peach, bold = true },
        EditorTreeHintKeyAccent = { fg = c.crust, bg = c.mauve, bold = true },
        EditorTreeHintDesc = { fg = c.overlay1, bg = c.mantle },
        EditorTreeHintDescActive = { fg = c.peach, bg = c.mantle },
      }
      for state, color in pairs({
        Staged = c.green,
        Worktree = c.yellow,
        Untracked = c.teal,
        Conflict = c.red,
      }) do
        highlights["EditorGit" .. state] = { fg = color }
        highlights["EditorGitStatus" .. state] = { fg = color, bg = c.surface0 }
      end
      for style, color in pairs(accents) do
        local tone = c[color]
        local line = blend(tone, c.base, 0.065)
        highlights["EditorMode" .. style] = { fg = c.crust, bg = tone, bold = true }
        highlights["EditorModeEdge" .. style] = { fg = tone, bg = c.surface0 }
        highlights["EditorRuler" .. style] = { fg = tone, bg = c.surface0, bold = true }
        highlights["EditorLine" .. style] = { bg = line }
        highlights["EditorLineNumber" .. style] = { fg = tone, bold = true }
      end
      return highlights
    end,
  })

  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("EditorBackground", { clear = true }),
    callback = function()
      for _, name in ipairs({ "Normal", "NormalNC", "EditorTerminal" }) do
        background[name] = vim.api.nvim_get_hl(0, { name = name })
      end
      apply_background()
    end,
  })

  vim.cmd.colorscheme("catppuccin-mocha")
end

return M
