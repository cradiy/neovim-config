local M = {}

local prose_filetypes = {
  markdown = true,
  typst = true,
  html = true,
  latex = true,
  yaml = true,
}

local function toggle_markdown_render()
  local bufnr = vim.api.nvim_get_current_buf()
  local ft = vim.bo[bufnr].filetype
  if not prose_filetypes[ft] then
    vim.notify("Open a Markdown/prose buffer to toggle rendering", vim.log.levels.INFO)
    return
  end

  local state = require("markview.state").get_buffer_state(bufnr, false)
  local was_enabled = state and state.enable or false
  if state then
    require("markview.commands").toggle(bufnr)
  else
    require("markview.commands").attach(bufnr)
    require("markview.commands").enable(bufnr)
  end

  local next_state = require("markview.state").get_buffer_state(bufnr, false)
  local enabled = next_state and next_state.enable or (not was_enabled)

  if not enabled then
    if package.loaded["snacks.image"] then
      pcall(Snacks.image.doc.hover_close)
      pcall(Snacks.image.placement.clean, bufnr)
    end
    pcall(vim.api.nvim_del_augroup_by_name, "snacks.image.inline." .. bufnr)
    pcall(vim.api.nvim_del_augroup_by_name, "snacks.image.doc." .. bufnr)
    vim.b[bufnr].snacks_image_attached = false
    vim.notify("Markdown render: OFF", vim.log.levels.INFO, { title = "Markview" })
  else
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(bufnr) and package.loaded["snacks.image"] then
        Snacks.image.doc.attach(bufnr)
      end
    end)
    vim.notify("Markdown render: ON", vim.log.levels.INFO, { title = "Markview" })
  end
end

local function toggle_markdown_hybrid()
  local bufnr = vim.api.nvim_get_current_buf()
  if not prose_filetypes[vim.bo[bufnr].filetype] then
    vim.notify("Open a Markdown/prose buffer to toggle hybrid mode", vim.log.levels.INFO)
    return
  end
  require("markview.commands").hybridToggle(bufnr)
  local state = require("markview.state").get_buffer_state(bufnr, false)
  local hybrid = state and state.hybrid_mode or false
  vim.notify("Markdown hybrid mode: " .. (hybrid and "ON" or "OFF"), vim.log.levels.INFO, { title = "Markview" })
end

local function apply_markview_theme()
  local c = require("editor.theme").palette()
  if not c or not c.base then
    return
  end
  local blend = require("tokyonight.util").blend
  local tones = { c.blue, c.cyan, c.magenta, c.green, c.orange, c.yellow }
  for idx, tone in ipairs(tones) do
    local bg = blend(tone, 0.14, c.base)
    vim.api.nvim_set_hl(0, "MarkviewPalette" .. idx, { fg = tone, bg = bg, bold = true })
    vim.api.nvim_set_hl(0, "MarkviewPalette" .. idx .. "Fg", { fg = tone, bold = true })
    vim.api.nvim_set_hl(0, "MarkviewPalette" .. idx .. "Bg", { bg = bg })
    vim.api.nvim_set_hl(0, "MarkviewPalette" .. idx .. "Sign", { fg = tone })
  end
  vim.api.nvim_set_hl(0, "MarkviewCode", { bg = c.mantle })
  vim.api.nvim_set_hl(0, "MarkviewCodeInfo", { fg = c.overlay1, bg = c.mantle, italic = true })
  vim.api.nvim_set_hl(0, "MarkviewInlineCode", { fg = c.cyan, bg = c.surface0 })
  vim.api.nvim_set_hl(0, "MarkviewTableHeader", { fg = c.blue, bold = true })
  vim.api.nvim_set_hl(0, "MarkviewTableBorder", { fg = c.surface2 })
  vim.api.nvim_set_hl(0, "MarkviewBlockQuoteDefault", { fg = c.overlay1, italic = true })
end

function M.setup()
  local todo = require("todo-comments")
  todo.setup({
    signs = true,
    keywords = {
      FIX = { icon = " ", color = "error", alt = { "FIXME", "BUG", "FIXIT", "ISSUE" } },
      TODO = { icon = " ", color = "info" },
      HACK = { icon = " ", color = "warning" },
      WARN = { icon = " ", color = "warning", alt = { "WARNING", "XXX" } },
      PERF = { icon = " ", alt = { "OPTIM", "PERFORMANCE", "OPTIMIZE" } },
      NOTE = { icon = " ", color = "hint", alt = { "INFO" } },
      TEST = { icon = "⏲ ", color = "test", alt = { "TESTING", "PASSED", "FAILED" } },
    },
    highlight = {
      before = "",
      keyword = "wide_bg",
      after = "fg",
    },
  })

  local map = vim.keymap.set
  map("n", "]t", todo.jump_next, { desc = "Next TODO comment" })
  map("n", "[t", todo.jump_prev, { desc = "Previous TODO comment" })
  map("n", "<leader>st", function()
    Snacks.picker.todo_comments()
  end, { desc = "Search TODO comments" })

  require("markview").setup({
    preview = {
      filetypes = { "markdown", "typst", "html", "latex", "yaml" },
      ignore_buftypes = { "nofile" },
    },
    markdown_inline = {
      images = {
        enable = false,
      },
    },
  })
  apply_markview_theme()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("EditorMarkviewTheme", { clear = true }),
    callback = function()
      vim.schedule(apply_markview_theme)
    end,
  })

  map("n", "<leader>mp", toggle_markdown_render, { desc = "Toggle Markdown render" })
  map("n", "<leader>um", toggle_markdown_render, { desc = "Toggle Markdown render" })
  map("n", "<leader>mh", toggle_markdown_hybrid, { desc = "Toggle Markdown hybrid mode" })
end

return M
