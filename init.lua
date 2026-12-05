local config = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
vim.opt.runtimepath:prepend(config)

vim.env.SNACKS_KITTY = "true"

vim.g.mapleader = " "
vim.g.loaded_netrwPlugin = 1
vim.o.termguicolors = true
vim.o.number = true
vim.o.cursorline = true
vim.o.cursorlineopt = "screenline,number"
vim.o.signcolumn = "yes"
vim.o.showmode = false
vim.o.winborder = "rounded"
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.scrolloff = 6
vim.o.sidescrolloff = 8
vim.o.pumheight = 12
vim.o.foldlevel = 99
vim.o.foldlevelstart = 99
vim.o.foldenable = true
vim.opt.clipboard:append("unnamedplus")

local plugins = {
  { name = "catppuccin", src = "https://github.com/catppuccin/nvim", version = "edefef779ab08ce1a4a404713e3012b0d202bd35" },
  { name = "mini.icons", src = "https://github.com/nvim-mini/mini.icons", version = "98faae31e9be1cc054ae63485e58ceb185efcad0" },
  { name = "snacks.nvim", src = "https://github.com/folke/snacks.nvim", version = "882c996cf28183f4d63640de0b4c02ec886d01f2" },
  { name = "nui.nvim", src = "https://github.com/MunifTanjim/nui.nvim", version = "10fc361835c856ba4233ef5ea135b919bf3dce97" },
  { name = "noice.nvim", src = "https://github.com/folke/noice.nvim", version = "7bfd942445fb63089b59f97ca487d605e715f155" },
  { name = "bufferline.nvim", src = "https://github.com/akinsho/bufferline.nvim", version = "655133c3b4c3e5e05ec549b9f8cc2894ac6f51b3" },
  { name = "gitsigns.nvim", src = "https://github.com/lewis6991/gitsigns.nvim", version = "5be654f2232c10ddcad19c1607a67b6b4b78fc29" },
  { name = "which-key.nvim", src = "https://github.com/folke/which-key.nvim", version = "3aab2147e74890957785941f0c1ad87d0a44c15a" },
  { name = "plenary.nvim", src = "https://github.com/nvim-lua/plenary.nvim", version = "74b06c6c75e4eeb3108ec01852001636d85a932b" },
  { name = "yazi.nvim", src = "https://github.com/mikavilpas/yazi.nvim", version = "7514be498c56f2a57e5a72faf55c517b9576665b" },
  { name = "nvim-treesitter", src = "https://github.com/nvim-treesitter/nvim-treesitter", version = "8b98b4470eb326f1c7b50dae79f8c963568e5720" },
  { name = "todo-comments.nvim", src = "https://github.com/folke/todo-comments.nvim", version = "31e3c38ce9b29781e4422fc0322eb0a21f4e8668" },
  { name = "markview.nvim", src = "https://github.com/OXY2DEV/markview.nvim", version = "5d9fc2aa6dd1c2fbdc7a68bc79b300e9967b21ff" },
}

vim.pack.add(plugins, { confirm = false })

require("mini.icons").setup()
require("editor.theme").setup()
require("editor.project").setup()
require("editor.ui").setup()
require("editor.treesitter").setup()
require("editor.prose").setup()
require("editor.cmdline").setup()
require("editor.buffers").setup()
require("editor.git").setup()
require("editor.terminal").setup()
require("editor.yazi").setup()
