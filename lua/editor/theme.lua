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
    integrations = {
      snacks = { enabled = true },
      mini = { enabled = true },
      gitsigns = true,
      treesitter = true,
      noice = true,
      which_key = true,
      blink_cmp = true,
      mason = true,
      lsp_trouble = true,
    },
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
      local inactive_bg = blend(c.mantle, c.base, 0.45)
      local accent = { fg = c.blue, bold = true }
      local highlights = {
        Normal = { fg = c.text, bg = c.base },
        NormalNC = { fg = blend(c.text, c.overlay1, 0.84), bg = inactive_bg },
        NormalFloat = { fg = c.text, bg = popup },
        FloatBorder = { fg = c.surface2, bg = popup },
        FloatTitle = { fg = c.blue, bg = popup, bold = true },
        WhichKeyNormal = { link = "NormalFloat" },
        WhichKeyBorder = { link = "FloatBorder" },
        WhichKeyTitle = { link = "FloatTitle" },
        WinSeparator = { fg = c.surface1 },
        LineNr = { fg = c.overlay0 },
        SignColumn = { link = "Normal" },
        FoldColumn = { fg = c.overlay0, bg = c.base },
        Folded = { fg = c.overlay1, bg = blend(c.surface0, c.base, 0.55), italic = true },
        EndOfBuffer = { fg = c.base },
        Comment = { fg = c.overlay1, italic = true },
        Visual = { bg = blend(c.blue, c.surface0, 0.24) },
        Search = { fg = c.text, bg = blend(c.blue, c.surface0, 0.3) },
        IncSearch = { fg = c.crust, bg = c.blue, bold = true },
        CurSearch = { fg = c.crust, bg = c.peach, bold = true },
        MatchParen = { fg = c.peach, bg = blend(c.peach, c.base, 0.16), bold = true },
        EditorYank = { bg = blend(c.blue, c.base, 0.32) },
        FlashMatch = { fg = c.text, bg = blend(c.blue, c.surface0, 0.45) },
        FlashCurrent = { fg = c.crust, bg = c.peach, bold = true },
        FlashLabel = { fg = c.crust, bg = c.red, bold = true },
        FlashBackdrop = { fg = c.overlay0 },
        LspReferenceText = { bg = blend(c.blue, c.base, 0.14) },
        LspReferenceRead = { link = "LspReferenceText" },
        LspReferenceWrite = { bg = blend(c.peach, c.base, 0.16) },
        LspInlayHint = { fg = c.overlay0, bg = blend(c.surface0, c.base, 0.35), italic = true },
        DiagnosticVirtualTextError = { fg = c.red, bg = blend(c.red, c.base, 0.1) },
        DiagnosticVirtualTextWarn = { fg = c.yellow, bg = blend(c.yellow, c.base, 0.1) },
        DiagnosticVirtualTextInfo = { fg = c.blue, bg = blend(c.blue, c.base, 0.1) },
        DiagnosticVirtualTextHint = { fg = c.teal, bg = blend(c.teal, c.base, 0.1) },
        BlinkCmpMenu = { fg = c.text, bg = popup },
        BlinkCmpMenuBorder = { fg = c.surface2, bg = popup },
        BlinkCmpMenuSelection = { fg = c.text, bg = blend(c.blue, c.surface0, 0.22), bold = true },
        BlinkCmpDoc = { fg = c.text, bg = popup },
        BlinkCmpDocBorder = { fg = c.surface2, bg = popup },
        BlinkCmpDocSeparator = { fg = c.surface1, bg = popup },
        BlinkCmpLabelMatch = accent,
        BlinkCmpGhostText = { fg = c.overlay0, italic = true },
        TroubleNormal = { fg = c.text, bg = c.mantle },
        TroubleNormalNC = { fg = c.text, bg = c.mantle },
        Pmenu = { link = "NormalFloat" },
        PmenuSel = { fg = c.text, bg = c.surface1, bold = true },
        NoiceCmdlinePopup = { link = "NormalFloat" },
        NoiceCmdlinePopupBorder = { fg = c.blue, bg = popup },
        NoiceCmdlineIcon = accent,
        NoicePopupmenuMatch = accent,
        StatusLine = { fg = c.text, bg = c.mantle },
        EditorPosition = { fg = c.overlay1, bg = c.mantle },
        EditorStatusEdge = { fg = c.surface0, bg = c.mantle },
        EditorPillEdge = { fg = c.surface0, bg = c.mantle },
        EditorRecordingPillEdge = { fg = c.red, bg = c.mantle },
        EditorStatusPath = { fg = c.overlay1, bg = c.surface0 },
        EditorStatusMeta = { fg = c.overlay1, bg = c.surface0 },
        EditorStatusSep = { fg = c.surface2, bg = c.surface0 },
        EditorStatusFile = { fg = c.text, bg = c.surface0, bold = true },
        EditorStatusModified = { fg = c.yellow, bg = c.surface0 },
        EditorStatusRecording = { fg = c.crust, bg = c.red, bold = true },
        EditorStatusSearch = { fg = c.yellow, bg = c.surface0, bold = true },
        EditorStatusDiagError = { fg = c.red, bg = c.surface0, bold = true },
        EditorStatusDiagWarn = { fg = c.yellow, bg = c.surface0, bold = true },
        EditorStatusDiagInfo = { fg = c.blue, bg = c.surface0 },
        EditorStatusDiagHint = { fg = c.teal, bg = c.surface0 },
        EditorBranch = { fg = c.blue, bg = c.surface0, bold = true },
        GitSignsCurrentLineBlame = { fg = c.overlay0 },
        GitSignsChange = { fg = c.blue },
        GitSignsChangedelete = { fg = c.red },
        SnacksDashboardHeader = accent,
        SnacksDashboardTitle = accent,
        SnacksDashboardDesc = { fg = c.text },
        SnacksDashboardIcon = { fg = c.blue },
        SnacksDashboardKey = { fg = c.peach, bold = true },
        SnacksDashboardFile = { fg = c.text },
        SnacksDashboardDir = { fg = c.overlay1 },
        SnacksDashboardFooter = { fg = c.overlay0, italic = true },
        SnacksDashboardSpecial = { fg = c.mauve, bold = true },
        WinBar = { link = "EditorWinbar" },
        WinBarNC = { link = "EditorWinbarNC" },
        EditorWinbar = { fg = c.overlay1, bg = c.base },
        EditorWinbarMark = { fg = c.blue, bg = c.base },
        EditorWinbarSep = { fg = c.surface2, bg = c.base },
        EditorWinbarFile = { fg = c.text, bg = c.base, bold = true },
        EditorWinbarModified = { fg = c.yellow, bg = c.base },
        EditorWinbarNC = { fg = c.overlay0, bg = inactive_bg },
        EditorWinbarFileNC = { fg = c.overlay1, bg = inactive_bg },
        EditorWinbarSepNC = { fg = c.surface1, bg = inactive_bg },
        EditorWinbarModifiedNC = { fg = c.yellow, bg = inactive_bg },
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
        SnacksIndent = { fg = blend(c.surface1, c.base, 0.55) },
        SnacksIndentScope = { fg = blend(c.blue, c.surface1, 0.55) },
        SnacksWords = { link = "LspReferenceText" },
        SnacksInputIcon = accent,
        SnacksInputTitle = { link = "FloatTitle" },
        SnacksInputBorder = { fg = c.blue, bg = popup },
        SnacksNotifierInfo = { fg = c.text, bg = popup },
        SnacksNotifierWarn = { fg = c.text, bg = popup },
        SnacksNotifierError = { fg = c.text, bg = popup },
        SnacksNotifierDebug = { fg = c.text, bg = popup },
        SnacksNotifierTrace = { fg = c.text, bg = popup },
        SnacksNotifierIconInfo = { fg = c.blue, bg = popup },
        SnacksNotifierIconWarn = { fg = c.yellow, bg = popup },
        SnacksNotifierIconError = { fg = c.red, bg = popup },
        SnacksNotifierIconDebug = { fg = c.overlay1, bg = popup },
        SnacksNotifierIconTrace = { fg = c.mauve, bg = popup },
        SnacksNotifierTitleInfo = { fg = c.blue, bg = popup, bold = true },
        SnacksNotifierTitleWarn = { fg = c.yellow, bg = popup, bold = true },
        SnacksNotifierTitleError = { fg = c.red, bg = popup, bold = true },
        SnacksNotifierTitleDebug = { fg = c.overlay1, bg = popup, bold = true },
        SnacksNotifierTitleTrace = { fg = c.mauve, bg = popup, bold = true },
        SnacksNotifierBorderInfo = { fg = blend(c.blue, c.surface2, 0.55), bg = popup },
        SnacksNotifierBorderWarn = { fg = blend(c.yellow, c.surface2, 0.6), bg = popup },
        SnacksNotifierBorderError = { fg = blend(c.red, c.surface2, 0.65), bg = popup },
        SnacksNotifierBorderDebug = { fg = c.surface2, bg = popup },
        SnacksNotifierBorderTrace = { fg = blend(c.mauve, c.surface2, 0.55), bg = popup },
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
        highlights["EditorGitWinbar" .. state] = { fg = color, bg = c.base }
      end
      for style, color in pairs(accents) do
        local tone = c[color]
        local line = blend(tone, c.base, 0.065)
        highlights["EditorMode" .. style] = { fg = c.crust, bg = tone, bold = true }
        highlights["EditorModeEdge" .. style] = { fg = tone, bg = c.surface0 }
        highlights["EditorModePillEdge" .. style] = { fg = tone, bg = c.mantle }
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
      for _, name in ipairs({
        "Normal", "NormalNC", "SignColumn", "FoldColumn", "EditorTerminal",
        "EditorWinbar", "EditorWinbarMark", "EditorWinbarSep", "EditorWinbarFile", "EditorWinbarModified",
        "EditorWinbarNC", "EditorWinbarFileNC", "EditorWinbarSepNC", "EditorWinbarModifiedNC",
        "EditorGitWinbarStaged", "EditorGitWinbarWorktree", "EditorGitWinbarUntracked", "EditorGitWinbarConflict",
      }) do
        background[name] = vim.api.nvim_get_hl(0, { name = name })
      end
      apply_background()
    end,
  })

  vim.cmd.colorscheme("catppuccin-mocha")
end

return M
