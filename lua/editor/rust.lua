local M = {}

local initialized_clients = {}

local function run_flycheck(client, bufnr)
  if not client or client:is_stopped() or not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  if vim.api.nvim_buf_get_name(bufnr) == "" then
    return
  end
  pcall(function()
    client:notify("rust-analyzer/runFlycheck", {
      textDocument = { uri = vim.uri_from_bufnr(bufnr) },
    })
  end)
end

function M.setup()
  vim.g.rustaceanvim = {
    tools = {
      on_initialized = function(_, client_id)
        initialized_clients[client_id] = true
        local client = vim.lsp.get_client_by_id(client_id)
        if not client or client:is_stopped() then
          return
        end
        local current = vim.api.nvim_get_current_buf()
        if client.attached_buffers[current] then
          run_flycheck(client, current)
          return
        end
        for bufnr in pairs(client.attached_buffers) do
          if vim.api.nvim_buf_is_valid(bufnr) and vim.api.nvim_buf_get_name(bufnr) ~= "" then
            run_flycheck(client, bufnr)
            return
          end
        end
      end,
    },
    server = {
      on_attach = function(client, bufnr)
        vim.keymap.set("n", "<leader>ce", "<Cmd>RustLsp expandMacro<CR>", {
          buffer = bufnr,
          silent = true,
          desc = "Expand Rust macro",
        })
        if initialized_clients[client.id] then
          run_flycheck(client, bufnr)
        end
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
        enable_update_available_warning = false,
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
