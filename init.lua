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
vim.o.tabstop = 2
vim.o.softtabstop = 2
vim.o.shiftwidth = 2
vim.o.expandtab = true
vim.o.undofile = true
vim.o.autoread = true
vim.o.confirm = true
vim.o.updatetime = 250
vim.o.timeoutlen = 300
vim.o.smoothscroll = true
vim.o.breakindent = true
vim.o.scrolloff = 6
vim.o.sidescrolloff = 8
vim.o.pumheight = 12
vim.o.foldlevel = 99
vim.o.foldlevelstart = 99
vim.o.foldenable = true
vim.opt.clipboard:append("unnamedplus")

local plugins = {
  { name = "tokyonight.nvim", src = "https://github.com/folke/tokyonight.nvim", version = "cdc07ac78467a233fd62c493de29a17e0cf2b2b6" },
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
  { name = "nvim-treesitter-context", src = "https://github.com/nvim-treesitter/nvim-treesitter-context", version = "67f432e59ebddc2a65535b81750cb68e73d11e01" },
  { name = "todo-comments.nvim", src = "https://github.com/folke/todo-comments.nvim", version = "31e3c38ce9b29781e4422fc0322eb0a21f4e8668" },
  { name = "markview.nvim", src = "https://github.com/OXY2DEV/markview.nvim", version = "5d9fc2aa6dd1c2fbdc7a68bc79b300e9967b21ff" },
  { name = "flash.nvim", src = "https://github.com/folke/flash.nvim", version = "5f0f270fdc7c5b0c21d903ee85b9cb06f2ac636a" },
  { name = "nvim-autopairs", src = "https://github.com/windwp/nvim-autopairs", version = "430522f95fe4fb7c511ec64f8c1a90cc6a66c05c" },
  { name = "nvim-ts-autotag", src = "https://github.com/windwp/nvim-ts-autotag", version = "88c1453db4ba7dd24131086fe51fdf74e587d275" },
  { name = "ts-comments.nvim", src = "https://github.com/folke/ts-comments.nvim", version = "a59d6092213447450191122c9346f309161504cb" },
  { name = "mini.move", src = "https://github.com/echasnovski/mini.move", version = "48fcaac289a19b8eff2fd5fe203267d478a8abdc" },
  { name = "mini.hipatterns", src = "https://github.com/nvim-mini/mini.hipatterns", version = "012ae1f3070ad47973d09c730091be2ee4bef09c" },
  { name = "mini.surround", src = "https://github.com/nvim-mini/mini.surround", version = "77f376bdebb3440ad13bc40b48062b29bccb7577" },
  { name = "mini.ai", src = "https://github.com/nvim-mini/mini.ai", version = "813d10a43d5d4eda4816e6a27eb6bf6250f75ea8" },
  { name = "grug-far.nvim", src = "https://github.com/MagicDuck/grug-far.nvim", version = "11595bf747edc270bce2069d1020502ad4ae56cf" },
  { name = "friendly-snippets", src = "https://github.com/rafamadriz/friendly-snippets", version = "6cd7280adead7f586db6fccbd15d2cac7e2188b9" },
  { name = "lazydev.nvim", src = "https://github.com/folke/lazydev.nvim", version = "ff2cbcba459b637ec3fd165a2be59b7bbaeedf0d" },
  { name = "blink.cmp", src = "https://github.com/saghen/blink.cmp", version = "v1.10.2" },
  { name = "schemastore.nvim", src = "https://github.com/b0o/schemastore.nvim", version = "b4a92475bb6928810b66a0dd2fd86bea44089aba" },
  { name = "nvim-lspconfig", src = "https://github.com/neovim/nvim-lspconfig", version = "684cb45c2faa24ce463b4fe9aaf011bfe1e0fb26" },
  { name = "mason.nvim", src = "https://github.com/mason-org/mason.nvim", version = "2a6940af80375532e5e9e7c1f2fc6319a1b7a69d" },
  { name = "mason-lspconfig.nvim", src = "https://github.com/mason-org/mason-lspconfig.nvim", version = "40276c4df7e6bdce6801d6c035c6227f9115a855" },
  { name = "conform.nvim", src = "https://github.com/stevearc/conform.nvim", version = "016802de402556da54c36bd7359b441266b01cdd" },
  { name = "trouble.nvim", src = "https://github.com/folke/trouble.nvim", version = "bd67efe408d4816e25e8491cc5ad4088e708a69a" },
  { name = "tiny-inline-diagnostic.nvim", src = "https://github.com/rachartier/tiny-inline-diagnostic.nvim", version = "6e8ced487784ddc1e2dabf58a379b3d84b333b16" },
  { name = "satellite.nvim", src = "https://github.com/lewis6991/satellite.nvim", version = "fc48d8b7644a9636922690287568ef998eacad93" },
  { name = "crates.nvim", src = "https://github.com/Saecki/crates.nvim", version = "694357861ec9ebf12475ddcdd04ea45a0923c32d" },
  { name = "rustaceanvim", src = "https://github.com/mrcjkb/rustaceanvim", version = "9cb125de42c0256ed1bc1f9ded8d8f0381317a17" },
}

vim.pack.add(plugins, { confirm = false })

require("mini.icons").setup()
require("editor.theme").setup()
require("editor.project").setup()
require("editor.ui").setup()
require("editor.session").setup()
require("editor.treesitter").setup()
require("editor.prose").setup()
require("editor.editing").setup()
require("editor.completion").setup()
require("editor.lsp").setup()
require("editor.rust").setup()
require("editor.cmdline").setup()
require("editor.buffers").setup()
require("editor.git").setup()
require("editor.terminal").setup()
require("editor.yazi").setup()
