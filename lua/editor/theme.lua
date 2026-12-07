local M = {}

local api = vim.api
local ns = api.nvim_create_namespace("editor_theme_picker")
local DEFAULT_THEME = "tokyonight-night"

local transparent = false
local background_hls = {}
local current_palette = {}
local current_id = DEFAULT_THEME
local configured_families = {}

local accents = {
  Normal = "blue",
  Insert = "green",
  Visual = "magenta",
  Replace = "orange",
  Command = "yellow",
  Terminal = "teal",
}

local presets = {
  -- Tokyo Night
  {
    id = "tokyonight-night",
    label = "Tokyo Night · Night",
    family = "tokyonight",
    bg = "dark",
    p = {
      base = "#1a1b26", mantle = "#16161e", crust = "#13131a",
      surface0 = "#292e42", surface1 = "#3b4261", surface2 = "#414868",
      overlay0 = "#565f89", overlay1 = "#737aa2", text = "#c0caf5",
      blue = "#7aa2f7", green = "#9ece6a", magenta = "#bb9af7",
      orange = "#ff9e64", yellow = "#e0af68", teal = "#1abc9c",
      cyan = "#7dcfff", red = "#f7768e",
    },
  },
  {
    id = "tokyonight-storm",
    label = "Tokyo Night · Storm",
    family = "tokyonight",
    bg = "dark",
    p = {
      base = "#24283b", mantle = "#1f2335", crust = "#1b1e2d",
      surface0 = "#292e42", surface1 = "#3b4261", surface2 = "#414868",
      overlay0 = "#565f89", overlay1 = "#737aa2", text = "#c0caf5",
      blue = "#7aa2f7", green = "#9ece6a", magenta = "#bb9af7",
      orange = "#ff9e64", yellow = "#e0af68", teal = "#1abc9c",
      cyan = "#7dcfff", red = "#f7768e",
    },
  },
  {
    id = "tokyonight-moon",
    label = "Tokyo Night · Moon",
    family = "tokyonight",
    bg = "dark",
    p = {
      base = "#222436", mantle = "#1e2030", crust = "#191b29",
      surface0 = "#2f334d", surface1 = "#3b4261", surface2 = "#444a73",
      overlay0 = "#636da6", overlay1 = "#828bb8", text = "#c8d3f5",
      blue = "#82aaff", green = "#c3e88d", magenta = "#c099ff",
      orange = "#ff966c", yellow = "#ffc777", teal = "#4fd6be",
      cyan = "#86e1fc", red = "#ff757f",
    },
  },
  {
    id = "tokyonight-day",
    label = "Tokyo Night · Day",
    family = "tokyonight",
    bg = "light",
    p = {
      base = "#e1e2e7", mantle = "#d0d5e3", crust = "#c4c8da",
      surface0 = "#c4c8da", surface1 = "#a8aecb", surface2 = "#8990b3",
      overlay0 = "#848cb5", overlay1 = "#6172b0", text = "#3760bf",
      blue = "#2e7de9", green = "#587539", magenta = "#9854f1",
      orange = "#b15c00", yellow = "#8c6c3e", teal = "#118c74",
      cyan = "#007197", red = "#f52a65",
    },
  },
  -- Catppuccin
  {
    id = "catppuccin-mocha",
    label = "Catppuccin · Mocha",
    family = "catppuccin",
    bg = "dark",
    p = {
      base = "#1e1e2e", mantle = "#181825", crust = "#11111b",
      surface0 = "#313244", surface1 = "#45475a", surface2 = "#585b70",
      overlay0 = "#6c7086", overlay1 = "#7f849c", text = "#cdd6f4",
      blue = "#89b4fa", green = "#a6e3a1", magenta = "#cba6f7",
      orange = "#fab387", yellow = "#f9e2af", teal = "#94e2d5",
      cyan = "#89dceb", red = "#f38ba8",
    },
  },
  {
    id = "catppuccin-macchiato",
    label = "Catppuccin · Macchiato",
    family = "catppuccin",
    bg = "dark",
    p = {
      base = "#24273a", mantle = "#1e2030", crust = "#181926",
      surface0 = "#363a4f", surface1 = "#494d64", surface2 = "#5b6078",
      overlay0 = "#6e738d", overlay1 = "#8087a2", text = "#cad3f5",
      blue = "#8aadf4", green = "#a6da95", magenta = "#c6a0f6",
      orange = "#f5a97f", yellow = "#eed49f", teal = "#8bd5ca",
      cyan = "#91d7e3", red = "#ed8796",
    },
  },
  {
    id = "catppuccin-frappe",
    label = "Catppuccin · Frappé",
    family = "catppuccin",
    bg = "dark",
    p = {
      base = "#303446", mantle = "#292c3c", crust = "#232634",
      surface0 = "#414559", surface1 = "#51576d", surface2 = "#626880",
      overlay0 = "#737994", overlay1 = "#838ba7", text = "#c6d0f5",
      blue = "#8caaee", green = "#a6d189", magenta = "#ca9ee6",
      orange = "#ef9f76", yellow = "#e5c890", teal = "#81c8be",
      cyan = "#99d1db", red = "#e78284",
    },
  },
  {
    id = "catppuccin-latte",
    label = "Catppuccin · Latte",
    family = "catppuccin",
    bg = "light",
    p = {
      base = "#eff1f5", mantle = "#e6e9ef", crust = "#dce0e8",
      surface0 = "#ccd0da", surface1 = "#bcc0cc", surface2 = "#acb0be",
      overlay0 = "#9ca0b0", overlay1 = "#6c6f85", text = "#4c4f69",
      blue = "#1e66f5", green = "#40a02b", magenta = "#8839ef",
      orange = "#fe640b", yellow = "#df8e1d", teal = "#179299",
      cyan = "#04a5e5", red = "#d20f39",
    },
  },
  -- Kanagawa
  {
    id = "kanagawa-wave",
    label = "Kanagawa · Wave",
    family = "kanagawa",
    bg = "dark",
    p = {
      base = "#1f1f28", mantle = "#16161d", crust = "#121218",
      surface0 = "#2a2a37", surface1 = "#363646", surface2 = "#54546d",
      overlay0 = "#727169", overlay1 = "#938aa9", text = "#dcd7ba",
      blue = "#7e9cd8", green = "#98bb6c", magenta = "#957fb8",
      orange = "#ffa066", yellow = "#e6c384", teal = "#6a9589",
      cyan = "#7fb4ca", red = "#e46876",
    },
  },
  {
    id = "kanagawa-dragon",
    label = "Kanagawa · Dragon",
    family = "kanagawa",
    bg = "dark",
    p = {
      base = "#181616", mantle = "#12120f", crust = "#0d0c0c",
      surface0 = "#282727", surface1 = "#393836", surface2 = "#625e5a",
      overlay0 = "#737c73", overlay1 = "#a6a69c", text = "#c5c9c5",
      blue = "#8ba4b0", green = "#87a987", magenta = "#8992a7",
      orange = "#b6927b", yellow = "#c4b28a", teal = "#6a9589",
      cyan = "#8ea4a2", red = "#c4746e",
    },
  },
  {
    id = "kanagawa-lotus",
    label = "Kanagawa · Lotus",
    family = "kanagawa",
    bg = "light",
    p = {
      base = "#f2ecbc", mantle = "#e5ddb0", crust = "#d5cea3",
      surface0 = "#e7dba0", surface1 = "#d5cea3", surface2 = "#b5cbd2",
      overlay0 = "#8a8980", overlay1 = "#716e61", text = "#545464",
      blue = "#4d699b", green = "#6f894e", magenta = "#b35b79",
      orange = "#cc6d00", yellow = "#de9800", teal = "#4e8ca2",
      cyan = "#597b75", red = "#c84053",
    },
  },
  -- Rosé Pine
  {
    id = "rose-pine-main",
    label = "Rosé Pine · Main",
    family = "rose-pine",
    bg = "dark",
    p = {
      base = "#191724", mantle = "#1f1d2e", crust = "#14121d",
      surface0 = "#26233a", surface1 = "#403d52", surface2 = "#524f67",
      overlay0 = "#6e6a86", overlay1 = "#908caa", text = "#e0def4",
      blue = "#31748f", green = "#9ccfd8", magenta = "#c4a7e7",
      orange = "#ea9a97", yellow = "#f6c177", teal = "#9ccfd8",
      cyan = "#9ccfd8", red = "#eb6f92",
    },
  },
  {
    id = "rose-pine-moon",
    label = "Rosé Pine · Moon",
    family = "rose-pine",
    bg = "dark",
    p = {
      base = "#232136", mantle = "#2a273f", crust = "#1d1b2c",
      surface0 = "#393552", surface1 = "#44415a", surface2 = "#56526e",
      overlay0 = "#6e6a86", overlay1 = "#908caa", text = "#e0def4",
      blue = "#3e8fb0", green = "#9ccfd8", magenta = "#c4a7e7",
      orange = "#ea9a97", yellow = "#f6c177", teal = "#9ccfd8",
      cyan = "#9ccfd8", red = "#eb6f92",
    },
  },
  {
    id = "rose-pine-dawn",
    label = "Rosé Pine · Dawn",
    family = "rose-pine",
    bg = "light",
    p = {
      base = "#faf4ed", mantle = "#fffaf3", crust = "#f2e9e1",
      surface0 = "#f2e9e1", surface1 = "#dfdad9", surface2 = "#cecacd",
      overlay0 = "#9893a5", overlay1 = "#797593", text = "#575279",
      blue = "#286983", green = "#56949f", magenta = "#907aa9",
      orange = "#d7827e", yellow = "#ea9d34", teal = "#56949f",
      cyan = "#56949f", red = "#b4637a",
    },
  },
  -- Nightfox
  {
    id = "nightfox",
    label = "Nightfox · Nightfox",
    family = "nightfox",
    bg = "dark",
    p = {
      base = "#192330", mantle = "#131a24", crust = "#0f151d",
      surface0 = "#212e3f", surface1 = "#29394f", surface2 = "#39506d",
      overlay0 = "#738091", overlay1 = "#aeafb0", text = "#cdcecf",
      blue = "#719cd6", green = "#81b29a", magenta = "#9d79d6",
      orange = "#f4a261", yellow = "#dbc074", teal = "#63cdcf",
      cyan = "#63cdcf", red = "#c94f6d",
    },
  },
  {
    id = "carbonfox",
    label = "Nightfox · Carbonfox",
    family = "nightfox",
    bg = "dark",
    p = {
      base = "#161616", mantle = "#0c0c0c", crust = "#080808",
      surface0 = "#252525", surface1 = "#353535", surface2 = "#484848",
      overlay0 = "#6e6f70", overlay1 = "#b6b8bb", text = "#f2f4f8",
      blue = "#78a9ff", green = "#25be6a", magenta = "#be95ff",
      orange = "#3ddbd9", yellow = "#08bdba", teal = "#33b1ff",
      cyan = "#33b1ff", red = "#ee5396",
    },
  },
  {
    id = "nordfox",
    label = "Nightfox · Nordfox",
    family = "nightfox",
    bg = "dark",
    p = {
      base = "#2e3440", mantle = "#232831", crust = "#1e222a",
      surface0 = "#39404f", surface1 = "#444c5e", surface2 = "#5a657d",
      overlay0 = "#60728a", overlay1 = "#abb1bb", text = "#cdcecf",
      blue = "#81a1c1", green = "#a3be8c", magenta = "#b48ead",
      orange = "#c9826b", yellow = "#ebcb8b", teal = "#88c0d0",
      cyan = "#88c0d0", red = "#bf616a",
    },
  },
  {
    id = "duskfox",
    label = "Nightfox · Duskfox",
    family = "nightfox",
    bg = "dark",
    p = {
      base = "#232136", mantle = "#191726", crust = "#14121f",
      surface0 = "#2d2a45", surface1 = "#373354", surface2 = "#47407d",
      overlay0 = "#817c9c", overlay1 = "#cdcbe0", text = "#e0def4",
      blue = "#569fba", green = "#a3be8c", magenta = "#c4a7e7",
      orange = "#ea9a97", yellow = "#f6c177", teal = "#9ccfd8",
      cyan = "#9ccfd8", red = "#eb6f92",
    },
  },
  {
    id = "dayfox",
    label = "Nightfox · Dayfox",
    family = "nightfox",
    bg = "light",
    p = {
      base = "#f6f2ee", mantle = "#e4dcd4", crust = "#dbd1dd",
      surface0 = "#e7d2be", surface1 = "#d3c7bb", surface2 = "#b7a99a",
      overlay0 = "#837a72", overlay1 = "#64616d", text = "#3d2b5a",
      blue = "#2848a9", green = "#396847", magenta = "#6e33ce",
      orange = "#955f61", yellow = "#ac5402", teal = "#287980",
      cyan = "#287980", red = "#a5222f",
    },
  },
}

