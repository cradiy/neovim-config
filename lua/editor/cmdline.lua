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
    presets = { bottom_search = true },
    messages = { view = "mini", view_search = "virtualtext" },
    notify = { enabled = false },
    lsp = {
      progress = { enabled = false },
      hover = { enabled = false },
      signature = { enabled = false },
      message = { enabled = false },
    },
    views = {
      cmdline_popup = {
        position = { row = 2, col = "50%" },
        size = { width = "54%", height = "auto" },
      },
      cmdline_popupmenu = {
        position = { row = 4, col = "31%" },
        size = { width = "24%", max_height = 10 },
        border = { style = "none", padding = { 0, 1 } },
      },
    },
  })
end

return M
