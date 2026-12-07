local M = {}

local inlay_hints_file = vim.fs.joinpath(vim.fn.stdpath("state"), "inlay-hints.json")

local function read_inlay_hints_state()
  local ok, lines = pcall(vim.fn.readfile, inlay_hints_file)
  if not ok or #lines == 0 then
    return true
  end
  local decoded_ok, decoded = pcall(vim.json.decode, table.concat(lines, "\n"))
  if not decoded_ok or type(decoded) ~= "table" then
    return true
  end
  return decoded.enabled ~= false
end

local function write_inlay_hints_state(enabled)
  vim.fn.mkdir(vim.fs.dirname(inlay_hints_file), "p")
  vim.fn.writefile({ vim.json.encode({ enabled = enabled }) }, inlay_hints_file)
end

local function has_package_dependency(dir, dep)
  local pkg_path = vim.fs.joinpath(dir, "package.json")
  local ok, lines = pcall(vim.fn.readfile, pkg_path)
  if not ok or #lines == 0 then
    return false
  end
  local decoded_ok, pkg = pcall(vim.json.decode, table.concat(lines, "\n"))
  if not decoded_ok or type(pkg) ~= "table" then
    return false
  end
  for _, field in ipairs({ "dependencies", "devDependencies", "peerDependencies" }) do
    if type(pkg[field]) == "table" and pkg[field][dep] ~= nil then
      return true
    end
  end
  return false
end

local function tailwind_root_dir(bufnr, on_dir)
  local filename = vim.api.nvim_buf_get_name(bufnr)
  if filename == "" then
    return
  end
  local markers = {
    "tailwind.config.js",
    "tailwind.config.cjs",
    "tailwind.config.mjs",
    "tailwind.config.ts",
    "postcss.config.js",
    "postcss.config.cjs",
    "postcss.config.mjs",
    "postcss.config.ts",
  }
  local found = vim.fs.find(markers, { path = filename, upward = true })[1]
  if found then
    on_dir(vim.fs.dirname(found))
    return
  end
  local pkg = vim.fs.find("package.json", { path = filename, upward = true })[1]
  if pkg then
    local dir = vim.fs.dirname(pkg)
    if has_package_dependency(dir, "tailwindcss") then
      on_dir(dir)
    end
  end
end

local servers = {
  html = {},
  cssls = {},
  bashls = {},
  vtsls = {},
  kotlin_lsp = {},
  ruff = {
    init_options = {
      settings = { logLevel = "error" },
    },
    on_attach = function(client)
      -- basedpyright owns hover/completion; ruff owns lint + format.
      client.server_capabilities.hoverProvider = false
    end,
  },
  basedpyright = {
    settings = {
      basedpyright = {
        disableOrganizeImports = true,
        analysis = {
          typeCheckingMode = "standard",
          autoImportCompletions = true,
          autoSearchPaths = true,
          diagnosticMode = "openFilesOnly",
          useLibraryCodeForTypes = true,
        },
      },
    },
  },
  taplo = {
    on_attach = function(client, bufnr)
      if vim.api.nvim_buf_get_name(bufnr):match("Cargo%.toml$") then
        client.server_capabilities.hoverProvider = false
      end
    end,
  },
  cssmodules_ls = {
    filetypes = {
      "javascript",
      "javascriptreact",
      "typescript",
      "typescriptreact",
    },
  },
  denols = {
    root_markers = { "deno.json", "deno.jsonc" },
    workspace_required = true,
  },
  wgsl_analyzer = {
    on_attach = function(client)
      client.server_capabilities.completionProvider = nil
      client.server_capabilities.hoverProvider = false
    end,
  },
  jsonls = {
    root_dir = function(bufnr, on_dir)
      local root = vim.fs.root(bufnr, {
        ".git",
        "package.json",
        "tsconfig.json",
        "jsconfig.json",
        "deno.json",
        "deno.jsonc",
        "tauri.conf.json",
      })
      on_dir(root or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
    end,
    before_init = function(_, config)
      config.settings = config.settings or {}
      config.settings.json = config.settings.json or {}
      config.settings.json.schemas = require("schemastore").json.schemas({
        extra = {
          {
            description = "Tauri v2 configuration file",
            fileMatch = {
              "tauri.conf.json",
              "tauri.*.conf.json",
              "**/src-tauri/tauri.conf.json",
              "**/src-tauri/tauri.*.conf.json",
            },
            name = "tauri.conf.json",
            url = "https://schema.tauri.app/config/2",
          },
        },
      })
    end,
    settings = {
      json = {
        format = { enable = true },
        validate = { enable = true },
      },
    },
  },
  tailwindcss = {
    root_dir = tailwind_root_dir,
    settings = {
      tailwindCSS = {
        classAttributes = { "class", "className", "class:list", "classList", "ngClass" },
        experimental = {
          classRegex = {
            { "cn\\(([^)]*)\\)", "[\"'`]([^\"'`]*).*?[\"'`]" },
            { "clsx\\(([^)]*)\\)", "[\"'`]([^\"'`]*).*?[\"'`]" },
            { "cva\\(([^)]*)\\)", "[\"'`]([^\"'`]*).*?[\"'`]" },
            { "tv\\(([^)]*)\\)", "[\"'`]([^\"'`]*).*?[\"'`]" },
          },
        },
      },
    },
  },
  lua_ls = {
    settings = {
      Lua = {
        runtime = { version = "LuaJIT" },
        workspace = {
          checkThirdParty = false,
          library = {
            vim.env.VIMRUNTIME,
            vim.fn.stdpath("config"),
          },
        },
        completion = { callSnippet = "Replace" },
        diagnostics = { globals = { "vim", "Snacks", "MiniIcons" } },
      },
    },
  },
}

local function setup_diagnostics()
  vim.diagnostic.config({
    underline = true,
    update_in_insert = false,
    severity_sort = true,
    virtual_text = false,
    float = {
      border = "rounded",
      source = true,
    },
    signs = {
      text = {
        [vim.diagnostic.severity.ERROR] = " ",
        [vim.diagnostic.severity.WARN] = " ",
        [vim.diagnostic.severity.INFO] = " ",
        [vim.diagnostic.severity.HINT] = "󰌵 ",
      },
    },
  })

  local tiny = require("tiny-inline-diagnostic")
  tiny.setup({
    preset = "modern",
    transparent_bg = false,
    hi = {
      background = "Normal",
      mixing_color = "Normal",
    },
    options = {
      overwrite_events = { "LspAttach", "DiagnosticChanged" },
      show_source = { enabled = true, if_many = true },
      show_code = false,
      show_related = { enabled = false },
      add_messages = {
        messages = true,
        display_count = false,
        use_max_severity = true,
        show_multiple_glyphs = false,
      },
      set_arrow_to_diag_color = true,
      multilines = { enabled = true, always_show = false, trim_whitespaces = true },
      show_all_diags_on_cursorline = false,
      break_line = { enabled = true, after = 56 },
      throttle = 20,
    },
  })

  vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
    group = vim.api.nvim_create_augroup("EditorInlineDiagnosticRefresh", { clear = true }),
    callback = function(args)
      if vim.bo[args.buf].buftype ~= "" then
        return
      end
      vim.schedule(function()
        if not vim.api.nvim_buf_is_valid(args.buf) or vim.api.nvim_get_current_buf() ~= args.buf then
          return
        end
        if #vim.diagnostic.get(args.buf) > 0 and tiny.config then
          pcall(require("tiny-inline-diagnostic.renderer").safe_render, tiny.config, args.buf)
        end
      end)
    end,
  })
