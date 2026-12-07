local M = {}

local project = require("editor.project")
local terminal = require("editor.terminal")

local last_by_root = {}

local function read_lines(path, limit)
  local ok, lines = pcall(vim.fn.readfile, path, "", limit or 200)
  return ok and type(lines) == "table" and lines or {}
end

local function quote(path)
  return vim.fn.shellescape(path)
end

local function add_unique(tasks, seen, label, cmd, cwd)
  local key = (cwd or "") .. "\0" .. cmd
  if seen[key] then
    return
  end
  seen[key] = true
  tasks[#tasks + 1] = { label = label, cmd = cmd, cwd = cwd }
end

local function file_runner(buf, root)
  if not buf or not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return nil
  end
  local path = vim.api.nvim_buf_get_name(buf)
  if path == "" or not vim.uv.fs_stat(path) then
    return nil
  end
  local ft = vim.bo[buf].filetype
  local rel = vim.fs.relpath(root, path) or vim.fs.basename(path)
  local target = quote(rel)

  if ft == "python" then
    return "Run file: " .. rel, "python3 " .. target
  elseif ft == "sh" or ft == "bash" then
    return "Run script: " .. rel, "bash " .. target
  elseif ft == "zsh" then
    return "Run script: " .. rel, "zsh " .. target
  elseif ft == "fish" then
    return "Run script: " .. rel, "fish " .. target
  elseif ft == "nu" then
    return "Run script: " .. rel, "nu " .. target
  elseif ft == "lua" then
    local runner = vim.fn.executable("lua") == 1 and "lua " or "nvim -l "
    return "Run Lua: " .. rel, runner .. target
  elseif ft == "javascript" or ft == "javascriptreact" then
    local runner = vim.fn.executable("bun") == 1 and "bun run " or "node "
    return "Run JS: " .. rel, runner .. target
  elseif ft == "typescript" or ft == "typescriptreact" then
    if vim.fn.executable("bun") == 1 then
      return "Run TS (bun): " .. rel, "bun run " .. target
    elseif vim.fn.executable("deno") == 1 then
      return "Run TS (deno): " .. rel, "deno run " .. target
    elseif vim.fn.executable("tsx") == 1 then
      return "Run TS (tsx): " .. rel, "tsx " .. target
    end
  elseif ft == "rust" then
    local example = rel:match("^examples/([^/]+)%.rs$")
    if example and vim.uv.fs_stat(vim.fs.joinpath(root, "Cargo.toml")) then
      return "Cargo example: " .. example, "cargo run --example " .. example
    end
    if not vim.uv.fs_stat(vim.fs.joinpath(root, "Cargo.toml")) then
      return "Compile & run: " .. rel, ("rustc %s -o /tmp/nvim_rust_run && /tmp/nvim_rust_run"):format(target)
    end
  end
  return nil
end

local function detect_package_manager(root)
  if vim.uv.fs_stat(vim.fs.joinpath(root, "bun.lock")) or vim.uv.fs_stat(vim.fs.joinpath(root, "bun.lockb")) then
    return "bun"
  elseif vim.uv.fs_stat(vim.fs.joinpath(root, "pnpm-lock.yaml")) then
    return "pnpm"
  elseif vim.uv.fs_stat(vim.fs.joinpath(root, "yarn.lock")) then
    return "yarn"
  end
  return "npm"
end

function M.discover(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  local root = project.buffer_root(buf)
  local tasks, seen = {}, {}

  local last = last_by_root[root]
  if last then
    add_unique(tasks, seen, "Last: " .. last.cmd, last.cmd, last.cwd or root)
  end

  local flabel, fcmd = file_runner(buf, root)
  if flabel and fcmd then
    add_unique(tasks, seen, flabel, fcmd, root)
  end

  -- Cargo.toml tasks
  if vim.uv.fs_stat(vim.fs.joinpath(root, "Cargo.toml")) then
    add_unique(tasks, seen, "Cargo: run", "cargo run", root)
    add_unique(tasks, seen, "Cargo: test", "cargo test", root)
    add_unique(tasks, seen, "Cargo: check", "cargo check", root)
    add_unique(tasks, seen, "Cargo: clippy", "cargo clippy", root)
    add_unique(tasks, seen, "Cargo: build --release", "cargo build --release", root)
  end

  -- justfile recipes
  for _, jname in ipairs({ "justfile", "Justfile", ".justfile" }) do
    local jpath = vim.fs.joinpath(root, jname)
    if vim.uv.fs_stat(jpath) then
      for _, line in ipairs(read_lines(jpath, 300)) do
        local recipe = line:match("^([a-zA-Z][%w_%-]*)[^:=]*:%s*")
        if recipe and recipe ~= "alias" and recipe ~= "set" and recipe ~= "export" and recipe ~= "import" then
          add_unique(tasks, seen, "just " .. recipe, "just " .. recipe, root)
        end
      end
      break
    end
  end

  -- package.json scripts
  local pkg_path = vim.fs.joinpath(root, "package.json")
  if vim.uv.fs_stat(pkg_path) then
    local raw = table.concat(read_lines(pkg_path, 400), "\n")
    local ok, pkg = pcall(vim.json.decode, raw)
    if ok and type(pkg) == "table" and type(pkg.scripts) == "table" then
      local pm = detect_package_manager(root)
      local names = vim.tbl_keys(pkg.scripts)
      table.sort(names)
      for _, name in ipairs(names) do
        add_unique(tasks, seen, pm .. " run " .. name, pm .. " run " .. name, root)
      end
    end
  end

  -- Makefile targets
  local mk_path = vim.fs.joinpath(root, "Makefile")
  if vim.uv.fs_stat(mk_path) then
    for _, line in ipairs(read_lines(mk_path, 250)) do
      local target = line:match("^([a-zA-Z0-9][%w_%-]*):[^=]")
      if target and target ~= "PHONY" then
        add_unique(tasks, seen, "make " .. target, "make " .. target, root)
      end
    end
  end

  return tasks, root
end

local function execute(cmd, root)
  if type(cmd) ~= "string" or vim.trim(cmd) == "" then
    return
  end
  if vim.bo.buftype == "" and vim.bo.modified and vim.api.nvim_buf_get_name(0) ~= "" then
    pcall(vim.cmd, "silent update")
  end
  last_by_root[root] = { cmd = cmd, cwd = root }
  terminal.run(cmd, root)
end

function M.run(cmd)
  local buf = vim.api.nvim_get_current_buf()
  local root = project.buffer_root(buf)
  if type(cmd) == "string" and vim.trim(cmd) ~= "" then
    execute(vim.trim(cmd), root)
    return
  end

  local tasks = M.discover(buf)
  tasks[#tasks + 1] = { label = "Custom command…", custom = true, cwd = root }

  Snacks.picker.select(tasks, {
    prompt = "Run task (" .. vim.fs.basename(root) .. ")",
    format_item = function(item)
      return item.custom and item.label or (item.label .. "  —  " .. item.cmd)
    end,
  }, function(choice)
    if not choice then
      return
    end
    if choice.custom then
      vim.ui.input({ prompt = "Run command: " }, function(input)
        if input and vim.trim(input) ~= "" then
          execute(vim.trim(input), root)
        end
      end)
      return
    end
    execute(choice.cmd, choice.cwd or root)
  end)
end

function M.run_last()
  local root = project.root()
  local last = last_by_root[root]
  if not last then
    M.run()
    return
  end
  execute(last.cmd, last.cwd or root)
end

function M.setup()
  vim.api.nvim_create_user_command("EditorRun", function(opts)
    M.run(opts.args)
  end, { nargs = "*", desc = "Run project task or current file in bottom terminal" })

  vim.api.nvim_create_user_command("EditorRunLast", M.run_last, {
    desc = "Re-run last project task in bottom terminal",
  })

  vim.keymap.set("n", "<leader>R", function() M.run() end, { desc = "Run task or current file" })
  vim.keymap.set("n", "<leader>cR", M.run_last, { desc = "Re-run last task" })
end

return M
