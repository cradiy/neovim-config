local M = {}
local project = require("editor.project")
local diff_ns = vim.api.nvim_create_namespace("EditorGitReview")

local function digits(line)
  return math.max(3, #tostring(line))
end

local function last_diff_line(diff)
  local last = 0
  for _, block in ipairs(diff.blocks) do
    for _, hunk in ipairs(block.hunks) do
      local positions = vim.list_extend({ hunk.left, hunk.right }, hunk.parents or {})
      for _, pos in ipairs(positions) do
        last = math.max(last, pos.line + pos.count - 1)
      end
    end
  end
  return last
end

local function overlay(col, text, group, wrapped)
  return {
    col = col,
    virt_text = { { text, group } },
    virt_text_pos = "overlay",
    hl_mode = "replace",
    priority = wrapped and 100 or 110,
    virt_text_repeat_linebreak = wrapped,
  }
end

local function append_hunk(rows, block, hunk, width)
  local diff = require("snacks.picker.util.diff")
  local highlight = Snacks.picker.highlight
  local parsed = diff.parse_hunk({ block = block, hunk = hunk })
  local index = diff.build_hunk_index(parsed)
  local gutter = width + 2
  local blank_gutter = string.rep(" ", gutter)
  local num_format = " %" .. width .. "s "

  for i = 1, parsed.len do
    local before, after = index[i][1], index[i][#parsed.versions]
    local conflict = parsed.conflict_markers[i]
    local group, marker = "SnacksDiffContext", " "
    if conflict then
      group, marker = "SnacksDiffConflict", "!"
    elseif after and not before then
      group, marker = "SnacksDiffAdd", "+"
    elseif before and not after then
      group, marker = "SnacksDiffDelete", "-"
    end

    local code = conflict and { { conflict } } or parsed.text[i] or {}
    local line = highlight.indent(code, gutter + 2)
    highlight.insert_hl(line, group)
    line[#line + 1] = overlay(0, blank_gutter, group .. "LineNr", true)
    line[#line + 1] = overlay(0, num_format:format(after or before or ""), group .. "LineNr")
    line[#line + 1] = overlay(gutter, marker .. " ", group)
    if after or before then
      line[#line + 1] = { "", meta = { diff = {
        file = block.file,
        side = after and "right" or "left",
        line = after or before,
        code = parsed.lines[i],
      } } }
    end
    highlight.add_eol(line, group)
    rows[#rows + 1] = line
  end
end

local function render_diff(buf, lines)
  local diff = require("snacks.picker.source.diff").parse(lines)
  local width = digits(last_diff_line(diff))
  local rows = {}

  for _, block in ipairs(diff.blocks) do
    if #block.hunks == 0 then
      -- Keep metadata for changes without text hunks, such as pure renames and binary diffs.
      for i = 2, #block.header do
        rows[#rows + 1] = { { block.header[i], "Comment" } }
      end
    end
    for _, hunk in ipairs(block.hunks) do
      if #rows > 0 then
        rows[#rows + 1] = {}
      end
      append_hunk(rows, block, hunk, width)
    end
  end

  if #rows == 0 then
    rows[1] = { { "No text diff", "Comment" } }
  end
  Snacks.picker.highlight.render(buf, diff_ns, rows)
end

local function preview_change(ctx)
  local item = ctx.item
  local state = require("snacks.picker.source.git").git_status(item.status)
  local path = vim.fn.strtrans(item.file)
  if state.status == "untracked" then
    Snacks.picker.preview.file(ctx)
    if vim.wo[ctx.win].number then
      local width = digits(vim.api.nvim_buf_line_count(ctx.buf))
      ctx.preview:wo({
        signcolumn = "no",
        foldcolumn = "0",
        statuscolumn = ("%%#SnacksDiffContextLineNr# %%%dl %%#NormalFloat#  "):format(width),
      })
    end
    ctx.preview:set_title("Untracked · " .. path)
    return
  end

  local staged = state.staged and not item.preview_worktree
  local both = state.staged and item.status:sub(2, 2) ~= " "
  local title = state.unmerged and "Conflict" or staged and "Staged" or "Working tree"
  ctx.preview:set_title(title .. (both and " [Tab]" or "") .. " · " .. path)

  local cmd = { "git", "--no-pager", "--literal-pathspecs", "diff", "--no-color", "--no-ext-diff" }
  if state.unmerged then
    cmd[#cmd + 1] = "--cc"
  elseif staged then
    cmd[#cmd + 1] = "--cached"
  end
  vim.list_extend(cmd, { "--", item.file })
  if item.rename then
    cmd[#cmd + 1] = item.rename
  end
  local buf = ctx.preview:scratch()
  ctx.preview:wo(ctx.picker.opts.previewers.diff.wo)
  ctx.preview:wo({ statuscolumn = "", foldcolumn = "0" })
  require("snacks.util.job").new(buf, cmd, {
    cwd = item.cwd or ctx.picker:cwd(),
    term = false,
    on_line = function() end,
    on_lines = function(_, lines) render_diff(buf, lines) end,
  })
end

local function switch_diff(picker, item)
  if not item then
    return
  end
  local state = require("snacks.picker.source.git").git_status(item.status)
  if not state.staged or item.status:sub(2, 2) == " " then
    return
  end
  item.preview_worktree = not item.preview_worktree
  picker.preview:show(picker, { force = true })
  picker:update_titles()
end

local function open_changes()
  local root = vim.fs.root(project.root(), ".git")
  if not root then
    vim.notify("No Git repository for this buffer", vim.log.levels.INFO)
    return
  end

  require("editor.tree").focus_editor()
  local keys = {
    ["<Tab>"] = { "switch_git_diff", mode = { "n", "i" }, desc = "Switch staged and working tree diff" },
    ["<c-r>"] = false,
  }
  Snacks.picker.git_status({
    cwd = root,
    title = "Git Changes",
    preview = preview_change,
    actions = { switch_git_diff = switch_diff },
    win = { input = { keys = keys }, list = { keys = keys } },
    confirm = function(picker, item, action)
      if not item then
        return
      end
      local path = Snacks.picker.util.path(item)
      if vim.fn.filereadable(path) == 0 then
        picker:focus("preview", { show = true })
        return
      end
      require("snacks.picker.actions").jump(picker, item, action)
    end,
  })
end

function M.setup()
  local signs = require("gitsigns")
  local marks = {
    add = { text = "▎" },
    change = { text = "▎" },
    delete = { text = "▁" },
    topdelete = { text = "▔" },
    changedelete = { text = "▎" },
  }

  local blame_formatter_mod = require("gitsigns.blame_formatter")
  local function format_blame(name, blame_info)
    local win = vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].buftype ~= "" then
      return {}
    end
    local lnum = vim.api.nvim_win_get_cursor(win)[1] - 1
    if #vim.diagnostic.get(buf, { lnum = lnum }) > 0 then
      return {}
    end

    local text = blame_info.author == "Not Committed Yet"
      and "   Not Committed Yet"
      or blame_formatter_mod.expand_string(
        "   <author>, <author_time:%R> - <summary>",
        name,
        blame_info,
        { self_author_text = "You" }
      )
    local line = vim.api.nvim_buf_get_lines(buf, lnum, lnum + 1, false)[1] or ""
    local occupied = vim.api.nvim_strwidth(line)
    local blame_ns = vim.api.nvim_get_namespaces().gitsigns_blame
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, -1, { lnum, 0 }, { lnum, -1 }, { details = true })) do
      local details = mark[4]
      if details and details.ns_id ~= blame_ns and details.virt_text then
        if details.virt_text_pos == "eol" then
          -- Yield to existing EOL badges (e.g. crates.nvim) so they never jitter.
          return {}
        elseif details.virt_text_pos == "inline" then
          for _, chunk in ipairs(details.virt_text) do
            occupied = occupied + vim.api.nvim_strwidth(chunk[1] or "")
          end
        end
      end
    end

    local wininfo = vim.fn.getwininfo(win)[1]
    local avail = vim.api.nvim_win_get_width(win) - (wininfo and wininfo.textoff or 0) - occupied - 2
    if avail < 16 then
      return {}
    end
    if vim.api.nvim_strwidth(text) > avail then
      local out = text
      while #out > 0 and vim.api.nvim_strwidth(out) > avail - 1 do
        out = vim.fn.strcharpart(out, 0, vim.fn.strchars(out) - 1)
      end
      text = out .. "…"
    end
    return { { text, "GitSignsCurrentLineBlame" } }
  end

  signs.setup({
    signs = marks,
    signs_staged = marks,
    current_line_blame = true,
    current_line_blame_opts = { virt_text_pos = "eol", delay = 350 },
    current_line_blame_formatter = format_blame,
    current_line_blame_formatter_nc = format_blame,
    preview_config = { border = "rounded", row = 1 },
    on_attach = function(buf)
      for key, direction in pairs({ ["]c"] = "next", ["[c"] = "prev" }) do
        vim.keymap.set("n", key, function()
          if vim.wo.diff then
            vim.cmd.normal({ vim.v.count1 .. key, bang = true })
          else
            signs.nav_hunk(direction, { target = "all", foldopen = false, navigation_message = false })
          end
        end, { buffer = buf, desc = direction == "next" and "Next Git change" or "Previous Git change" })
      end
    end,
  })

  vim.api.nvim_create_autocmd("User", {
    group = vim.api.nvim_create_augroup("EditorGitStatus", { clear = true }),
    pattern = "GitSignsUpdate",
    callback = function() vim.cmd.redrawstatus() end,
  })
local conflict_ns = vim.api.nvim_create_namespace("editor_git_conflict")

local function find_conflicts(buf)
  local line_count = vim.api.nvim_buf_line_count(buf)
  if line_count > 10000 then
    return {}
  end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local conflicts = {}
  local i = 1
  while i <= #lines do
    if lines[i]:match("^<<<<<<<") then
      local start_lnum = i
      local base_lnum, mid_lnum, end_lnum
      local j = i + 1
      while j <= #lines do
        local line = lines[j]
        if line:match("^<<<<<<<") then
          break
        elseif not mid_lnum and line:match("^|||||||") then
          base_lnum = j
        elseif not mid_lnum and line:match("^=======$") then
          mid_lnum = j
        elseif mid_lnum and line:match("^>>>>>>>") then
          end_lnum = j
          break
        end
        j = j + 1
      end
      if mid_lnum and end_lnum then
        conflicts[#conflicts + 1] = {
          start = start_lnum,
          base = base_lnum,
          middle = mid_lnum,
          finish = end_lnum,
        }
        i = end_lnum + 1
      else
        i = i + 1
      end
    else
      i = i + 1
    end
  end
  return conflicts
end

local function refresh_conflicts(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return {}
  end
  vim.api.nvim_buf_clear_namespace(buf, conflict_ns, 0, -1)
  local conflicts = find_conflicts(buf)
  for _, c in ipairs(conflicts) do
    local ours_end = (c.base or c.middle) - 1
    vim.api.nvim_buf_set_extmark(buf, conflict_ns, c.start - 1, 0, {
      line_hl_group = "EditorConflictCurrentLabel",
      virt_text = { { "  (gco ours · gct theirs · gcb both · gc0 none)", "EditorConflictHint" } },
      virt_text_pos = "eol",
      priority = 180,
    })
    for l = c.start + 1, ours_end do
      vim.api.nvim_buf_set_extmark(buf, conflict_ns, l - 1, 0, {
        line_hl_group = "EditorConflictCurrent",
        priority = 150,
      })
    end
    if c.base then
      vim.api.nvim_buf_set_extmark(buf, conflict_ns, c.base - 1, 0, {
        line_hl_group = "EditorConflictAncestorLabel",
        priority = 180,
      })
      for l = c.base + 1, c.middle - 1 do
        vim.api.nvim_buf_set_extmark(buf, conflict_ns, l - 1, 0, {
          line_hl_group = "EditorConflictAncestor",
          priority = 150,
        })
      end
    end
    vim.api.nvim_buf_set_extmark(buf, conflict_ns, c.middle - 1, 0, {
      line_hl_group = "EditorConflictSeparator",
      priority = 180,
    })
    for l = c.middle + 1, c.finish - 1 do
      vim.api.nvim_buf_set_extmark(buf, conflict_ns, l - 1, 0, {
        line_hl_group = "EditorConflictIncoming",
        priority = 150,
      })
    end
    vim.api.nvim_buf_set_extmark(buf, conflict_ns, c.finish - 1, 0, {
      line_hl_group = "EditorConflictIncomingLabel",
      priority = 180,
    })
  end
  return conflicts
end

local function jump_conflict(direction)
  local buf = vim.api.nvim_get_current_buf()
  local conflicts = find_conflicts(buf)
  if #conflicts == 0 then
    vim.notify("No merge conflicts in buffer", vim.log.levels.INFO)
    return
  end
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local target
  if direction > 0 then
    for _, c in ipairs(conflicts) do
      if c.start > row then
        target = c
        break
      end
    end
    target = target or conflicts[1]
  else
    for idx = #conflicts, 1, -1 do
      if conflicts[idx].start < row then
        target = conflicts[idx]
        break
      end
    end
    target = target or conflicts[#conflicts]
  end
  vim.api.nvim_win_set_cursor(0, { target.start, 0 })
  vim.cmd("normal! zz")
end

local function resolve_conflict(choice)
  local buf = vim.api.nvim_get_current_buf()
  if not vim.bo[buf].modifiable then
    vim.notify("Buffer is not modifiable", vim.log.levels.WARN)
    return
  end
  local conflicts = find_conflicts(buf)
  if #conflicts == 0 then
    vim.notify("No merge conflicts in buffer", vim.log.levels.INFO)
    return
  end
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local current
  for _, c in ipairs(conflicts) do
    if row >= c.start and row <= c.finish then
      current = c
      break
    end
  end
  if not current then
    vim.notify("Move cursor inside a conflict block (]x / [x)", vim.log.levels.WARN)
    return
  end

  local ours_end = (current.base or current.middle) - 1
  local ours = ours_end >= current.start + 1
    and vim.api.nvim_buf_get_lines(buf, current.start, ours_end, false)
    or {}
  local theirs = current.finish - 1 >= current.middle + 1
    and vim.api.nvim_buf_get_lines(buf, current.middle, current.finish - 1, false)
    or {}

  local replacement = {}
  if choice == "ours" then
    replacement = ours
  elseif choice == "theirs" then
    replacement = theirs
  elseif choice == "both" then
    vim.list_extend(replacement, ours)
    vim.list_extend(replacement, theirs)
  end

  vim.api.nvim_buf_set_lines(buf, current.start - 1, current.finish, false, replacement)
  local remaining = refresh_conflicts(buf)
  if #remaining == 0 then
    vim.notify("All merge conflicts resolved", vim.log.levels.INFO)
  else
    vim.notify(("%d merge conflict%s remaining"):format(#remaining, #remaining == 1 and "" or "s"), vim.log.levels.INFO)
  end
end

local setup_diffview
local diffview_ready = false
local function ensure_diffview()
  if diffview_ready then
    return
  end
  diffview_ready = true
  setup_diffview()
end

local function toggle_diffview()
  ensure_diffview()
  local ok, lib = pcall(require, "diffview.lib")
  if ok and lib.get_current_view() then
    vim.cmd("DiffviewClose")
  else
    vim.cmd("DiffviewOpen")
  end
end

setup_diffview = function()
  local actions = require("diffview.actions")
  require("diffview").setup({
    enhanced_diff_hl = true,
    use_icons = true,
    show_help_hints = true,
    icons = {
      folder_closed = "",
      folder_open = "",
    },
    signs = {
      fold_closed = "",
      fold_open = "",
      done = "✓",
    },
    view = {
      default = {
        layout = "diff2_horizontal",
        winbar_info = true,
      },
      merge_tool = {
        layout = "diff3_mixed",
        disable_diagnostics = true,
        winbar_info = true,
      },
      file_history = {
        layout = "diff2_horizontal",
        winbar_info = true,
      },
    },
    file_panel = {
      listing_style = "tree",
      win_config = {
        position = "left",
        width = math.min(34, math.max(24, math.floor(vim.o.columns * 0.26))),
      },
    },
    file_history_panel = {
      win_config = {
        position = "bottom",
        height = 14,
      },
    },
    hooks = {
      diff_buf_read = function(bufnr)
        vim.opt_local.wrap = false
        pcall(vim.lsp.inlay_hint.enable, false, { bufnr = bufnr })
      end,
    },
    keymaps = {
      view = {
        { "n", "q", "<Cmd>DiffviewClose<CR>", { desc = "Close Diffview" } },
        { "n", "<leader>gco", actions.conflict_choose("ours"), { desc = "Choose ours (Diffview)" } },
        { "n", "<leader>gct", actions.conflict_choose("theirs"), { desc = "Choose theirs (Diffview)" } },
        { "n", "<leader>gcb", actions.conflict_choose("all"), { desc = "Choose both (Diffview)" } },
        { "n", "<leader>gc0", actions.conflict_choose("none"), { desc = "Choose none (Diffview)" } },
      },
      file_panel = {
        { "n", "q", "<Cmd>DiffviewClose<CR>", { desc = "Close Diffview" } },
      },
      file_history_panel = {
        { "n", "q", "<Cmd>DiffviewClose<CR>", { desc = "Close Diffview" } },
      },
    },
  })
end

local function setup_conflicts()
  local group = vim.api.nvim_create_augroup("EditorGitConflicts", { clear = true })
  vim.api.nvim_create_autocmd({ "BufReadPost", "BufEnter", "TextChanged", "TextChangedI", "BufWritePost" }, {
    group = group,
    callback = function(ev)
      if vim.bo[ev.buf].buftype == "" then
        refresh_conflicts(ev.buf)
      end
    end,
  })
end

  -- Keep Leader mappings global so which-key's buffer-local Space trigger takes precedence.
  local map = vim.keymap.set
  map("n", "<leader>gp", signs.preview_hunk, { desc = "Preview Git change" })
  map("n", "<leader>gb", signs.toggle_current_line_blame, { desc = "Toggle line blame" })
  map("n", "<leader>gs", open_changes, { desc = "Git changes in project" })
  map("n", "<leader>gd", toggle_diffview, { desc = "Toggle Diffview" })
  map("n", "<leader>gD", function()
    ensure_diffview()
    vim.cmd("DiffviewClose")
  end, { desc = "Close Diffview" })
  map("n", "<leader>gH", function()
    ensure_diffview()
    vim.cmd("DiffviewFileHistory %")
  end, { desc = "Diffview file history" })
  map("n", "<leader>gL", function()
    ensure_diffview()
    vim.cmd("DiffviewFileHistory")
  end, { desc = "Diffview project history" })
  map("n", "<leader>gl", function() Snacks.picker.git_log({ cwd = project.root() }) end, { desc = "Git log" })
  map("n", "<leader>gf", function() Snacks.picker.git_log_file() end, { desc = "Git file history" })
  map("n", "<leader>gB", function() Snacks.picker.git_branches({ cwd = project.root() }) end, { desc = "Git branches" })
  map("n", "<leader>gS", function() Snacks.picker.git_stash({ cwd = project.root() }) end, { desc = "Git stash" })
  map("n", "<leader>ghs", signs.stage_hunk, { desc = "Stage hunk" })
  map("v", "<leader>ghs", function() signs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") }) end, { desc = "Stage selected hunk" })
  map("n", "<leader>ghr", signs.reset_hunk, { desc = "Reset hunk" })
  map("v", "<leader>ghr", function() signs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") }) end, { desc = "Reset selected hunk" })
  map("n", "<leader>ghS", signs.stage_buffer, { desc = "Stage buffer" })
  map("n", "<leader>ghu", signs.undo_stage_hunk, { desc = "Undo stage hunk" })
  map("n", "<leader>ghR", signs.reset_buffer, { desc = "Reset buffer" })
  map("n", "<leader>ghd", signs.diffthis, { desc = "Diff buffer against index" })
  map("n", "]x", function() jump_conflict(1) end, { desc = "Next merge conflict" })
  map("n", "[x", function() jump_conflict(-1) end, { desc = "Previous merge conflict" })
  map("n", "<leader>gco", function() resolve_conflict("ours") end, { desc = "Conflict: choose ours" })
  map("n", "<leader>gct", function() resolve_conflict("theirs") end, { desc = "Conflict: choose theirs" })
  map("n", "<leader>gcb", function() resolve_conflict("both") end, { desc = "Conflict: choose both" })
  map("n", "<leader>gc0", function() resolve_conflict("none") end, { desc = "Conflict: choose none" })
  map("n", "<leader>gcd", function()
    ensure_diffview()
    vim.cmd("DiffviewOpen")
  end, { desc = "Conflict: open 3-way Diffview" })
  M.resolve_conflict = resolve_conflict
  M.jump_conflict = jump_conflict
  M.refresh_conflicts = refresh_conflicts
  if #vim.api.nvim_list_uis() > 0 then
    vim.defer_fn(ensure_diffview, 180)
  end
  setup_conflicts()
  require("editor.git_status").setup()
end

M.open_changes = open_changes

return M
