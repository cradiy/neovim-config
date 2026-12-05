local M = {}

function M.setup()
  local tree = require("editor.tree")
  require("yazi").setup({
    open_for_directories = false,
    clipboard_register = "+",
    yazi_floating_window_border = "rounded",
    keymaps = { replace_in_directory = false },
    integrations = {
      grep_in_directory = "snacks.picker",
      grep_in_selected_files = "snacks.picker",
    },
    open_file_function = function(path)
      tree.focus_editor()
      require("yazi.openers").open_file(path)
    end,
    hooks = {
      before_opening_window = function(window)
        window.title = " 󰇥 Yazi "
        window.title_pos = "center"
      end,
      yazi_closed_successfully = function()
        vim.schedule(tree.refresh)
      end,
    },
  })

  vim.keymap.set({ "n", "v" }, "<leader>-", function()
    tree.focus_editor()
    vim.cmd.Yazi()
  end, { desc = "Open Yazi at the current file" })
  vim.keymap.set("n", "<leader>cw", "<Cmd>Yazi cwd<CR>", { desc = "Open Yazi in the working directory" })
  vim.keymap.set("n", "<C-Up>", "<Cmd>Yazi toggle<CR>", { desc = "Resume Yazi at the last location" })
end

return M
