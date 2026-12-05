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
end

return M
