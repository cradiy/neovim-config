local M = {}

local function sanitize_lsp_markdown(text)
  if type(text) ~= "string" or text == "" then
    return text
  end
  local lines = vim.split(text:gsub("\r", ""), "\n", { plain = true })
  local is_rust_hover = false
  for _, raw in ipairs(lines) do
    if raw:find("^%s*```%s*rust") then
      is_rust_hover = true
      break
    end
  end
  local out = {}
  local in_code = false
  local in_rust_doctest = false
  for _, line in ipairs(lines) do
    local fence = line:match("^%s*```(.*)$")
    if fence then
      if not in_code then
        in_code = true
        local lang = vim.trim(fence)
        if lang == "" and is_rust_hover then
          line = "```rust"
          in_rust_doctest = true
        else
          in_rust_doctest = lang == "rust" or lang == "rust,no_run" or lang == "rust,ignore"
        end
      else
        in_code = false
        in_rust_doctest = false
      end
      out[#out + 1] = line
    elseif in_code then
      if not (in_rust_doctest and (line:match("^%s*#%s") or line:match("^%s*#$"))) then
        out[#out + 1] = line
      end
    elseif line:find("^%s*%[[^%]]+%]:%s*https?://%S+%s*$") then
      -- Drop reference-style badge/link definitions in hover popups.
    else
      local cleaned = line
      cleaned = cleaned:gsub("<[bB][rR]%s*/?>", "")
      cleaned = cleaned:gsub("%[!%[([^%]]+)%]%b()%]%b()", "`%1`")
      cleaned = cleaned:gsub("%[!%[([^%]]+)%]%]%b()", "`%1`")
      cleaned = cleaned:gsub("!%[([^%]]*)%]%b()", "%1")
      cleaned = cleaned:gsub("%[([^%]]+)%]%b()", "%1")
      cleaned = cleaned:gsub("%[([^%]]+)%]%[[^%]]*%]", "%1")
      out[#out + 1] = cleaned
    end
  end
  return table.concat(out, "\n")
end

local function patch_noice_markdown()
  local md = require("noice.text.markdown")
  if md._editor_sanitized then
    return
  end
  local orig_parse = md.parse
  md.parse = function(text, opts)
    return orig_parse(sanitize_lsp_markdown(text), opts)
  end
  md._editor_sanitized = true
end

function M.setup()
  vim.keymap.set("n", "<Esc>", "<Cmd>nohlsearch<CR><Esc>", { desc = "Clear search highlight" })
  vim.opt.wildoptions:append("pum")
  vim.o.wildmode = "noselect:lastused,full"
  vim.keymap.set("c", "<C-j>", function()
    return vim.fn.getcmdtype() == ":" and "<C-n>" or "<C-j>"
  end, { expr = true, desc = "Next command completion" })
  vim.keymap.set("c", "<C-k>", function()
    return vim.fn.getcmdtype() == ":" and "<C-p>" or "<C-k>"
  end, { expr = true, desc = "Previous command completion" })
  vim.api.nvim_create_autocmd("CmdlineChanged", {
    group = vim.api.nvim_create_augroup("EditorCmdlineCompletion", { clear = true }),
    pattern = ":",
    callback = function()
      if vim.fn.getcmdline() ~= "" then
        vim.fn.wildtrigger()
      end
    end,
  })

  require("noice").setup({
    cmdline = {
      format = {
        cmdline = { pattern = "^:", icon = "❯", title = " Cmdline ", lang = "vim" },
        search_down = { kind = "search", pattern = "^/", icon = " ", title = " Search ", lang = "regex" },
        search_up = { kind = "search", pattern = "^%?", icon = " ", title = " Search Up ", lang = "regex" },
        filter = { pattern = "^:%s*!", icon = "", title = " Shell ", lang = "bash" },
        lua = { pattern = { "^:%s*lua%s+", "^:%s*lua%s*=%s*", "^:%s*=%s*" }, icon = "", title = " Lua ", lang = "lua" },
        help = { pattern = "^:%s*he?l?p?%s+", icon = "󰋖", title = " Help " },
      },
    },
    presets = { bottom_search = false, long_message_to_split = true, lsp_doc_border = true },
    messages = { view = "mini", view_search = "virtualtext" },
    notify = { enabled = false },
    lsp = {
      progress = { enabled = true },
      hover = {
        enabled = true,
        silent = true,
      },
      signature = { enabled = true },
      message = { enabled = true },
    },
    routes = {
      {
        filter = {
          event = "lsp",
          kind = "progress",
          cond = function(message)
            local progress = message.opts.progress
            return progress and progress.client == "basedpyright" and progress.kind == "end"
          end,
        },
        opts = { skip = true },
      },
    },
    views = {
      hover = {
        border = { style = "rounded", padding = { 0, 1 } },
        position = { row = 2, col = 2 },
        size = { max_height = 18, max_width = 88 },
        win_options = {
          conceallevel = 3,
          concealcursor = "n",
        },
      },
      mini = {
        position = { row = -2, col = "100%" },
        border = { style = "rounded", padding = { 0, 1 } },
        win_options = {
          winblend = 0,
          winhighlight = {
            Normal = "NoiceMini",
            FloatBorder = "NoiceMiniBorder",
          },
        },
      },
      cmdline_popup = {
        position = { row = 2, col = "50%" },
        size = { width = "54%", height = "auto" },
      },
      cmdline_popupmenu = {
        relative = "editor",
        position = { row = 5, col = "50%" },
        size = { width = "54%", max_height = 10 },
        border = { style = "rounded", padding = { 0, 1 } },
        win_options = {
          winhighlight = {
            Normal = "NoicePopupmenu",
            FloatBorder = "NoicePopupmenuBorder",
            CursorLine = "NoicePopupmenuSelected",
          },
        },
      },
    },
  })

  vim.keymap.set({ "i", "n", "s" }, "<C-f>", function()
    if not require("noice.lsp").scroll(4) then
      return "<C-f>"
    end
  end, { silent = true, expr = true, desc = "Scroll LSP doc forward" })
  vim.keymap.set({ "i", "n", "s" }, "<C-b>", function()
    if not require("noice.lsp").scroll(-4) then
      return "<C-b>"
    end
  end, { silent = true, expr = true, desc = "Scroll LSP doc backward" })

  patch_noice_markdown()
end

return M
