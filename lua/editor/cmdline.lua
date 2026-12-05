local M = {}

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
    cmdline = { format = { cmdline = { icon = "❯", title = " Cmdline " } } },
    presets = { bottom_search = true, long_message_to_split = true, lsp_doc_border = true },
    messages = { view = "mini", view_search = "virtualtext" },
    notify = { enabled = false },
    lsp = {
      progress = { enabled = true },
      hover = {
        enabled = true,
        silent = true,
      },
      signature = {
        enabled = true,
      },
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
        size = { max_height = 14, max_width = 88 },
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
end

return M
