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
  "https://github.com/folke/tokyonight.nvim",
  { name = "catppuccin", src = "https://github.com/catppuccin/nvim" },
  "https://github.com/rebelot/kanagawa.nvim",
  { name = "rose-pine", src = "https://github.com/rose-pine/neovim" },
  "https://github.com/EdenEast/nightfox.nvim",
  "https://github.com/nvim-mini/mini.icons",
  "https://github.com/folke/snacks.nvim",
  "https://github.com/MunifTanjim/nui.nvim",
  "https://github.com/folke/noice.nvim",
  "https://github.com/akinsho/bufferline.nvim",
  "https://github.com/lewis6991/gitsigns.nvim",
  "https://github.com/sindrets/diffview.nvim",
  "https://github.com/folke/which-key.nvim",
  "https://github.com/nvim-lua/plenary.nvim",
  "https://github.com/mikavilpas/yazi.nvim",
  "https://github.com/nvim-treesitter/nvim-treesitter",
  "https://github.com/nvim-treesitter/nvim-treesitter-context",
  "https://github.com/nvim-treesitter/nvim-treesitter-textobjects",
  "https://github.com/HiPhish/rainbow-delimiters.nvim",
  "https://github.com/folke/todo-comments.nvim",
  "https://github.com/OXY2DEV/markview.nvim",
  "https://github.com/folke/flash.nvim",
  "https://github.com/windwp/nvim-autopairs",
  "https://github.com/windwp/nvim-ts-autotag",
  "https://github.com/folke/ts-comments.nvim",
  "https://github.com/echasnovski/mini.move",
  "https://github.com/nvim-mini/mini.hipatterns",
  "https://github.com/nvim-mini/mini.surround",
  "https://github.com/nvim-mini/mini.ai",
  "https://github.com/MagicDuck/grug-far.nvim",
  "https://github.com/rafamadriz/friendly-snippets",
  "https://github.com/folke/lazydev.nvim",
  { src = "https://github.com/saghen/blink.cmp", version = vim.version.range("1.*") },
  "https://github.com/b0o/schemastore.nvim",
  "https://github.com/neovim/nvim-lspconfig",
  "https://github.com/mason-org/mason.nvim",
  "https://github.com/mason-org/mason-lspconfig.nvim",
  "https://github.com/stevearc/conform.nvim",
  "https://github.com/folke/trouble.nvim",
  "https://github.com/rachartier/tiny-inline-diagnostic.nvim",
  "https://github.com/lewis6991/satellite.nvim",
  "https://github.com/Saecki/crates.nvim",
  "https://github.com/mrcjkb/rustaceanvim",
}

vim.api.nvim_create_autocmd("PackChanged", {
  group = vim.api.nvim_create_augroup("EditorPackHooks", { clear = true }),
  callback = function(ev)
    if ev.data.spec.name == "nvim-treesitter" and ev.data.kind == "update" then
      if not ev.data.active then
        vim.cmd.packadd("nvim-treesitter")
      end
      pcall(vim.cmd, "TSUpdate")
    end
  end,
})

vim.pack.add(plugins, { confirm = false })

local mini_icons = require("mini.icons")
mini_icons.setup()
mini_icons.mock_nvim_web_devicons()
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
require("editor.runner").setup()
require("editor.yazi").setup()
require("editor.pins").setup()
require("editor.pack").setup()
require("editor.health").setup()
