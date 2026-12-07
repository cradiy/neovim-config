local M = {}

local MAX_FILE_BYTES = 1024 * 1024

local ensure_installed = {
  "bash",
  "css",
  "fish",
  "html",
  "javascript",
  "jsx",
  "json",
  "lua",
  "luadoc",
  "markdown",
  "markdown_inline",
  "nu",
  "python",
  "query",
  "regex",
  "rust",
  "toml",
  "tsx",
  "typescript",
  "vim",
  "vimdoc",
  "wgsl",
  "yaml",
  "zsh",
}

local ignored_filetypes = {
  editor_tree = true,
  editor_pack = true,
  editor_pack_detail = true,
  editor_pins = true,
  editor_health = true,
  editor_theme = true,
  ["nvim-pack"] = true,
  DiffviewFiles = true,
  DiffviewFileHistory = true,
  snacks_dashboard = true,
  snacks_notif = true,
  snacks_notif_history = true,
  snacks_input = true,
  snacks_win = true,
  noice = true,
  which_key = true,
  yazi = true,
  image = true,
  qf = true,
  help = false,
}

local installing = {}
local failed = {}
local available_cache

local function is_large_buffer(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" then
    return false
  end
  local stat = vim.uv.fs_stat(name)
  return stat ~= nil and stat.size > MAX_FILE_BYTES
end

local function is_ignored_filetype(ft)
  if not ft or ft == "" then
    return true
  end
  if ignored_filetypes[ft] then
    return true
  end
  return ft:match("^snacks_picker_") ~= nil
end

local function resolve_lang(ft)
  if is_ignored_filetype(ft) then
    return nil
  end
  return vim.treesitter.language.get_lang(ft) or ft
end

local function get_available(ts)
  if not available_cache then
    available_cache = {}
    for _, lang in ipairs(ts.get_available()) do
      available_cache[lang] = true
    end
  end
  return available_cache
end

local function attach(buf, lang)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return false
  end
  if is_large_buffer(buf) then
    return false
  end
  if not pcall(vim.treesitter.language.add, lang) then
    return false
  end
  local ok = pcall(vim.treesitter.start, buf, lang)
  if not ok then
    return false
  end
  vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative == "" then
      vim.wo[win][0].foldmethod = "expr"
      vim.wo[win][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
    end
  end
  return true
end

local function attach_open_buffers(target_lang)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "" then
      local lang = resolve_lang(vim.bo[buf].filetype)
      if lang and (not target_lang or lang == target_lang) then
        attach(buf, lang)
      end
    end
  end
end

local function ensure_for_buffer(ts, buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return
  end
  local lang = resolve_lang(vim.bo[buf].filetype)
  if not lang then
    return
  end
  if attach(buf, lang) then
    return
  end
  if installing[lang] or failed[lang] or not get_available(ts)[lang] then
    return
  end

  installing[lang] = true
  vim.notify(("Installing Treesitter parser: %s…"):format(lang), vim.log.levels.INFO, { title = "Treesitter" })
  local ok, task = pcall(ts.install, { lang })
  if not ok or not task or not task.await then
    installing[lang] = nil
    failed[lang] = true
    return
  end
  task:await(vim.schedule_wrap(function(err, success)
    installing[lang] = nil
    if not err and success and pcall(vim.treesitter.language.add, lang) then
      attach_open_buffers(lang)
      vim.notify(("Treesitter parser ready: %s"):format(lang), vim.log.levels.INFO, { title = "Treesitter" })
    else
      failed[lang] = true
      vim.notify(("Failed to install Treesitter parser: %s"):format(lang), vim.log.levels.WARN, { title = "Treesitter" })
    end
  end))
end

function M.foldtext()
  local buf = vim.api.nvim_get_current_buf()
  local lnum = vim.v.foldstart - 1
  local count = vim.v.foldend - vim.v.foldstart + 1
  local raw = vim.api.nvim_buf_get_lines(buf, lnum, lnum + 1, false)[1] or ""
  local tab_spaces = string.rep(" ", vim.bo[buf].tabstop)
  local chunks = {}

  if vim.treesitter.highlighter.active[buf] and #raw > 0 then
    local col = 0
    local current_hl
    local current_buf = {}
    local function flush()
      if #current_buf > 0 then
        chunks[#chunks + 1] = { table.concat(current_buf), current_hl or "Folded" }
        current_buf = {}
      end
    end
    while col < #raw do
      local ch = raw:sub(col + 1, col + 1)
      local char_len = 1
      local byte = ch:byte()
      if byte >= 240 then
        char_len = 4
      elseif byte >= 224 then
        char_len = 3
      elseif byte >= 192 then
        char_len = 2
      end
      local token = raw:sub(col + 1, col + char_len)
      local display = token == "\t" and tab_spaces or token
      local caps = vim.treesitter.get_captures_at_pos(buf, lnum, col)
      local cap = caps and caps[#caps]
      local hl = cap and ("@" .. cap.capture .. "." .. cap.lang) or "Folded"
      if hl ~= current_hl then
        flush()
        current_hl = hl
      end
      current_buf[#current_buf + 1] = display
      col = col + char_len
    end
    flush()
  else
    chunks[#chunks + 1] = { raw:gsub("\t", tab_spaces), "Folded" }
  end

  chunks[#chunks + 1] = { "  ", "Folded" }
  chunks[#chunks + 1] = { (" 󰁂 %d lines "):format(count), "EditorFoldBadge" }
  return chunks
end

function M.setup()
  local ts = require("nvim-treesitter")
  ts.setup({
    install_dir = vim.fn.stdpath("data") .. "/site",
  })

  vim.treesitter.language.register("bash", { "sh" })
  vim.treesitter.language.register("jsx", { "javascriptreact" })
  vim.treesitter.language.register("tsx", { "typescriptreact" })

  local installed = {}
  for _, lang in ipairs(ts.get_installed("parsers")) do
    installed[lang] = true
  end

  local missing = {}
  for _, lang in ipairs(ensure_installed) do
    if not installed[lang] then
      missing[#missing + 1] = lang
      installing[lang] = true
    end
  end
  if #missing > 0 then
    local ok, task = pcall(ts.install, missing)
    if ok and task and task.await then
      task:await(vim.schedule_wrap(function()
        for _, lang in ipairs(missing) do
          installing[lang] = nil
        end
        attach_open_buffers()
      end))
    else
      for _, lang in ipairs(missing) do
        installing[lang] = nil
      end
    end
  end

  local group = vim.api.nvim_create_augroup("EditorTreesitter", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "*",
    callback = function(args)
      ensure_for_buffer(ts, args.buf)
    end,
  })
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    callback = function(args)
      local win = vim.api.nvim_get_current_win()
      if vim.treesitter.highlighter.active[args.buf]
        and vim.api.nvim_win_is_valid(win)
        and vim.api.nvim_win_get_config(win).relative == ""
      then
        vim.wo[win][0].foldmethod = "expr"
        vim.wo[win][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
      end
    end,
  })

  -- Attach to any buffers already loaded before setup completed.
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "" then
      ensure_for_buffer(ts, buf)
    end
  end

  vim.o.foldtext = "v:lua.require'editor.treesitter'.foldtext()"

  local context = require("treesitter-context")
  context.setup({
    enable = true,
    max_lines = 3,
    min_window_height = 18,
    multiline_threshold = 1,
    trim_scope = "outer",
    mode = "cursor",
  })
  Snacks.toggle({
    name = "Sticky Context",
    get = function()
      return context.enabled()
    end,
    set = function(state)
      if state then
        context.enable()
      else
        context.disable()
      end
    end,
  }):map("<leader>uc")

  require("rainbow-delimiters.setup").setup({
    highlight = {
      "RainbowDelimiterBlue",
      "RainbowDelimiterCyan",
      "RainbowDelimiterViolet",
      "RainbowDelimiterOrange",
      "RainbowDelimiterGreen",
      "RainbowDelimiterYellow",
    },
    blacklist = { "markdown", "markdown_inline", "html", "xml", "svg" },
    condition = function(bufnr)
      return vim.bo[bufnr].buftype == "" and not is_large_buffer(bufnr)
    end,
  })

  local textobjects_ready = false
  local function ensure_textobjects()
    if textobjects_ready then
      return
    end
    textobjects_ready = true
    require("nvim-treesitter-textobjects").setup({
      select = {
        lookahead = true,
        selection_modes = {
          ["@parameter.outer"] = "v",
          ["@function.outer"] = "V",
          ["@class.outer"] = "V",
        },
        include_surrounding_whitespace = false,
      },
      move = {
        set_jumps = true,
      },
    })
  end

  local function select_obj(query)
    return function()
      ensure_textobjects()
      require("nvim-treesitter-textobjects.select").select_textobject(query, "textobjects")
    end
  end

  local function move_obj(fn_name, query)
    return function()
      ensure_textobjects()
      require("nvim-treesitter-textobjects.move")[fn_name](query, "textobjects")
    end
  end

  local map = vim.keymap.set
  for lhs, spec in pairs({
    ["af"] = { "@function.outer", "Select outer function" },
    ["if"] = { "@function.inner", "Select inner function" },
    ["ac"] = { "@class.outer", "Select outer class/struct" },
    ["ic"] = { "@class.inner", "Select inner class/struct" },
    ["aa"] = { "@parameter.outer", "Select outer parameter" },
    ["ia"] = { "@parameter.inner", "Select inner parameter" },
    ["al"] = { "@loop.outer", "Select outer loop" },
    ["il"] = { "@loop.inner", "Select inner loop" },
    ["ai"] = { "@conditional.outer", "Select outer conditional" },
    ["ii"] = { "@conditional.inner", "Select inner conditional" },
  }) do
    map({ "x", "o" }, lhs, select_obj(spec[1]), { desc = spec[2] })
  end

  map({ "n", "x", "o" }, "]f", move_obj("goto_next_start", "@function.outer"), { desc = "Next function start" })
  map({ "n", "x", "o" }, "[f", move_obj("goto_previous_start", "@function.outer"), { desc = "Previous function start" })
  map({ "n", "x", "o" }, "]F", move_obj("goto_next_end", "@function.outer"), { desc = "Next function end" })
  map({ "n", "x", "o" }, "[F", move_obj("goto_previous_end", "@function.outer"), { desc = "Previous function end" })
  map({ "n", "x", "o" }, "]k", move_obj("goto_next_start", "@class.outer"), { desc = "Next class/struct" })
  map({ "n", "x", "o" }, "[k", move_obj("goto_previous_start", "@class.outer"), { desc = "Previous class/struct" })
  map({ "n", "x", "o" }, "]a", move_obj("goto_next_start", "@parameter.inner"), { desc = "Next parameter" })
  map({ "n", "x", "o" }, "[a", move_obj("goto_previous_start", "@parameter.inner"), { desc = "Previous parameter" })

  map("n", "<leader>c>", function()
    ensure_textobjects()
    require("nvim-treesitter-textobjects.swap").swap_next("@parameter.inner")
  end, { desc = "Swap parameter with next" })
  map("n", "<leader>c<", function()
    ensure_textobjects()
    require("nvim-treesitter-textobjects.swap").swap_previous("@parameter.inner")
  end, { desc = "Swap parameter with previous" })
end

return M