end

local function setup_formatting()
  vim.g.autoformat = true
  local conform = require("conform")
  conform.setup({
    formatters_by_ft = {
      rust = { "rustfmt" },
      kotlin = { "ktlint" },
      xml = { "xmlformat" },
      python = { "ruff_organize_imports", "ruff_format" },
    },
    format_on_save = function()
      if not vim.g.autoformat then
        return
      end
      return {
        timeout_ms = 2000,
        lsp_format = "fallback",
      }
    end,
  })

  vim.api.nvim_create_user_command("Format", function()
    conform.format({ async = true, lsp_format = "fallback" })
  end, { desc = "Format current buffer" })

  vim.api.nvim_create_user_command("FormatToggle", function()
    vim.g.autoformat = not vim.g.autoformat
    vim.notify("Format on save: " .. (vim.g.autoformat and "ON" or "OFF"), vim.log.levels.INFO, { title = "Format" })
  end, { desc = "Toggle format on save" })

  vim.keymap.set({ "n", "v" }, "<leader>cf", function()
    conform.format({ async = true, lsp_format = "fallback" })
  end, { desc = "Format buffer" })

  Snacks.toggle({
    name = "Format on Save",
    get = function()
      return vim.g.autoformat
    end,
    set = function(state)
      vim.g.autoformat = state
    end,
  }):map("<leader>uf")
end

local function setup_trouble()
  local configured = false
  local function ensure_trouble()
    if configured then
      return
    end
    configured = true
    require("trouble").setup({
      focus = false,
      win = { border = "rounded" },
    })
  end
  local function run(cmd)
    return function()
      ensure_trouble()
      vim.cmd(cmd)
    end
  end
  local map = vim.keymap.set
  map("n", "<leader>xx", run("Trouble diagnostics toggle"), { desc = "Project diagnostics (Trouble)" })
  map("n", "<leader>xX", run("Trouble diagnostics toggle filter.buf=0"), { desc = "Buffer diagnostics (Trouble)" })
  map("n", "<leader>cs", run("Trouble symbols toggle focus=false"), { desc = "Document symbols (Trouble)" })
  map("n", "<leader>cl", run("Trouble lsp toggle focus=false win.position=right"), { desc = "LSP definitions & references" })
  map("n", "<leader>xL", run("Trouble loclist toggle"), { desc = "Location list (Trouble)" })
  map("n", "<leader>xQ", run("Trouble qflist toggle"), { desc = "Quickfix list (Trouble)" })
  if #vim.api.nvim_list_uis() > 0 then
    vim.defer_fn(ensure_trouble, 200)
  end