local preset_by_id = {}
for _, item in ipairs(presets) do
  preset_by_id[item.id] = item
end

local function hex_to_rgb(hex)
  hex = hex:gsub("#", "")
  return tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
end

local function mix(fg, bg, alpha)
  local fr, fg_, fb = hex_to_rgb(fg)
  local br, bg_, bb = hex_to_rgb(bg)
  local function blend(a, b)
    return math.floor(math.min(255, math.max(0, alpha * a + (1 - alpha) * b)) + 0.5)
  end
  return ("#%02x%02x%02x"):format(blend(fr, br), blend(fg_, bg_), blend(fb, bb))
end

local function state_path()
  return vim.fs.joinpath(vim.fn.stdpath("state"), "editor-theme.json")
end

local function load_saved_theme()
  local fd = vim.uv.fs_open(state_path(), "r", 438)
  if not fd then
    return DEFAULT_THEME
  end
  local stat = vim.uv.fs_fstat(fd)
  local raw = stat and stat.size > 0 and vim.uv.fs_read(fd, stat.size, 0) or nil
  vim.uv.fs_close(fd)
  if not raw then
    return DEFAULT_THEME
  end
  local ok, decoded = pcall(vim.json.decode, raw)
  if ok and type(decoded) == "table" and type(decoded.theme) == "string" and preset_by_id[decoded.theme] then
    return decoded.theme
  end
  return DEFAULT_THEME
