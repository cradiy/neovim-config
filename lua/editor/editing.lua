local M = {}

local four_space_filetypes = {
  "c",
  "cpp",
  "java",
  "kotlin",
  "python",
  "rust",
  "wgsl",
}

local close_with_q_filetypes = {
  "PlenaryTestPopup",
  "checkhealth",
  "dbout",
  "gitsigns-blame",
  "grug-far",
  "help",
  "lspinfo",
  "notify",
  "qf",
  "startuptime",
  "tsplayground",
}

function M.setup()
  local map = vim.keymap.set

  -- Move naturally across wrapped screen lines unless a count is given.
  map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true, desc = "Move down" })
  map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true, desc = "Move up" })

  -- Keep search results centered and unfold if needed.
  map("n", "n", "nzzzv", { silent = true, desc = "Next search result" })
  map("n", "N", "Nzzzv", { silent = true, desc = "Previous search result" })

  -- Quick save from any editing mode.
  map({ "i", "x", "n", "s" }, "<C-s>", "<Cmd>w<CR><Esc>", { silent = true, desc = "Save file" })

  -- Keep visual selection when indenting repeatedly.
  map("v", "<", "<gv", { desc = "Indent left and keep selection" })
  map("v", ">", ">gv", { desc = "Indent right and keep selection" })

  -- Window resize shortcuts.
  map("n", "<C-Down>", "<Cmd>resize -2<CR>", { desc = "Decrease window height" })
  map("n", "<C-Left>", "<Cmd>vertical resize -2<CR>", { desc = "Decrease window width" })
  map("n", "<C-Right>", "<Cmd>vertical resize +2<CR>", { desc = "Increase window width" })
  map("n", "<leader>+", "<C-w>+", { desc = "Increase window height" })
  map("n", "<leader>=", "<C-w>=", { desc = "Equalize window sizes" })

  -- Avoid accidental suspend in terminal Neovim.
  map({ "n", "t" }, "<C-z>", "<Nop>", { desc = "Disable suspend" })

  local group = vim.api.nvim_create_augroup("EditorEditing", { clear = true })

  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = four_space_filetypes,
    callback = function(event)
      vim.bo[event.buf].tabstop = 4
      vim.bo[event.buf].softtabstop = 4
      vim.bo[event.buf].shiftwidth = 4
      vim.bo[event.buf].expandtab = true
    end,
  })

  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = close_with_q_filetypes,
    callback = function(event)
      vim.bo[event.buf].buflisted = false
      vim.schedule(function()
        if not vim.api.nvim_buf_is_valid(event.buf) then
          return
        end
        map("n", "q", function()
          pcall(vim.cmd, "close")
          pcall(vim.api.nvim_buf_delete, event.buf, { force = true })
        end, { buffer = event.buf, silent = true, desc = "Close window" })
      end)
    end,
  })

  -- Restore last cursor position when reopening a file.
  vim.api.nvim_create_autocmd("BufReadPost", {
    group = group,
    callback = function(event)
      local exclude = { gitcommit = true, gitrebase = true, commit = true }
      local buf = event.buf
      if vim.bo[buf].buftype ~= "" or exclude[vim.bo[buf].filetype] or vim.b[buf].editor_last_loc then
        return
      end
      vim.b[buf].editor_last_loc = true
      local mark = vim.api.nvim_buf_get_mark(buf, '"')
      local line_count = vim.api.nvim_buf_line_count(buf)
      if mark[1] > 0 and mark[1] <= line_count then
        pcall(vim.api.nvim_win_set_cursor, 0, mark)
      end
    end,
  })

  -- Reload buffers automatically when files change outside Neovim.
  vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave", "BufEnter" }, {
    group = group,
    callback = function()
      if vim.fn.getcmdwintype() == "" then
        pcall(vim.cmd, "checktime")
      end
    end,
  })

  -- Automatically create missing parent directories before saving a file.
  vim.api.nvim_create_autocmd("BufWritePre", {
    group = group,
    callback = function(event)
      if event.match:match("^%w%w+:[\\/][\\/]") then
        return
      end
      local file = vim.uv.fs_realpath(event.match) or event.match
      vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
    end,
  })

  -- Keep splits balanced when the terminal window is resized.
  vim.api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      local current_tab = vim.fn.tabpagenr()
      vim.cmd("tabdo wincmd =")
      vim.cmd("tabnext " .. current_tab)
    end,
  })

  local flash_ready = false
  local function flash()
    local mod = require("flash")
    if not flash_ready then
      flash_ready = true
      mod.setup({})
    end
    return mod
  end
  map({ "n", "x", "o" }, "s", function() flash().jump() end, { desc = "Flash jump" })
  map({ "n", "x", "o" }, "S", function() flash().treesitter() end, { desc = "Flash Treesitter" })
  map("o", "r", function() flash().remote() end, { desc = "Remote Flash" })
  map({ "o", "x" }, "R", function() flash().treesitter_search() end, { desc = "Treesitter Search" })
  map("c", "<C-s>", function() flash().toggle() end, { desc = "Toggle Flash search" })

  require("nvim-autopairs").setup({})
  require("nvim-ts-autotag").setup({
    opts = {
      enable_close = true,
      enable_rename = true,
      enable_close_on_slash = false,
    },
  })
  require("ts-comments").setup({})
  require("mini.move").setup({
    mappings = {
      left = "<M-h>",
      right = "<M-l>",
      down = "<M-j>",
      up = "<M-k>",
      line_left = "<M-h>",
      line_right = "<M-l>",
      line_down = "<M-j>",
      line_up = "<M-k>",
    },
  })
  map("i", "<M-j>", function()
    local line = vim.api.nvim_win_get_cursor(0)[1]
    if line < vim.api.nvim_buf_line_count(0) then
      require("mini.move").move_line("down")
    end
  end, { desc = "Move line down" })
  map("i", "<M-k>", function()
    local line = vim.api.nvim_win_get_cursor(0)[1]
    if line > 1 then
      require("mini.move").move_line("up")
    end
  end, { desc = "Move line up" })

  require("mini.ai").setup({ n_lines = 500 })

  require("mini.surround").setup({
    mappings = {
      add = "gsa",
      delete = "gsd",
      find = "gsf",
      find_left = "gsF",
      highlight = "gsh",
      replace = "gsr",
      update_n_lines = "gsn",
    },
  })

  local hipatterns = require("mini.hipatterns")
  hipatterns.setup({
    highlighters = {
      hex_color = hipatterns.gen_highlighter.hex_color(),
      hex_color_short = {
        pattern = "#%x%x%x%f[^%x]",
        group = function(_, match)
          local r, g, b = match:sub(2, 2), match:sub(3, 3), match:sub(4, 4)
          return hipatterns.compute_hex_color_group("#" .. r .. r .. g .. g .. b .. b, "bg")
        end,
      },
      rgb_color = {
        pattern = "rgba?%(%s*%d+%s*,%s*%d+%s*,%s*%d+[^%)]*%)",
        group = function(_, match)
          local r, g, b = match:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
          r, g, b = tonumber(r), tonumber(g), tonumber(b)
          if not r or r > 255 or g > 255 or b > 255 then
            return nil
          end
          return hipatterns.compute_hex_color_group(("#%02x%02x%02x"):format(r, g, b), "bg")
        end,
      },
    },
  })
  map("n", "<leader>uH", function()
    hipatterns.toggle(0)
  end, { desc = "Toggle color highlights" })

  local grug_ready = false
  map({ "n", "v" }, "<leader>sr", function()
    local grug = require("grug-far")
    if not grug_ready then
      grug_ready = true
      grug.setup({ headerMaxWidth = 80 })
    end
    local ext = vim.bo.buftype == "" and vim.fn.expand("%:e")
    grug.open({
      transient = true,
      prefills = {
        filesFilter = ext and ext ~= "" and "*." .. ext or nil,
      },
    })
  end, { desc = "Search and replace" })
end

return M
