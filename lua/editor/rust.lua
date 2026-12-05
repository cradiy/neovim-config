local M = {}

function M.setup()
  vim.g.rustaceanvim = {
    tools = {},
    server = {
      on_attach = function(_, bufnr)
        vim.keymap.set("n", "<leader>ce", "<Cmd>RustLsp expandMacro<CR>", {
          buffer = bufnr,
          silent = true,
          desc = "Expand Rust macro",
        })
      end,
      default_settings = {
        ["rust-analyzer"] = {
          inlayHints = { enabled = true },
          procMacro = { enable = true },
          check = {
            command = "clippy",
            extraArgs = {
              "--no-deps",
              "--message-format=json-diagnostic-rendered-ansi",
            },
            workspace = false,
          },
        },
      },
    },
    dap = {},
  }

  local group = vim.api.nvim_create_augroup("EditorCrates", { clear = true })
  vim.api.nvim_create_autocmd("BufRead", {
    group = group,
    pattern = "Cargo.toml",
    once = true,
    callback = function()
      require("crates").setup({
        completion = {
          crates = { enabled = true },
        },
        lsp = {
          enabled = true,
          actions = true,
          completion = true,
          hover = true,
        },
      })
    end,
  })
end

return M