end

local function save_theme(id)
  local path = state_path()
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  local fd = vim.uv.fs_open(path, "w", 438)
  if fd then
    vim.uv.fs_write(fd, vim.json.encode({ theme = id }))
    vim.uv.fs_close(fd)
  end
end

local function ensure_family(family)
  if configured_families[family] then
    return
  end
  configured_families[family] = true
  if family == "tokyonight" then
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
    })
  elseif family == "catppuccin" then
    require("catppuccin").setup({
      flavour = "mocha",
      transparent_background = false,
      term_colors = true,
      styles = { comments = { "italic" }, keywords = { "italic" } },
      integrations = {
        blink_cmp = true,
        gitsigns = true,
        mason = true,
        noice = true,
        treesitter = true,
        treesitter_context = true,
        which_key = true,
      },
    })
  elseif family == "kanagawa" then
    require("kanagawa").setup({
      compile = false,
      undercurl = true,
      commentStyle = { italic = true },
      keywordStyle = { italic = true },
      terminalColors = true,
    })
  elseif family == "rose-pine" then
    require("rose-pine").setup({
      styles = { bold = true, italic = true, transparency = false },
    })
  elseif family == "nightfox" then
    require("nightfox").setup({
      options = {
        terminal_colors = true,
        styles = { comments = "italic", keywords = "italic" },
      },
    })
  end
