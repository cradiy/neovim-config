local M = {}

local transparent = false
local background = {}
local current_palette = {}

local accents = {
  Normal = "blue",
  Insert = "green",
  Visual = "magenta",
  Replace = "orange",
  Command = "yellow",
  Terminal = "teal",
}

function M.palette()
  return current_palette
end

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
  local util = require("tokyonight.util")
  local function mix(fg, bg, alpha)
    return util.blend(fg, alpha, bg)
  end

  require("tokyonight").setup({
    style = "night",
    transparent = false,
    terminal_colors = true,
    styles = {
      comments = { italic = true },
      keywords = { italic = true },
      sidebars = "dark",
      floats = "dark",
    },
    on_highlights = function(hl, c)
      local base = c.bg
      local mantle = c.bg_dark
      local crust = c.bg_dark1
      local surface0 = c.bg_highlight
      local surface1 = c.fg_gutter
      local surface2 = c.terminal_black
      local overlay0 = c.comment
      local overlay1 = c.dark5
      local text = c.fg
      local popup = mix(surface0, base, 0.42)
      local inactive_bg = mix(mantle, base, 0.48)
      local accent = { fg = c.blue, bold = true }

      current_palette = {
        base = base,
        mantle = mantle,
        crust = crust,
        surface0 = surface0,
        surface1 = surface1,
        surface2 = surface2,
        overlay0 = overlay0,
        overlay1 = overlay1,
        text = text,
        popup = popup,
        blue = c.blue,
        green = c.green,
        magenta = c.magenta,
        orange = c.orange,
        yellow = c.yellow,
        teal = c.teal,
        cyan = c.cyan,
        red = c.red,
        tab_active = mix(c.blue, surface0, 0.16),
      }

      local custom = {
        Normal = { fg = text, bg = base },
        NormalNC = { fg = mix(text, overlay1, 0.84), bg = inactive_bg },
        NormalFloat = { fg = text, bg = popup },
        FloatBorder = { fg = surface2, bg = popup },
        FloatTitle = { fg = c.blue, bg = popup, bold = true },
        FloatFooter = { fg = overlay1, bg = popup },
        WinSeparator = { fg = surface1 },
        LineNr = { fg = overlay0 },
        SignColumn = { link = "Normal" },
        FoldColumn = { fg = overlay0, bg = base },
        Folded = { fg = overlay1, bg = mix(surface0, base, 0.55), italic = true },
        EditorFoldBadge = { fg = c.blue, bg = mix(c.blue, surface0, 0.24), bold = true },
        TreesitterContext = { bg = mix(surface0, base, 0.34) },
        TreesitterContextLineNumber = { fg = c.blue, bg = mix(surface0, base, 0.34) },
        TreesitterContextBottom = { sp = surface1, underline = true },
        EndOfBuffer = { fg = base },
        NonText = { fg = surface1 },
        SpecialKey = { fg = surface1 },
        Comment = { fg = overlay0, italic = true },
        Visual = { bg = mix(c.blue, surface0, 0.28) },
        Search = { fg = text, bg = mix(c.blue, surface0, 0.34) },
        IncSearch = { fg = crust, bg = c.blue, bold = true },
        CurSearch = { fg = crust, bg = c.orange, bold = true },
        MatchParen = { fg = c.orange, bg = mix(c.orange, base, 0.16), bold = true },
        EditorYank = { bg = mix(c.blue, base, 0.34) },
        FlashMatch = { fg = text, bg = mix(c.blue, surface0, 0.45) },
        FlashCurrent = { fg = crust, bg = c.orange, bold = true },
        FlashLabel = { fg = crust, bg = c.red, bold = true },
        FlashBackdrop = { fg = overlay0 },
        LspReferenceText = { bg = mix(c.blue, base, 0.15) },
        LspReferenceRead = { link = "LspReferenceText" },
        LspReferenceWrite = { bg = mix(c.orange, base, 0.17) },
        LspInlayHint = { fg = overlay0, bg = mix(surface0, base, 0.35), italic = true },
        DiagnosticVirtualTextError = { fg = c.red, bg = mix(c.red, base, 0.1) },
        DiagnosticVirtualTextWarn = { fg = c.yellow, bg = mix(c.yellow, base, 0.1) },
        DiagnosticVirtualTextInfo = { fg = c.blue, bg = mix(c.blue, base, 0.1) },
        DiagnosticVirtualTextHint = { fg = c.teal, bg = mix(c.teal, base, 0.1) },
        DiagnosticUnderlineError = { sp = c.red, undercurl = true },
        DiagnosticUnderlineWarn = { sp = c.yellow, undercurl = true },
        DiagnosticUnderlineInfo = { sp = c.blue, undercurl = true },
        DiagnosticUnderlineHint = { sp = c.teal, undercurl = true },
        SatelliteBar = { bg = mix(surface0, base, 0.45) },
        SatelliteCursor = { fg = c.blue },
        SatelliteSearch = { fg = c.orange },
        SatelliteGitSignsAdd = { fg = c.green },
        SatelliteGitSignsChange = { fg = c.blue },
        SatelliteGitSignsDelete = { fg = c.red },
        SatelliteDiagnosticError = { fg = c.red },
        SatelliteDiagnosticWarn = { fg = c.yellow },
        SatelliteDiagnosticInfo = { fg = c.blue },
        SatelliteDiagnosticHint = { fg = c.teal },
        DiffAdd = { bg = mix(c.green, base, 0.14) },
        DiffDelete = { bg = mix(c.red, base, 0.14) },
        DiffChange = { bg = mix(c.blue, base, 0.12) },
        DiffText = { bg = mix(c.blue, base, 0.28) },
        DiffviewNormal = { fg = text, bg = mantle },
        DiffviewWinSeparator = { fg = surface1, bg = mantle },
        DiffviewFilePanelTitle = { fg = c.blue, bold = true },
        DiffviewFilePanelCounter = { fg = c.orange, bold = true },
        DiffviewFilePanelFileName = { fg = text },
        DiffviewFilePanelPath = { fg = overlay1 },
        DiffviewFilePanelSelected = { fg = c.blue, bg = mix(c.blue, surface0, 0.2), bold = true },
        DiffviewFolderSign = { fg = mix(c.blue, text, 0.72) },
        DiffviewFolderName = { fg = text, bold = true },
        DiffviewStatusAdded = { fg = c.green, bold = true },
        DiffviewStatusUntracked = { fg = c.teal, bold = true },
        DiffviewStatusModified = { fg = c.yellow, bold = true },
        DiffviewStatusRenamed = { fg = c.blue, bold = true },
        DiffviewStatusDeleted = { fg = c.red, bold = true },
        DiffviewStatusUnmerged = { fg = c.red, bold = true },
        DiffviewDiffAddAsDelete = { bg = mix(c.red, base, 0.14) },
        DiffviewDiffDeleteDim = { fg = surface2, bg = mix(c.red, base, 0.08) },
        EditorConflictCurrent = { bg = mix(c.teal, base, 0.14) },
        EditorConflictCurrentLabel = { fg = c.teal, bg = mix(c.teal, base, 0.26), bold = true },
        EditorConflictIncoming = { bg = mix(c.blue, base, 0.14) },
        EditorConflictIncomingLabel = { fg = c.blue, bg = mix(c.blue, base, 0.26), bold = true },
        EditorConflictAncestor = { bg = mix(c.magenta, base, 0.12) },
        EditorConflictAncestorLabel = { fg = c.magenta, bg = mix(c.magenta, base, 0.24), bold = true },
        EditorConflictSeparator = { fg = overlay1, bg = surface0, bold = true },
        EditorConflictHint = { fg = overlay1, italic = true },
        Pmenu = { link = "NormalFloat" },
        PmenuSel = { fg = text, bg = mix(c.blue, surface0, 0.24), bold = true },
        BlinkCmpMenu = { fg = text, bg = popup },
        BlinkCmpMenuBorder = { fg = surface2, bg = popup },
        BlinkCmpMenuSelection = { fg = text, bg = mix(c.blue, surface0, 0.28), bold = true },
        BlinkCmpScrollBarThumb = { bg = c.blue },
        BlinkCmpScrollBarGutter = { bg = surface0 },
        BlinkCmpLabel = { fg = text },
        BlinkCmpLabelDeprecated = { fg = overlay0, strikethrough = true },
        BlinkCmpLabelMatch = accent,
        BlinkCmpLabelDetail = { fg = overlay1 },
        BlinkCmpLabelDescription = { fg = overlay1, italic = true },
        BlinkCmpSource = { fg = overlay0, italic = true },
        BlinkCmpDoc = { fg = text, bg = popup },
        BlinkCmpDocBorder = { fg = surface2, bg = popup },
        BlinkCmpDocSeparator = { fg = surface1, bg = popup },
        BlinkCmpGhostText = { fg = overlay0, italic = true },
        BlinkCmpKindText = { fg = overlay1 },
        BlinkCmpKindMethod = { fg = c.cyan },
        BlinkCmpKindFunction = { fg = c.blue },
        BlinkCmpKindConstructor = { fg = c.orange },
        BlinkCmpKindField = { fg = c.teal },
        BlinkCmpKindVariable = { fg = text },
        BlinkCmpKindClass = { fg = c.orange },
        BlinkCmpKindInterface = { fg = c.yellow },
        BlinkCmpKindModule = { fg = c.blue },
        BlinkCmpKindProperty = { fg = c.teal },
        BlinkCmpKindUnit = { fg = c.orange },
        BlinkCmpKindValue = { fg = c.orange },
        BlinkCmpKindEnum = { fg = c.yellow },
        BlinkCmpKindKeyword = { fg = c.magenta },
        BlinkCmpKindSnippet = { fg = c.green },
        BlinkCmpKindColor = { fg = c.cyan },
        BlinkCmpKindFile = { fg = c.blue },
        BlinkCmpKindReference = { fg = c.cyan },
        BlinkCmpKindFolder = { fg = c.blue },
        BlinkCmpKindEnumMember = { fg = c.teal },
        BlinkCmpKindConstant = { fg = c.orange },
        BlinkCmpKindStruct = { fg = c.orange },
        BlinkCmpKindEvent = { fg = c.yellow },
        BlinkCmpKindOperator = { fg = c.cyan },
        BlinkCmpKindTypeParameter = { fg = c.magenta },
        TroubleNormal = { fg = text, bg = mantle },
        TroubleNormalNC = { fg = text, bg = mantle },
        WhichKey = { fg = c.orange, bold = true },
        WhichKeyDesc = { fg = text },
        WhichKeyGroup = { fg = c.blue, bold = true },
        WhichKeySeparator = { fg = overlay0 },
        WhichKeyValue = { fg = overlay1 },
        WhichKeyNormal = { link = "NormalFloat" },
        WhichKeyBorder = { fg = surface2, bg = popup },
        WhichKeyTitle = { link = "FloatTitle" },
        NoiceCmdlinePopup = { link = "NormalFloat" },
        NoiceCmdlinePopupBorder = { fg = c.blue, bg = popup },
        NoiceCmdlinePopupTitle = { fg = c.blue, bg = popup, bold = true },
        NoiceCmdlineIcon = accent,
        NoiceCmdlinePopupBorderSearch = { fg = c.orange, bg = popup },
        NoiceCmdlinePopupTitleSearch = { fg = c.orange, bg = popup, bold = true },
        NoiceCmdlineIconSearch = { fg = c.orange, bold = true },
        NoiceCmdlinePopupBorderFilter = { fg = c.green, bg = popup },
        NoiceCmdlinePopupTitleFilter = { fg = c.green, bg = popup, bold = true },
        NoiceCmdlineIconFilter = { fg = c.green, bold = true },
        NoiceCmdlinePopupBorderLua = { fg = c.magenta, bg = popup },
        NoiceCmdlinePopupTitleLua = { fg = c.magenta, bg = popup, bold = true },
        NoiceCmdlineIconLua = { fg = c.magenta, bold = true },
        NoiceCmdlinePopupBorderHelp = { fg = c.teal, bg = popup },
        NoiceCmdlinePopupTitleHelp = { fg = c.teal, bg = popup, bold = true },
        NoiceCmdlineIconHelp = { fg = c.teal, bold = true },
        NoicePopupmenu = { link = "NormalFloat" },
        NoicePopupmenuBorder = { fg = surface2, bg = popup },
        NoicePopupmenuSelected = { link = "PmenuSel" },
        NoicePopupmenuMatch = accent,
        NoiceMini = { fg = text, bg = popup },
        NoiceMiniBorder = { fg = surface2, bg = popup },
        StatusLine = { fg = text, bg = mantle },
        EditorPosition = { fg = overlay1, bg = mantle },
        EditorStatusEdge = { fg = surface0, bg = mantle },
        EditorPillEdge = { fg = surface0, bg = mantle },
        EditorRecordingPillEdge = { fg = c.red, bg = mantle },
        EditorStatusPath = { fg = overlay1, bg = surface0 },
        EditorStatusMeta = { fg = overlay1, bg = surface0 },
        EditorStatusLsp = { fg = c.green, bg = surface0 },
        EditorStatusSep = { fg = surface2, bg = surface0 },
        EditorStatusFile = { fg = text, bg = surface0, bold = true },
        EditorStatusModified = { fg = c.yellow, bg = surface0 },
        EditorStatusRecording = { fg = crust, bg = c.red, bold = true },
        EditorStatusSearch = { fg = c.yellow, bg = surface0, bold = true },
        EditorStatusDiagError = { fg = c.red, bg = surface0, bold = true },
        EditorStatusDiagWarn = { fg = c.yellow, bg = surface0, bold = true },
        EditorStatusDiagInfo = { fg = c.blue, bg = surface0 },
        EditorStatusDiagHint = { fg = c.teal, bg = surface0 },
        EditorBranch = { fg = c.blue, bg = surface0, bold = true },
        GitSignsCurrentLineBlame = { fg = overlay0, italic = true },
        GitSignsAdd = { fg = c.green },
        GitSignsChange = { fg = c.blue },
        GitSignsDelete = { fg = c.red },
        GitSignsChangedelete = { fg = c.red },
        SnacksDashboardHeader = accent,
        SnacksDashboardTitle = accent,
        SnacksDashboardDesc = { fg = text },
        SnacksDashboardIcon = { fg = c.blue },
        SnacksDashboardKey = { fg = c.orange, bold = true },
        SnacksDashboardFile = { fg = text },
        SnacksDashboardDir = { fg = overlay1 },
        SnacksDashboardFooter = { fg = overlay0, italic = true },
        SnacksDashboardSpecial = { fg = c.magenta, bold = true },
        WinBar = { link = "EditorWinbar" },
        WinBarNC = { link = "EditorWinbarNC" },
        EditorWinbar = { fg = overlay1, bg = base },
        EditorWinbarMark = { fg = c.blue, bg = base },
        EditorWinbarSep = { fg = surface2, bg = base },
        EditorWinbarFile = { fg = text, bg = base, bold = true },
        EditorWinbarModified = { fg = c.yellow, bg = base },
        EditorWinbarSymbolIcon = { fg = c.blue, bg = base },
        EditorWinbarSymbol = { fg = c.cyan, bg = base },
        EditorWinbarPin = { fg = c.orange, bg = base, bold = true },
        EditorWinbarNC = { fg = overlay0, bg = inactive_bg },
        EditorWinbarFileNC = { fg = overlay1, bg = inactive_bg },
        EditorWinbarSepNC = { fg = surface1, bg = inactive_bg },
        EditorWinbarModifiedNC = { fg = c.yellow, bg = inactive_bg },
        SnacksPickerNormal = { fg = text, bg = popup },
        SnacksPickerList = { fg = text, bg = popup },
        SnacksPickerInput = { fg = text, bg = popup },
        SnacksPickerPreview = { fg = text, bg = base },
        SnacksPickerBorder = { fg = surface2, bg = popup },
        SnacksPickerInputBorder = { fg = c.blue, bg = popup },
        SnacksPickerPreviewBorder = { fg = surface2, bg = base },
        SnacksPickerDir = { fg = overlay1 },
        SnacksPickerPrompt = accent,
        SnacksPickerMatch = accent,
        SnacksPickerListCursorLine = { bg = mix(c.blue, surface0, 0.24) },
        SnacksPickerGitStatusAdded = { link = "GitSignsAdd" },
        SnacksPickerGitStatusModified = { link = "GitSignsChange" },
        SnacksPickerGitStatusDeleted = { link = "GitSignsDelete" },
        SnacksPickerGitStatusStaged = { fg = c.teal },
        SnacksPickerTitle = { fg = c.blue, bg = popup, bold = true },
        SnacksPickerPreviewTitle = { fg = c.blue, bg = base, bold = true },
        SnacksPickerToggle = { fg = c.blue, bg = mix(c.blue, surface0, 0.24), bold = true },
        SnacksDiffAdd = { bg = mix(c.green, base, 0.13) },
        SnacksDiffDelete = { bg = mix(c.red, base, 0.13) },
        SnacksDiffContext = { bg = base },
        SnacksDiffAddLineNr = { fg = c.green, bg = mix(c.green, base, 0.18) },
        SnacksDiffDeleteLineNr = { fg = c.red, bg = mix(c.red, base, 0.18) },
        SnacksDiffContextLineNr = { fg = overlay0, bg = base },
        SnacksIndent = { fg = mix(surface1, base, 0.55) },
        SnacksIndentScope = { fg = mix(c.blue, surface1, 0.6) },
        SnacksWords = { link = "LspReferenceText" },
        SnacksInputIcon = accent,
        SnacksInputTitle = { link = "FloatTitle" },
        SnacksInputBorder = { fg = c.blue, bg = popup },
        SnacksNotifierInfo = { fg = text, bg = popup },
        SnacksNotifierWarn = { fg = text, bg = popup },
        SnacksNotifierError = { fg = text, bg = popup },
        SnacksNotifierDebug = { fg = text, bg = popup },
        SnacksNotifierTrace = { fg = text, bg = popup },
        SnacksNotifierIconInfo = { fg = c.blue, bg = popup },
        SnacksNotifierIconWarn = { fg = c.yellow, bg = popup },
        SnacksNotifierIconError = { fg = c.red, bg = popup },
        SnacksNotifierIconDebug = { fg = overlay1, bg = popup },
        SnacksNotifierIconTrace = { fg = c.magenta, bg = popup },
        SnacksNotifierTitleInfo = { fg = c.blue, bg = popup, bold = true },
        SnacksNotifierTitleWarn = { fg = c.yellow, bg = popup, bold = true },
        SnacksNotifierTitleError = { fg = c.red, bg = popup, bold = true },
        SnacksNotifierTitleDebug = { fg = overlay1, bg = popup, bold = true },
        SnacksNotifierTitleTrace = { fg = c.magenta, bg = popup, bold = true },
        SnacksNotifierBorderInfo = { fg = mix(c.blue, surface2, 0.6), bg = popup },
        SnacksNotifierBorderWarn = { fg = mix(c.yellow, surface2, 0.6), bg = popup },
        SnacksNotifierBorderError = { fg = mix(c.red, surface2, 0.65), bg = popup },
        SnacksNotifierBorderDebug = { fg = surface2, bg = popup },
        SnacksNotifierBorderTrace = { fg = mix(c.magenta, surface2, 0.6), bg = popup },
        EditorConfirmBorder = { fg = c.blue, bg = popup },
        EditorConfirmTitle = { fg = overlay1, bg = popup },
        EditorPackHeader = { fg = text, bold = true },
        EditorPackName = { fg = text },
        EditorPackDivider = { fg = surface1 },
        EditorPackSelected = { fg = c.orange, bold = true },
        EditorPackCheckOn = { fg = c.orange, bold = true },
        EditorPackCheckOff = { fg = surface2 },
        EditorPackActive = { fg = c.green },
        EditorPackUnused = { fg = c.yellow, italic = true },
        EditorPackOutdated = { fg = c.cyan, bold = true },
        EditorPackError = { fg = c.red },
        EditorPackRev = { fg = c.teal },
        EditorPackVersion = { fg = c.magenta },
        EditorPackMuted = { fg = overlay1 },
        EditorPackKey = { fg = c.blue, bg = surface0, bold = true },
        EditorPackCursorLine = { bg = mix(c.blue, surface0, 0.24) },
        EditorTerminal = { fg = text, bg = mantle },
        EditorTerminalBar = { fg = c.teal, bg = crust, bold = true },
        EditorTerminalBarMeta = { fg = overlay1, bg = crust },
        RainbowDelimiterBlue = { fg = mix(c.blue, text, 0.78) },
        RainbowDelimiterCyan = { fg = mix(c.cyan, text, 0.78) },
        RainbowDelimiterViolet = { fg = mix(c.magenta, text, 0.78) },
        RainbowDelimiterOrange = { fg = mix(c.orange, text, 0.78) },
        RainbowDelimiterGreen = { fg = mix(c.green, text, 0.78) },
        RainbowDelimiterYellow = { fg = mix(c.yellow, text, 0.78) },
        RainbowDelimiterRed = { fg = mix(c.red, text, 0.72) },
        EditorSidebar = { fg = text, bg = mantle },
        EditorSidebarTitle = { fg = c.blue, bg = crust, bold = true },
        EditorSidebarTitleBadge = { fg = c.orange, bg = crust, bold = true },
        EditorSidebarRoot = { fg = c.blue, bold = true },
        EditorSidebarRootIcon = { fg = c.blue },
        EditorSidebarBranch = { fg = overlay1, italic = true },
        EditorSidebarDirectory = { fg = text, bold = true },
        EditorSidebarFolderIcon = { fg = mix(c.blue, text, 0.72) },
        EditorSidebarChevron = { fg = overlay0 },
        EditorSidebarChevronActive = { fg = c.blue },
        EditorSidebarIndent = { fg = surface1 },
        EditorSidebarIndentActive = { fg = mix(c.blue, surface1, 0.5) },
        EditorSidebarMuted = { fg = overlay1 },
        EditorSidebarHidden = { fg = overlay1 },
        EditorSidebarIgnored = { fg = overlay0, italic = true },
        EditorSidebarSymlink = { fg = c.teal },
        EditorSidebarCurrent = { fg = c.blue, bold = true },
        EditorSidebarActiveLine = { bg = mix(c.blue, mantle, 0.1) },
        EditorSidebarCursor = { bg = mix(c.blue, surface0, 0.2) },
        EditorSidebarSeparator = { fg = surface0, bg = mantle },
        EditorSidebarTransferMove = { fg = c.magenta, italic = true },
        EditorSidebarTransferMoveBadge = { fg = c.magenta, bold = true },
        EditorSidebarTransferCopyBadge = { fg = c.teal, bold = true },
        EditorTreeHintKey = { fg = c.blue, bg = surface0, bold = true },
        EditorTreeHintKeySep = { fg = overlay0, bg = surface0 },
        EditorTreeHintKeyPartial = { fg = c.orange, bg = surface0, bold = true },
        EditorTreeHintKeyActive = { fg = crust, bg = c.orange, bold = true },
        EditorTreeHintKeyAccent = { fg = crust, bg = c.magenta, bold = true },
        EditorTreeHintDesc = { fg = overlay1, bg = mantle },
        EditorTreeHintDescActive = { fg = c.orange, bg = mantle },
      }

      for state, color in pairs({
        Staged = c.green,
        Worktree = c.yellow,
        Untracked = c.teal,
        Conflict = c.red,
      }) do
        custom["EditorGit" .. state] = { fg = color }
        custom["EditorGitStatus" .. state] = { fg = color, bg = surface0 }
        custom["EditorGitWinbar" .. state] = { fg = color, bg = base }
      end

      for style, color in pairs(accents) do
        local tone = c[color]
        local line = mix(tone, base, 0.075)
        custom["EditorMode" .. style] = { fg = crust, bg = tone, bold = true }
        custom["EditorModeEdge" .. style] = { fg = tone, bg = surface0 }
        custom["EditorModePillEdge" .. style] = { fg = tone, bg = mantle }
        custom["EditorRuler" .. style] = { fg = tone, bg = surface0, bold = true }
        custom["EditorLine" .. style] = { bg = line }
        custom["EditorLineNumber" .. style] = { fg = tone, bold = true }
      end

      for group, spec in pairs(custom) do
        hl[group] = spec
      end
    end,
  })

  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("EditorBackground", { clear = true }),
    callback = function()
      for _, name in ipairs({
        "Normal", "NormalNC", "SignColumn", "FoldColumn", "EditorTerminal",
        "EditorWinbar", "EditorWinbarMark", "EditorWinbarSep", "EditorWinbarFile", "EditorWinbarModified",
        "EditorWinbarSymbolIcon", "EditorWinbarSymbol",
        "EditorWinbarNC", "EditorWinbarFileNC", "EditorWinbarSepNC", "EditorWinbarModifiedNC",
        "EditorGitWinbarStaged", "EditorGitWinbarWorktree", "EditorGitWinbarUntracked", "EditorGitWinbarConflict",
      }) do
        background[name] = vim.api.nvim_get_hl(0, { name = name })
      end
      apply_background()
    end,
  })

  vim.cmd.colorscheme("tokyonight-night")
end

return M
