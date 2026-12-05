local M = {}

local kind_icons = {
  Array = " ",
  Boolean = "󰨙 ",
  Class = " ",
  Color = "██",
  Constant = "󰏿 ",
  Constructor = " ",
  Control = " ",
  Enum = " ",
  EnumMember = " ",
  Event = " ",
  Field = " ",
  File = " ",
  Folder = " ",
  Function = "󰊕 ",
  Interface = " ",
  Key = " ",
  Keyword = " ",
  Method = "󰊕 ",
  Module = " ",
  Namespace = "󰦮 ",
  Null = " ",
  Number = "󰎠 ",
  Object = " ",
  Operator = " ",
  Package = " ",
  Property = " ",
  Reference = " ",
  Snippet = "󱄽 ",
  String = " ",
  Struct = "󰆼 ",
  Text = " ",
  TypeParameter = " ",
  Unit = " ",
  Value = " ",
  Variable = "󰀫 ",
}

function M.setup()
  require("lazydev").setup({
    library = {
      { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      { path = "snacks.nvim", words = { "Snacks" } },
    },
  })

  require("blink.cmp").setup({
    keymap = {
      preset = "enter",
      ["<Up>"] = { "select_prev", "fallback" },
      ["<Down>"] = { "select_next", "fallback" },
      ["<C-k>"] = { "select_prev", "fallback" },
      ["<C-j>"] = { "select_next", "fallback" },
      ["<C-y>"] = { "select_and_accept" },
    },
    -- Cmdline completion is handled by Neovim's wildtrigger + noice popupmenu.
    cmdline = { enabled = false },
    completion = {
      accept = {
        auto_brackets = { enabled = true },
      },
      menu = {
        border = "rounded",
        scrollbar = true,
        min_width = 24,
        max_height = 12,
        draw = {
          gap = 1,
          padding = { 1, 1 },
          treesitter = { "lsp" },
          columns = {
            { "kind_icon" },
            { "label", "label_description", gap = 1 },
            { "kind" },
          },
          components = {
            kind_icon = {
              ellipsis = false,
              text = function(ctx)
                return ctx.kind_icon .. ctx.icon_gap
              end,
              highlight = function(ctx)
                return "BlinkCmpKind" .. ctx.kind
              end,
            },
            label = {
              width = { fill = true, max = 42 },
            },
            label_description = {
              width = { max = 24 },
              highlight = "BlinkCmpLabelDescription",
            },
            kind = {
              ellipsis = false,
              text = function(ctx)
                return ctx.kind
              end,
              highlight = function(ctx)
                return "BlinkCmpKind" .. ctx.kind
              end,
            },
          },
        },
      },
      documentation = {
        auto_show = true,
        auto_show_delay_ms = 200,
        window = {
          border = "rounded",
          scrollbar = true,
          max_width = 64,
          max_height = 20,
        },
      },
      trigger = {
        show_on_insert_on_trigger_character = true,
        show_on_accept_on_trigger_character = false,
      },
      list = {
        selection = { preselect = true, auto_insert = false },
      },
    },
    appearance = {
      nerd_font_variant = "mono",
      kind_icons = kind_icons,
    },
    sources = {
      default = function()
        local sources = { "lsp", "path", "snippets", "buffer" }
        if vim.bo.filetype == "lua" then
          sources[#sources + 1] = "lazydev"
        end
        return sources
      end,
      providers = {
        lazydev = {
          name = "LazyDev",
          module = "lazydev.integrations.blink",
          score_offset = 100,
        },
      },
    },
  })

  pcall(function()
    require("markview.integrations").setup()
  end)
end

return M