end

local function apply_background()
  for name, original in pairs(background_hls) do
    local highlight = vim.deepcopy(original)
    if transparent then
      highlight.bg = nil
      highlight.ctermbg = nil
    end
    api.nvim_set_hl(0, name, highlight)
  end
end

local function apply_custom_highlights(preset)
  local c = preset.p
  local is_light = preset.bg == "light"
  local base = c.base
  local mantle = c.mantle
  local crust = c.crust
  local surface0 = c.surface0
  local surface1 = c.surface1
  local surface2 = c.surface2
  local overlay0 = c.overlay0
  local overlay1 = c.overlay1
  local text = c.text
  local popup = is_light and mix(mantle, base, 0.72) or mix(surface0, base, 0.42)
  local inactive_bg = mix(mantle, base, 0.48)
  local pill_fg = is_light and base or crust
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
    IncSearch = { fg = pill_fg, bg = c.blue, bold = true },
    CurSearch = { fg = pill_fg, bg = c.orange, bold = true },
    MatchParen = { fg = c.orange, bg = mix(c.orange, base, 0.16), bold = true },
    EditorYank = { bg = mix(c.blue, base, 0.34) },
    FlashMatch = { fg = text, bg = mix(c.blue, surface0, 0.45) },
    FlashCurrent = { fg = pill_fg, bg = c.orange, bold = true },
    FlashLabel = { fg = pill_fg, bg = c.red, bold = true },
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
    EditorStatusRecording = { fg = pill_fg, bg = c.red, bold = true },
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
    EditorTreeHintKeyActive = { fg = pill_fg, bg = c.orange, bold = true },
    EditorTreeHintKeyAccent = { fg = pill_fg, bg = c.magenta, bold = true },
    EditorTreeHintDesc = { fg = overlay1, bg = mantle },
    EditorTreeHintDescActive = { fg = c.orange, bg = mantle },
  }

  for state_name, color in pairs({
    Staged = c.green,
    Worktree = c.yellow,
    Untracked = c.teal,
    Conflict = c.red,
  }) do
    custom["EditorGit" .. state_name] = { fg = color }
    custom["EditorGitStatus" .. state_name] = { fg = color, bg = surface0 }
    custom["EditorGitWinbar" .. state_name] = { fg = color, bg = base }
  end

  for style, color in pairs(accents) do
    local tone = c[color]
    local line = mix(tone, base, is_light and 0.10 or 0.075)
    custom["EditorMode" .. style] = { fg = pill_fg, bg = tone, bold = true }
    custom["EditorModeEdge" .. style] = { fg = tone, bg = surface0 }
    custom["EditorModePillEdge" .. style] = { fg = tone, bg = mantle }
    custom["EditorRuler" .. style] = { fg = tone, bg = surface0, bold = true }
    custom["EditorLine" .. style] = { bg = line }
    custom["EditorLineNumber" .. style] = { fg = tone, bold = true }
  end

  for group, spec in pairs(custom) do
    api.nvim_set_hl(0, group, spec)
  end

  for _, name in ipairs({
    "Normal", "NormalNC", "SignColumn", "FoldColumn", "EditorTerminal",
    "EditorWinbar", "EditorWinbarMark", "EditorWinbarSep", "EditorWinbarFile", "EditorWinbarModified",
    "EditorWinbarSymbolIcon", "EditorWinbarSymbol", "EditorWinbarPin",
    "EditorWinbarNC", "EditorWinbarFileNC", "EditorWinbarSepNC", "EditorWinbarModifiedNC",
    "EditorGitWinbarStaged", "EditorGitWinbarWorktree", "EditorGitWinbarUntracked", "EditorGitWinbarConflict",
  }) do
    background_hls[name] = api.nvim_get_hl(0, { name = name })
  end
  apply_background()
