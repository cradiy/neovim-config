local M = {}
local git_status = require("editor.git_status")

local function open_dashboard_if_empty(win)
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[b].buflisted and vim.api.nvim_buf_get_name(b) ~= "" then
      return
    end
  end
  local cur = vim.api.nvim_win_get_buf(win)
  if vim.bo[cur].buftype ~= "" or vim.api.nvim_buf_get_name(cur) ~= "" or vim.bo[cur].modified then
    return
  end
  if vim.api.nvim_buf_line_count(cur) > 1 or (vim.api.nvim_buf_get_lines(cur, 0, 1, false)[1] or "") ~= "" then
    return
  end
  local saved_wo = {
    number = vim.wo[win].number,
    relativenumber = vim.wo[win].relativenumber,
    cursorline = vim.wo[win].cursorline,
    signcolumn = vim.wo[win].signcolumn,
    statuscolumn = vim.wo[win].statuscolumn,
    winhighlight = vim.wo[win].winhighlight,
    foldmethod = vim.wo[win].foldmethod,
    sidescrolloff = vim.wo[win].sidescrolloff,
  }
  local dash_buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_win_set_buf(win, dash_buf)
  pcall(vim.api.nvim_buf_delete, cur, { force = true })
  Snacks.dashboard.open({ buf = dash_buf, win = win })
  vim.api.nvim_create_autocmd("BufWinLeave", {
    buffer = dash_buf,
    once = true,
    callback = function()
      vim.schedule(function()
        if not vim.api.nvim_win_is_valid(win) then
          return
        end
        local next_buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[next_buf].filetype == "snacks_dashboard" then
          return
        end
        for k, v in pairs(saved_wo) do
          pcall(vim.api.nvim_set_option_value, k, v, { scope = "local", win = win })
        end
      end)
    end,
  })
end

local function close(buf)
  local win = vim.api.nvim_get_current_win()
  Snacks.bufdelete(buf)
  vim.schedule(function()
    open_dashboard_if_empty(win)
  end)
end

