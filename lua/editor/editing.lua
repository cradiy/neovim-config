local M = {}

local four_space_filetypes = {
  "c",
  "cpp",
  "java",
  "kotlin",
  "python",
  "rust",
  "wgsl",
}

local close_with_q_filetypes = {
  "PlenaryTestPopup",
  "checkhealth",
  "dbout",
  "gitsigns-blame",
  "grug-far",
  "help",
  "lspinfo",
  "notify",
  "qf",
  "startuptime",
  "tsplayground",
}

function M.setup()
  local map = vim.keymap.set

  -- Keep visual selection when indenting repeatedly.
  map("v", "<", "<gv", { desc = "Indent left and keep selection" })
  map("v", ">", ">gv", { desc = "Indent right and keep selection" })

  -- Window resize shortcuts.
  map("n", "<C-Down>", "<Cmd>resize -2<CR>", { desc = "Decrease window height" })
  map("n", "<C-Left>", "<Cmd>vertical resize -2<CR>", { desc = "Decrease window width" })
  map("n", "<C-Right>", "<Cmd>vertical resize +2<CR>", { desc = "Increase window width" })
  map("n", "<leader>+", "<C-w>+", { desc = "Increase window height" })
  map("n", "<leader>=", "<C-w>=", { desc = "Equalize window sizes" })

  -- Avoid accidental suspend in terminal Neovim.
  map({ "n", "t" }, "<C-z>", "<Nop>", { desc = "Disable suspend" })

  local group = vim.api.nvim_create_augroup("EditorEditing", { clear = true })

  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = four_space_filetypes,
    callback = function(event)
      vim.bo[event.buf].tabstop = 4
      vim.bo[event.buf].softtabstop = 4
      vim.bo[event.buf].shiftwidth = 4
      vim.bo[event.buf].expandtab = true
    end,
  })

  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = close_with_q_filetypes,
    callback = function(event)
      vim.bo[event.buf].buflisted = false
      vim.schedule(function()
        if not vim.api.nvim_buf_is_valid(event.buf) then
          return
        end
        map("n", "q", function()
          pcall(vim.cmd, "close")
          pcall(vim.api.nvim_buf_delete, event.buf, { force = true })
        end, { buffer = event.buf, silent = true, desc = "Close window" })
      end)
    end,
  })

  local flash = require("flash")
  flash.setup({})
  map({ "n", "x", "o" }, "s", function() flash.jump() end, { desc = "Flash jump" })
  map({ "n", "x", "o" }, "S", function() flash.treesitter() end, { desc = "Flash Treesitter" })
  map("o", "r", function() flash.remote() end, { desc = "Remote Flash" })
  map({ "o", "x" }, "R", function() flash.treesitter_search() end, { desc = "Treesitter Search" })
  map("c", "<C-s>", function() flash.toggle() end, { desc = "Toggle Flash search" })

  require("nvim-autopairs").setup({})
  require("nvim-ts-autotag").setup({
    opts = {
      enable_close = true,
      enable_rename = true,
      enable_close_on_slash = false,
    },
  })
  require("ts-comments").setup({})
  require("mini.move").setup({})

  local grug = require("grug-far")
  grug.setup({ headerMaxWidth = 80 })
  map({ "n", "v" }, "<leader>sr", function()
    local ext = vim.bo.buftype == "" and vim.fn.expand("%:e")
    grug.open({
      transient = true,
      prefills = {
        filesFilter = ext and ext ~= "" and "*." .. ext or nil,
      },
    })
  end, { desc = "Search and replace" })
end

return M
