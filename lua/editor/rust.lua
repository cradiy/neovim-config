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
        local function map(lhs, rhs, desc, mode)
          vim.keymap.set(mode or "n", lhs, rhs, {
            buffer = bufnr,
            silent = true,
            desc = desc,
          })
        end
        map("<leader>ce", "<Cmd>RustLsp expandMacro<CR>", "Expand Rust macro")
        map("<leader>rr", "<Cmd>RustLsp runnables<CR>", "Rust runnables")
        map("<leader>rt", "<Cmd>RustLsp testables<CR>", "Rust testables")
        map("<leader>rd", "<Cmd>RustLsp renderDiagnostic<CR>", "Rust diagnostic details")
        map("<leader>re", "<Cmd>RustLsp explainError<CR>", "Explain Rust error")
        map("<leader>rm", "<Cmd>RustLsp expandMacro<CR>", "Expand Rust macro")
        map("<leader>rc", "<Cmd>RustLsp openCargo<CR>", "Open Cargo.toml")
        map("<leader>rp", "<Cmd>RustLsp parentModule<CR>", "Parent Rust module")
        map("<leader>rj", "<Cmd>RustLsp joinLines<CR>", "Rust smart join lines", { "n", "x" })
        map("<leader>rD", "<Cmd>RustLsp openDocs<CR>", "Open docs.rs for symbol")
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
      local crates = require("crates")
      crates.setup({
        enable_update_available_warning = false,
        popup = {
          autofocus = true,
          border = "rounded",
        },
        completion = {
          crates = { enabled = true },
        },
        lsp = {
          enabled = true,
          actions = true,
          completion = true,
          hover = true,
        },
        on_attach = function(bufnr)
          local function map(lhs, rhs, desc, mode)
            vim.keymap.set(mode or "n", lhs, rhs, {
              buffer = bufnr,
              silent = true,
              desc = desc,
            })
          end
          map("<leader>rv", crates.show_versions_popup, "Crate versions")
          map("<leader>rf", crates.show_features_popup, "Crate features")
          map("<leader>rd", crates.show_dependencies_popup, "Crate dependencies")
          map("<leader>ru", crates.upgrade_crate, "Upgrade crate")
          map("<leader>ru", crates.upgrade_crates, "Upgrade selected crates", "v")
          map("<leader>rU", crates.upgrade_all_crates, "Upgrade all crates")
          map("<leader>rx", crates.expand_plain_crate_to_inline_table, "Expand crate to table")
          map("<leader>rD", crates.open_documentation, "Open crate docs.rs")
          map("<leader>rR", crates.open_repository, "Open crate repository")
          map("<leader>rH", crates.open_homepage, "Open crate homepage")
          map("<leader>rC", crates.open_crates_io, "Open crates.io")
        end,
      })
    end,
  })
end

return M
