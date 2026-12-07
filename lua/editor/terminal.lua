local M = {}
local project = require("editor.project")

local layouts = {
  bottom = {
    count = 1,
    keys = { "<C-/>", "<C-_>" },
    desc = "Toggle bottom terminal",
    win = {
      position = "bottom",
      height = 0.4,
      stack = false,
      wo = {
        winbar = "",
        winhighlight = "Normal:EditorTerminal,NormalNC:EditorTerminal",
      },
    },
  },
  float = {
    count = 2,
    keys = { [[<C-\>]] },
    desc = "Toggle floating terminal",
    win = {
      position = "float",
      width = 0.82,
      max_width = 144,
      height = 0.72,
      border = "rounded",
      backdrop = 55,
      title_pos = "center",
      footer = " Ctrl+] Normal · Ctrl+\\ Hide · exit Close ",
      footer_pos = "center",
      wo = {
        winblend = 0,
        winhighlight = "Normal:EditorTerminal,NormalNC:EditorTerminal,FloatBorder:EditorConfirmBorder,FloatTitle:FloatTitle,FloatFooter:EditorConfirmTitle",
      },
    },
  },
}

local function close_on_exit(terminal)
  local buf = terminal.buf
  if vim.bo[buf].buftype == "terminal" then
    return
  end

  -- The buffer can outlive its window, so watch the job from the buffer.
  vim.api.nvim_create_autocmd("TermClose", {
    buffer = buf,
    once = true,
    callback = function()
      local status = vim.v.event.status
      vim.schedule(function()
        if terminal.buf == buf then
          terminal:close()
          if status > 0 then
            vim.notify(("Terminal exited with status %d"):format(status), vim.log.levels.WARN)
          end
        end
      end)
    end,
  })
end

local function toggle(layout, shell, window_keys)
  local root = project.root()
  local win_opts = vim.tbl_deep_extend("force", {
    bo = { bufhidden = "hide", buflisted = false },
    b = { editor_project_root = root },
    on_buf = close_on_exit,
    keys = window_keys,
  }, layout.win)
  local name = vim.fs.basename(root)
  if layout.win.position == "float" then
    win_opts.title = "  Terminal · " .. name .. " "
  else
    local label = name:gsub("%%", "%%%%")
    win_opts.wo = vim.tbl_extend("force", win_opts.wo or {}, {
      winbar = "%#EditorTerminalBar#  Terminal · " .. label .. "%=%#EditorTerminalBarMeta# Ctrl+] Normal · Ctrl+/ Hide ",
    })
  end
  local terminal, created = Snacks.terminal.get(nil, {
    cwd = root,
    count = layout.count, -- Snacks uses this ID to distinguish sessions at the same cwd.
    shell = shell,
    auto_close = false,
    win = win_opts,
  })
  if not created then
    local visible_here = terminal:on_current_tab()
    terminal:hide()
    if not visible_here then
      terminal:show()
    end
  end
end

function M.setup(opts)
  opts = opts or {}
  local window_keys = {}
  for name, layout in pairs(layouts) do
    local shell = (opts[name] or {}).shell or opts.shell
    local function open_or_hide()
      toggle(layout, shell, window_keys)
    end
    for _, key in ipairs(layout.keys) do
      vim.keymap.set({ "n", "i" }, key, open_or_hide, { desc = layout.desc })
      window_keys[key] = { open_or_hide, mode = { "n", "t" }, desc = layout.desc }
    end
    if name == "float" then
      vim.keymap.set("n", "<leader>t", open_or_hide, { desc = layout.desc })
    end
  end
  vim.keymap.set("t", "<C-]>", [[<C-\><C-n>]], { desc = "Terminal normal mode" })
end

return M
