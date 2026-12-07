local M = {}

function M.setup()
  local project = require("editor.project")
  local tree = require("editor.tree")
  local configured = false
  local function yazi_title()
    return " 󰇥 Yazi · " .. vim.fn.fnamemodify(project.root(), ":~") .. " "
  end
  local function ensure_yazi()
    if configured then
      return
    end
    configured = true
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
          window.title = yazi_title()
          window.title_pos = "center"
        end,
        yazi_opened = function(_, yazi_buffer_id)
          for _, win in ipairs(vim.fn.win_findbuf(yazi_buffer_id)) do
            if vim.api.nvim_win_is_valid(win) then
              vim.api.nvim_win_set_config(win, {
                title = yazi_title(),
                title_pos = "center",
              })
            end
          end
        end,
        yazi_closed_successfully = function()
          vim.schedule(tree.refresh)
        end,
      },
    })
  end

  vim.keymap.set({ "n", "v" }, "<leader>-", function()
    ensure_yazi()
    tree.focus_editor()
    vim.cmd.Yazi()
  end, { desc = "Open Yazi at the current file" })
  vim.keymap.set("n", "<leader>cw", function()
    ensure_yazi()
    vim.cmd("Yazi cwd")
  end, { desc = "Open Yazi in the working directory" })
  vim.keymap.set("n", "<C-Up>", function()
    ensure_yazi()
    vim.cmd("Yazi toggle")
  end, { desc = "Resume Yazi at the last location" })
end

return M