end

function M.palette()
  return current_palette
end

function M.current()
  return current_id
end

function M.list()
  return presets
end

function M.set_mode(style)
  api.nvim_set_hl(0, "CursorLine", { link = "EditorLine" .. style })
  api.nvim_set_hl(0, "CursorLineNr", { link = "EditorLineNumber" .. style })
end

function M.toggle_transparency()
  transparent = not transparent
  apply_background()
end

function M.apply(id, persist)
  local preset = preset_by_id[id]
  if not preset then
    vim.notify("Unknown theme: " .. tostring(id), vim.log.levels.WARN)
    return false
  end
  ensure_family(preset.family)
  vim.o.background = preset.bg
  current_id = preset.id
  vim.cmd.colorscheme(preset.id)
  if persist then
    save_theme(preset.id)
  end
  return true
end

-- Interactive live-preview theme picker with real color swatches
local picker = {
  win = nil,
  buf = nil,
  filter = "all", -- "all" | "dark" | "light"
  items = {},
  origin_id = nil,
  committed = false,
}

local function define_swatch_hls()
  for idx, item in ipairs(presets) do
    local p = item.p
    local keys = { "blue", "green", "magenta", "orange", "yellow", "red" }
    for k_idx, key in ipairs(keys) do
      api.nvim_set_hl(0, ("EditorThemeSwatch_%d_%d"):format(idx, k_idx), { fg = p[key] })
    end
  end