function M.setup()
  local bufferline = require("bufferline")
  local tree = require("editor.tree")
  local theme = require("editor.theme")

  local function configure_bufferline()
    local colors = theme.palette()
    bufferline.setup({
    options = {
      always_show_bufferline = false,
      diagnostics = "nvim_lsp",
      diagnostics_indicator = function(_, _, diag)
        local ret = (diag.error and (" " .. diag.error .. " ") or "")
          .. (diag.warning and (" " .. diag.warning) or "")
        return vim.trim(ret)
      end,
      show_tab_indicators = true,
      show_buffer_close_icons = false,
      show_close_icon = false,
      groups = {
        items = {
          bufferline.groups.builtin.pinned:with({ icon = " 󰐃" }),
        },
      },
      right_mouse_command = false,
      close_command = close,
      left_mouse_command = function(buf)
        tree.focus_editor()
        vim.cmd.buffer(buf)
      end,
      get_element_icon = function(element)
        local name = vim.fs.basename(element.path or "")
        local icon, highlight = MiniIcons.get(element.directory and "directory" or "file", name)
        local repo = git_status.for_path(element.path or "")
        local mark = repo and repo.files[element.path]
        if mark then
          return icon .. " " .. mark.symbol, mark.group
        end
        return icon, highlight
      end,
      indicator = { style = "icon", icon = "▎" },
      separator_style = { " ", " " },
      modified_icon = "●",
      max_name_length = 24,
      offsets = {
        {
          filetype = "editor_tree",
          text = tree.tabline_header,
          text_align = "left",
          highlight = "EditorSidebarTitle",
          separator = true,
        },
      },
    },
    highlights = {
      fill = { bg = colors.mantle },
      background = { fg = colors.overlay0, bg = colors.mantle },
      buffer_visible = { fg = colors.overlay1, bg = colors.base, italic = false },
      buffer_selected = { fg = colors.text, bg = colors.tab_active, bold = true, italic = false },
      indicator_selected = { fg = colors.blue, bg = colors.tab_active },
      indicator_visible = { fg = colors.surface1, bg = colors.base },
      modified = { fg = colors.yellow, bg = colors.mantle },
      modified_visible = { fg = colors.yellow, bg = colors.base },
      modified_selected = { fg = colors.yellow, bg = colors.tab_active },
      duplicate = { fg = colors.overlay0, bg = colors.mantle, italic = false },
      duplicate_visible = { fg = colors.overlay1, bg = colors.base, italic = false },
      duplicate_selected = { fg = colors.overlay1, bg = colors.tab_active, italic = false },
      diagnostic = { fg = colors.overlay0, bg = colors.mantle },
      diagnostic_visible = { fg = colors.overlay1, bg = colors.base },
      diagnostic_selected = { fg = colors.text, bg = colors.tab_active, bold = true },
      error = { fg = colors.red, bg = colors.mantle },
      error_visible = { fg = colors.red, bg = colors.base },
      error_selected = { fg = colors.red, bg = colors.tab_active, bold = true },
      error_diagnostic = { fg = colors.red, bg = colors.mantle },
      error_diagnostic_visible = { fg = colors.red, bg = colors.base },
      error_diagnostic_selected = { fg = colors.red, bg = colors.tab_active, bold = true },
      warning = { fg = colors.yellow, bg = colors.mantle },
      warning_visible = { fg = colors.yellow, bg = colors.base },
      warning_selected = { fg = colors.yellow, bg = colors.tab_active, bold = true },
      warning_diagnostic = { fg = colors.yellow, bg = colors.mantle },
      warning_diagnostic_visible = { fg = colors.yellow, bg = colors.base },
      warning_diagnostic_selected = { fg = colors.yellow, bg = colors.tab_active, bold = true },
      offset_separator = { fg = colors.surface1, bg = colors.mantle },
      trunc_marker = { fg = colors.overlay1, bg = colors.mantle },
      tab = { fg = colors.overlay0, bg = colors.mantle },
      tab_selected = { fg = colors.blue, bg = colors.tab_active, bold = true },
      tab_separator = { fg = colors.mantle, bg = colors.mantle },
      pick = { fg = colors.orange, bg = colors.mantle, bold = true },
      pick_visible = { fg = colors.orange, bg = colors.base, bold = true },
      pick_selected = { fg = colors.orange, bg = colors.tab_active, bold = true },
    },
  })
  end

  configure_bufferline()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("EditorBufferlineTheme", { clear = true }),
    callback = function()
      vim.schedule(configure_bufferline)
    end,
  })

  vim.keymap.set("n", "<leader>bb", function()
    tree.focus_editor()
    vim.cmd("BufferLinePick")
  end, { desc = "Pick buffer" })

  vim.keymap.set("n", "H", function()
    tree.focus_editor()
    bufferline.cycle(-1)
  end, { desc = "Previous buffer" })
  vim.keymap.set("n", "L", function()
    tree.focus_editor()
    bufferline.cycle(1)
  end, { desc = "Next buffer" })
  vim.keymap.set("n", "[b", function()
    tree.focus_editor()
    bufferline.cycle(-1)
  end, { desc = "Previous buffer" })
  vim.keymap.set("n", "]b", function()
    tree.focus_editor()
    bufferline.cycle(1)
  end, { desc = "Next buffer" })
  vim.keymap.set("n", "[B", "<Cmd>BufferLineMovePrev<CR>", { desc = "Move buffer left" })
  vim.keymap.set("n", "]B", "<Cmd>BufferLineMoveNext<CR>", { desc = "Move buffer right" })
  vim.keymap.set("n", "<leader>bd", function()
    tree.focus_editor()
    close(vim.api.nvim_get_current_buf())
  end, { desc = "Close buffer" })
  vim.keymap.set("n", "<leader>bp", "<Cmd>BufferLineTogglePin<CR>", { desc = "Pin buffer" })
  vim.keymap.set("n", "<leader>bP", "<Cmd>BufferLineGroupClose ungrouped<CR>", { desc = "Close non-pinned buffers" })
  vim.keymap.set("n", "<leader>bl", "<Cmd>BufferLineCloseLeft<CR>", { desc = "Close buffers to the left" })
  vim.keymap.set("n", "<leader>br", "<Cmd>BufferLineCloseRight<CR>", { desc = "Close buffers to the right" })
end

return M
