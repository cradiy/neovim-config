local M = {}

function M.setup()
  local todo = require("todo-comments")
  todo.setup({
    signs = true,
    keywords = {
      FIX = { icon = " ", color = "error", alt = { "FIXME", "BUG", "FIXIT", "ISSUE" } },
      TODO = { icon = " ", color = "info" },
      HACK = { icon = " ", color = "warning" },
      WARN = { icon = " ", color = "warning", alt = { "WARNING", "XXX" } },
      PERF = { icon = " ", alt = { "OPTIM", "PERFORMANCE", "OPTIMIZE" } },
      NOTE = { icon = " ", color = "hint", alt = { "INFO" } },
      TEST = { icon = "⏲ ", color = "test", alt = { "TESTING", "PASSED", "FAILED" } },
    },
    highlight = {
      before = "",
      keyword = "wide_bg",
      after = "fg",
    },
  })

  local map = vim.keymap.set
  map("n", "]t", todo.jump_next, { desc = "Next TODO comment" })
  map("n", "[t", todo.jump_prev, { desc = "Previous TODO comment" })
  map("n", "<leader>st", function()
    Snacks.picker.todo_comments()
  end, { desc = "Search TODO comments" })

  require("markview").setup({
    preview = {
      filetypes = { "markdown", "typst", "html", "latex", "yaml" },
      ignore_buftypes = { "nofile" },
    },
    markdown_inline = {
      images = {
        enable = false,
      },
    },
  })

  local prose_group = vim.api.nvim_create_augroup("EditorProseKeymaps", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = prose_group,
    pattern = { "markdown", "typst", "html", "latex", "yaml" },
    callback = function(args)
      map("n", "<leader>mp", function()
        local bufnr = args.buf
        local state = require("markview.state").get_buffer_state(bufnr, false)
        local was_enabled = not state or state.enable
        require("markview.commands").toggle(bufnr)
        if was_enabled then
          if package.loaded["snacks.image"] then
            Snacks.image.placement.clean(bufnr)
          end
          pcall(vim.api.nvim_del_augroup_by_name, "snacks.image.inline." .. bufnr)
          vim.b[bufnr].snacks_image_attached = false
        else
          vim.schedule(function()
            if vim.api.nvim_buf_is_valid(bufnr) then
              Snacks.image.doc.attach(bufnr)
            end
          end)
        end
      end, { buffer = args.buf, desc = "Toggle Markdown preview" })
      map("n", "<leader>mh", "<Cmd>Markview HybridToggle<CR>", {
        buffer = args.buf,
        desc = "Toggle Markdown hybrid mode",
      })
    end,
  })
end

return M