end

local function picker_open()
  return picker.win ~= nil and picker.win:valid() and picker.buf ~= nil and api.nvim_buf_is_valid(picker.buf)
end

local function filtered_presets()
  local list = {}
  for idx, item in ipairs(presets) do
    if picker.filter == "all" or item.bg == picker.filter then
      list[#list + 1] = { idx = idx, preset = item }
    end
  end
  return list
end

local function render_picker()
  if not picker_open() then
    return
  end
  define_swatch_hls()
  picker.items = filtered_presets()

  local buf = picker.buf
  local lines = {}
  local hl_specs = {}
  local right_marks = {}
  local filter_label = picker.filter == "all" and ("All (%d)"):format(#presets)
    or (picker.filter == "dark" and ("Dark (%d)"):format(#picker.items) or ("Light (%d)"):format(#picker.items))
  local active_label = (preset_by_id[picker.origin_id] or presets[1]).label

  -- Header row 1 & divider row 2
  lines[1] = "   " .. filter_label
  hl_specs[#hl_specs + 1] = { 0, 0, #lines[1], "EditorPackHeader" }
  right_marks[1] = { { active_label .. "  ", "EditorPackMuted" } }
  local w = math.max(20, api.nvim_win_get_width(picker.win.win) - 4)
  lines[2] = "  " .. string.rep("─", w)
  hl_specs[#hl_specs + 1] = { 1, 0, #lines[2], "EditorPackDivider" }

  for i, entry in ipairs(picker.items) do
    local row = i + 2
    local item = entry.preset
    local is_saved = item.id == picker.origin_id
    local is_preview = item.id == current_id
    local chunks = {}

    local function push(text, group)
      local col = #table.concat(chunks)
      chunks[#chunks + 1] = text
      if group then
        hl_specs[#hl_specs + 1] = { row - 1, col, col + #text, group }
      end
    end

    push("  ", nil)
    push(is_saved and "● " or (is_preview and "▸ " or "  "), is_saved and "EditorPackActive" or "EditorPackSelected")
    push(item.bg == "dark" and "󰖔 " or "󰖨 ", item.bg == "dark" and "EditorPackRev" or "EditorPackSelected")
    push(item.label, is_preview and "EditorPackSelected" or "EditorPackName")
    lines[row] = table.concat(chunks)

    local virt = {}
    for k_idx = 1, 6 do
      virt[#virt + 1] = { "● ", ("EditorThemeSwatch_%d_%d"):format(entry.idx, k_idx) }
    end
    virt[#virt + 1] = { " ", nil }
    right_marks[row] = virt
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

function M.pick()
  if picker_open() then
    api.nvim_set_current_win(picker.win.win)
    return
  end

  picker.origin_id = current_id
  picker.committed = false
  picker.filter = "all"

  local width = math.min(68, math.max(54, math.floor(vim.o.columns * 0.72)))
  local height = math.min(23, math.max(12, math.floor(vim.o.lines * 0.74)))

  local footer = width >= 60 and {
    { " ", "EditorConfirmTitle" },
    { " j/k ", "EditorPackKey" }, { " Preview  ", "EditorConfirmTitle" },
    { " CR ", "EditorPackKey" }, { " Apply  ", "EditorConfirmTitle" },
    { " f ", "EditorPackKey" }, { " Filter  ", "EditorConfirmTitle" },
    { " q ", "EditorPackKey" }, { " Cancel ", "EditorConfirmTitle" },
  } or {
    { " ", "EditorConfirmTitle" },
    { " j/k ", "EditorPackKey" }, { " Prev  ", "EditorConfirmTitle" },
    { " CR ", "EditorPackKey" }, { " Apply  ", "EditorConfirmTitle" },
    { " f ", "EditorPackKey" }, { " Flt  ", "EditorConfirmTitle" },
    { " q ", "EditorPackKey" }, { " Quit ", "EditorConfirmTitle" },
  }

  picker.win = Snacks.win({
    title = "  Themes ",
    title_pos = "left",
    footer = footer,
    footer_pos = "center",
    border = "rounded",
    width = width,
    height = height,
    backdrop = 35,
    bo = {
      buftype = "nofile",
      bufhidden = "wipe",
      swapfile = false,
      modifiable = false,
      filetype = "editor_theme",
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
      local revert_to = (not picker.committed) and picker.origin_id or nil
      picker.win = nil
      picker.buf = nil
      if revert_to and revert_to ~= current_id then
        vim.schedule(function()
          M.apply(revert_to, false)
        end)
      end
    end,
  })
  picker.buf = picker.win.buf

  local function close_picker()
    if picker.win and picker.win:valid() then
      picker.win:close()
    end
  end

  local function clamp_and_preview()
    if not picker_open() or #picker.items == 0 then
      return
    end
    local row = api.nvim_win_get_cursor(picker.win.win)[1]
    local min_row, max_row = 3, #picker.items + 2
    if row < min_row then
      row = min_row
      api.nvim_win_set_cursor(picker.win.win, { row, 0 })
    elseif row > max_row then
      row = max_row
      api.nvim_win_set_cursor(picker.win.win, { row, 0 })
    end
    local entry = picker.items[row - 2]
    if entry and entry.preset.id ~= current_id then
      local target_id = entry.preset.id
      vim.schedule(function()
        if picker_open() and target_id ~= current_id then
          M.apply(target_id, false)
          render_picker()
        end
      end)
    end
  end

  local function map(lhs, rhs, desc)
    vim.keymap.set("n", lhs, rhs, { buffer = picker.buf, silent = true, nowait = true, desc = desc })
  end

  map("q", close_picker, "Cancel theme selection")
  map("<Esc>", close_picker, "Cancel theme selection")
  map("<CR>", function()
    local row = api.nvim_win_get_cursor(picker.win.win)[1]
    local entry = picker.items[row - 2]
    if entry then
      picker.committed = true
      M.apply(entry.preset.id, true)
      close_picker()
      vim.notify("Theme set to " .. entry.preset.label, vim.log.levels.INFO)
    end
  end, "Apply and save theme")

  map("f", function()
    picker.filter = picker.filter == "all" and "dark" or (picker.filter == "dark" and "light" or "all")
    render_picker()
    if #picker.items > 0 then
      api.nvim_win_set_cursor(picker.win.win, { 3, 0 })
      clamp_and_preview()
    end
  end, "Cycle theme filter (All/Dark/Light)")

  api.nvim_create_autocmd("CursorMoved", {
    buffer = picker.buf,
    callback = clamp_and_preview,
  })

  render_picker()
  local start_row = 3
  for i, entry in ipairs(picker.items) do
    if entry.preset.id == picker.origin_id then
      start_row = i + 2
      break
    end
  end
  if #picker.items > 0 then
    api.nvim_win_set_cursor(picker.win.win, { start_row, 0 })
  end
end

function M.setup()
  local group = api.nvim_create_augroup("EditorTheme", { clear = true })
  api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function(ev)
      local preset = preset_by_id[ev.match] or preset_by_id[current_id] or presets[1]
      apply_custom_highlights(preset)
    end,
  })

  api.nvim_create_user_command("EditorTheme", function(opts)
    local arg = vim.trim(opts.args or "")
    if arg == "" then
      M.pick()
      return
    end
    if M.apply(arg, true) then
      local p = preset_by_id[arg]
      vim.notify("Theme set to " .. (p and p.label or arg), vim.log.levels.INFO)
    end
  end, {
    nargs = "?",
    desc = "Switch editor colorscheme with live preview",
    complete = function(arg_lead)
      local matches = {}
      for _, item in ipairs(presets) do
        if arg_lead == "" or vim.startswith(item.id:lower(), arg_lead:lower()) then
          matches[#matches + 1] = item.id
        end
      end
      return matches
    end,
  })

  vim.keymap.set("n", "<leader>uC", M.pick, { desc = "Switch colorscheme (live preview)" })

  M.apply(load_saved_theme(), false)
end

return M