end

function M.setup()
  setup_diagnostics()

  vim.g.inlay_hints_enabled = read_inlay_hints_state()
  vim.lsp.inlay_hint.enable(vim.g.inlay_hints_enabled)

  local capabilities = require("blink.cmp").get_lsp_capabilities()
  vim.lsp.config("*", { capabilities = capabilities })

  for server, config in pairs(servers) do
    vim.lsp.config(server, config)
  end

  local glasgow_bin = vim.fn.expand("~/.cargo/bin/glasgow")
  if vim.fn.executable(glasgow_bin) == 1 then
    vim.lsp.config("glasgow", {
      cmd = { glasgow_bin },
      handlers = {
        ["textDocument/publishDiagnostics"] = function() end,
      },
      on_attach = function(client)
        client.server_capabilities.definitionProvider = false
        client.server_capabilities.documentFormattingProvider = false
        client.server_capabilities.documentRangeFormattingProvider = false
        client.server_capabilities.referencesProvider = false
        client.server_capabilities.renameProvider = false
      end,
    })
    vim.lsp.enable("glasgow")
  end

  if vim.fn.executable("clangd") == 1 then
    vim.lsp.config("clangd", {
      cmd = { "clangd" },
      filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
    })
    vim.lsp.enable("clangd")
  end

  local ensure_installed = vim.tbl_keys(servers)
  table.sort(ensure_installed)

  -- Expose Mason-installed LSP binaries immediately so native vim.lsp.enable attaches without waiting for Mason.
  local mason_bin = vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "bin")
  if vim.uv.fs_stat(mason_bin) and not vim.env.PATH:find(mason_bin, 1, true) then
    vim.env.PATH = mason_bin .. ":" .. vim.env.PATH
  end
  vim.lsp.enable(ensure_installed)

  local mason_ready = false
  local function ensure_mason()
    if mason_ready then
      return
    end
    mason_ready = true
    require("mason").setup({
      ui = {
        border = "rounded",
        icons = {
          package_installed = "✓",
          package_pending = "➜",
          package_uninstalled = "✗",
        },
      },
    })
    require("mason-lspconfig").setup({
      ensure_installed = ensure_installed,
      automatic_enable = ensure_installed,
    })
  end
  vim.api.nvim_create_autocmd("CmdUndefined", {
    group = vim.api.nvim_create_augroup("EditorMasonLazy", { clear = true }),
    pattern = "Mason*",
    once = true,
    callback = ensure_mason,
  })
  if #vim.api.nvim_list_uis() > 0 then
    vim.defer_fn(ensure_mason, 150)
  end

  local group = vim.api.nvim_create_augroup("EditorLsp", { clear = true })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(args)
      vim.lsp.inlay_hint.enable(vim.g.inlay_hints_enabled, { bufnr = args.buf })
      local opts = { buffer = args.buf, silent = true }
      local function map(mode, lhs, rhs, desc)
        vim.keymap.set(mode, lhs, rhs, vim.tbl_extend("force", opts, { desc = desc }))
      end
      map("n", "K", vim.lsp.buf.hover, "LSP hover")
      map("n", "gd", function() Snacks.picker.lsp_definitions() end, "Goto definition")
      map("n", "gD", function() Snacks.picker.lsp_declarations() end, "Goto declaration")
      map("n", "gI", function() Snacks.picker.lsp_implementations() end, "Goto implementation")
      map("n", "gy", function() Snacks.picker.lsp_type_definitions() end, "Goto type definition")
      map("n", "gr", function() Snacks.picker.lsp_references() end, "References")
      map("n", "<leader>cr", vim.lsp.buf.rename, "LSP rename")
      map({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, "Code action")
    end,
  })

  local map = vim.keymap.set
  map("n", "<leader>ss", function() Snacks.picker.lsp_symbols() end, { desc = "Document LSP symbols" })
  map("n", "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, { desc = "Workspace LSP symbols" })
  map("n", "<leader>sd", function() Snacks.picker.diagnostics() end, { desc = "Project diagnostics" })
  map("n", "<leader>sD", function() Snacks.picker.diagnostics_buffer() end, { desc = "Buffer diagnostics" })
  map("n", "<leader>cd", function() vim.diagnostic.open_float() end, { desc = "Line diagnostics" })
  map("n", "]d", function() vim.diagnostic.jump({ count = 1, float = true }) end, { desc = "Next diagnostic" })
  map("n", "[d", function() vim.diagnostic.jump({ count = -1, float = true }) end, { desc = "Previous diagnostic" })
  map("n", "<leader>cm", function()
    ensure_mason()
    vim.cmd("Mason")
  end, { desc = "Open Mason" })

  Snacks.toggle.diagnostics():map("<leader>ud")
  Snacks.toggle({
    name = "Inlay Hints",
    get = function()
      return vim.g.inlay_hints_enabled
    end,
    set = function(state)
      vim.g.inlay_hints_enabled = state
      vim.lsp.inlay_hint.enable(state)
      write_inlay_hints_state(state)
    end,
  }):map("<leader>uh")

  setup_formatting()
  setup_trouble()
end

return M
