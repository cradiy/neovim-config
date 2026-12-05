local M = {}

local api = vim.api
local ns = api.nvim_create_namespace("editor_pack")
local HEADER_ROWS = 3

local state = {
  win = nil,
  buf = nil,
  items = {},
  selected = {},
  status = {},
  tags = {},
  checking = false,
  check_done = 0,
  check_total = 0,
  check_gen = 0,
  pending_ts_update = false,
}

local function lockfile_path()
  return vim.fs.joinpath(vim.fn.stdpath("config"), "nvim-pack-lock.json")
end

local function short_rev(rev)
  if type(rev) ~= "string" or rev == "" then
    return "-------"
  end
  return rev:sub(1, 7)
end

local function format_version(version)
  if not version then
    return "default"
  end
  if type(version) == "string" then
    return version
  end
  local s = tostring(version)
  local major, next_major = s:match("^(%d+)%.0%.0 %- (%d+)%.0%.0$")
  if major and tonumber(next_major) == tonumber(major) + 1 then
    return major .. ".*"
  end
  return s
end

local function fit_text(text, width)
  if width <= 0 then
    return ""
  end
  if vim.fn.strdisplaywidth(text) <= width then
    return text
  end
  if width == 1 then
    return "…"
  end
  local out = text
  while #out > 0 and vim.fn.strdisplaywidth(out) > width - 1 do
    out = out:sub(1, #out - 1)
  end
  return out .. "…"
end

local function pad_right(text, width)
  local fitted = fit_text(text, width)
  local w = vim.fn.strdisplaywidth(fitted)
  if w < width then
    return fitted .. string.rep(" ", width - w)
  end
  return fitted
end

local function run_git(path, args, callback)
  vim.system(vim.list_extend({ "git", "-c", "gc.auto=0" }, args), { cwd = path, text = true }, function(res)
    vim.schedule(function()
      callback(res)
    end)
  end)
end

local function load_items()
  local ok, list = pcall(vim.pack.get, nil, { info = false })
  if not ok or type(list) ~= "table" then
    return {}
  end

  local active, inactive = {}, {}
  for _, p in ipairs(list) do
    local item = {
      name = p.spec.name,
      src = p.spec.src,
      version = p.spec.version,
      version_label = format_version(p.spec.version),
      rev = p.rev or "",
      path = p.path,
      active = p.active,
    }
    if item.active then
      active[#active + 1] = item
    else
      inactive[#inactive + 1] = item
    end
  end

  table.sort(active, function(a, b)
    return a.name:lower() < b.name:lower()
  end)
  table.sort(inactive, function(a, b)
    return a.name:lower() < b.name:lower()
  end)

  local items = {}
  vim.list_extend(items, active)
  vim.list_extend(items, inactive)

  local existing = {}
  for _, item in ipairs(items) do
    existing[item.name] = true
  end
  for name in pairs(state.selected) do
    if not existing[name] then
      state.selected[name] = nil
    end
  end
  return items
end

local function active_names()
  local names = {}
  for _, item in ipairs(load_items()) do
    if item.active then
      names[#names + 1] = item.name
    end
  end
  return names
end

local function inactive_names()
  local names = {}
  for _, item in ipairs(load_items()) do
    if not item.active then
      names[#names + 1] = item.name
    end
  end
  return names
end

local function is_open()
  return state.win ~= nil and state.win:valid() and state.buf ~= nil and api.nvim_buf_is_valid(state.buf)
end

local function current_item()
  if not is_open() then
    return nil
  end
  local row = api.nvim_win_get_cursor(state.win.win)[1]
  return state.items[row - HEADER_ROWS]
end

local function clamp_cursor()
  if not is_open() or #state.items == 0 then
    return
  end
  local row = api.nvim_win_get_cursor(state.win.win)[1]
  local min_row = HEADER_ROWS + 1
  local max_row = HEADER_ROWS + #state.items
  if row < min_row then
    api.nvim_win_set_cursor(state.win.win, { min_row, 0 })
  elseif row > max_row then
    api.nvim_win_set_cursor(state.win.win, { max_row, 0 })
  end
end

local function count_selected()
  local n = 0
  for _, v in pairs(state.selected) do
    if v then
      n = n + 1
    end
  end
  return n
end

local function render()
  if not is_open() then
    return
  end

  local buf = state.buf
  local win = state.win.win
  local width = math.max(54, api.nvim_win_get_width(win))

  local active_count, unused_count, outdated_count = 0, 0, 0
  for _, item in ipairs(state.items) do
    if item.active then
      active_count = active_count + 1
      local st = state.status[item.name]
      if st and st.state == "outdated" then
        outdated_count = outdated_count + 1
      end
    else
      unused_count = unused_count + 1
    end
  end
  local sel_count = count_selected()

  local lines = {}
  local hl_specs = {}
  local right_marks = {}

  local function push_seg(chunks, row, text, group)
    local col = #table.concat(chunks)
    chunks[#chunks + 1] = text
    if group then
      hl_specs[#hl_specs + 1] = { row - 1, col, col + #text, group }
    end
  end

  -- Row 1: Summary bar
  local s1 = {}
  push_seg(s1, 1, "  ● ", "EditorPackActive")
  push_seg(s1, 1, ("%d active"):format(active_count), "EditorPackHeader")
  if unused_count > 0 then
    push_seg(s1, 1, "   ○ ", "EditorPackUnused")
    push_seg(s1, 1, ("%d unused"):format(unused_count), "EditorPackUnused")
  end
  if outdated_count > 0 then
    push_seg(s1, 1, "   󰚰 ", "EditorPackOutdated")
    push_seg(s1, 1, ("%d updates"):format(outdated_count), "EditorPackOutdated")
  end
  if sel_count > 0 then
    push_seg(s1, 1, "   󰄲 ", "EditorPackSelected")
    push_seg(s1, 1, ("%d selected"):format(sel_count), "EditorPackSelected")
  end
  lines[1] = table.concat(s1)

  if state.checking then
    right_marks[1] = {
      { ("󰑐 checking %d/%d  "):format(state.check_done, state.check_total), "EditorPackOutdated" },
    }
  else
    local lock_short = vim.fn.fnamemodify(lockfile_path(), ":t")
    right_marks[1] = {
      { "󰌾 " .. lock_short .. "  ", "EditorPackMuted" },
    }
  end

  -- Column sizing
  local rev_col = width >= 80 and 16 or 15
  local spec_col = width >= 84 and 11 or 8
  local name_col = math.max(20, math.min(28, width - rev_col - spec_col - 22))

  -- Row 2: Table column header
  local s2 = {}
  push_seg(s2, 2, "  ", nil)
  push_seg(s2, 2, "    ", nil)
  push_seg(s2, 2, pad_right("PLUGIN", name_col), "EditorPackMuted")
  push_seg(s2, 2, "  ", nil)
  push_seg(s2, 2, pad_right("LOCKED REV", rev_col), "EditorPackMuted")
  push_seg(s2, 2, "  ", nil)
  push_seg(s2, 2, pad_right("TRACK", spec_col), "EditorPackMuted")
  lines[2] = table.concat(s2)
  right_marks[2] = { { "STATUS  ", "EditorPackMuted" } }

  -- Row 3: Subtle separator
  lines[3] = "  " .. string.rep("─", math.max(10, width - 4))
  hl_specs[#hl_specs + 1] = { 2, 0, #lines[3], "EditorPackDivider" }

  -- Plugin rows
  for idx, item in ipairs(state.items) do
    local row = HEADER_ROWS + idx
    local is_sel = state.selected[item.name] == true
    local st = state.status[item.name]
    local chunks = {}

    push_seg(chunks, row, "  ", nil)
    if is_sel then
      push_seg(chunks, row, "󰄲 ", "EditorPackCheckOn")
    else
      push_seg(chunks, row, "󰄱 ", "EditorPackCheckOff")
    end

    local dot, dot_hl
    if not item.active then
      dot, dot_hl = "○ ", "EditorPackUnused"
    elseif st and st.state == "outdated" then
      dot, dot_hl = "󰚰 ", "EditorPackOutdated"
    elseif st and st.state == "error" then
      dot, dot_hl = " ", "EditorPackError"
    else
      dot, dot_hl = "● ", "EditorPackActive"
    end
    push_seg(chunks, row, dot, dot_hl)

    local name_hl = not item.active and "EditorPackUnused"
      or (is_sel and "EditorPackSelected" or "EditorPackName")
    push_seg(chunks, row, pad_right(item.name, name_col), name_hl)
    push_seg(chunks, row, "  ", nil)

    local tag = state.tags[item.name]
    local rev_text = short_rev(item.rev)
    if tag and tag ~= "" then
      rev_text = rev_text .. " " .. tag
    end
    push_seg(chunks, row, pad_right(rev_text, rev_col), "EditorPackRev")
    push_seg(chunks, row, "  ", nil)

    local spec_hl = item.version and "EditorPackVersion" or "EditorPackMuted"
    push_seg(chunks, row, pad_right(item.version_label, spec_col), spec_hl)

    lines[row] = table.concat(chunks)

    if not item.active then
      right_marks[row] = { { "unused  ", "EditorPackUnused" } }
    elseif st and st.state == "checking" then
      right_marks[row] = { { "checking…  ", "EditorPackMuted" } }
    elseif st and st.state == "outdated" then
      right_marks[row] = { { ("↑ %s  "):format(st.label or "update"), "EditorPackOutdated" } }
    elseif st and st.state == "latest" then
      right_marks[row] = { { "✓ latest  ", "EditorPackActive" } }
    elseif st and st.state == "error" then
      right_marks[row] = { { "✗ error  ", "EditorPackError" } }
    else
      right_marks[row] = { { "locked  ", "EditorPackMuted" } }
    end
  end

  if #state.items == 0 then
    lines[HEADER_ROWS + 1] = "  No plugins managed by vim.pack."
    hl_specs[#hl_specs + 1] = { HEADER_ROWS, 0, #lines[HEADER_ROWS + 1], "EditorPackMuted" }
  end

  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, h in ipairs(hl_specs) do
    api.nvim_buf_set_extmark(buf, ns, h[1], h[2], {
      end_col = h[3],
      hl_group = h[4],
    })
  end
  for row, virt in pairs(right_marks) do
    api.nvim_buf_set_extmark(buf, ns, row - 1, 0, {
      virt_text = virt,
      virt_text_pos = "right_align",
      hl_mode = "combine",
    })
  end

  clamp_cursor()
end

local function fetch_local_tags(items)
  for _, item in ipairs(items) do
    if item.path and vim.uv.fs_stat(item.path) then
      run_git(item.path, { "tag", "--points-at", "HEAD" }, function(res)
        if res.code ~= 0 then
          return
        end
        local first = vim.trim(res.stdout or ""):match("^[^\n]+")
        if first and first ~= "" and state.tags[item.name] ~= first then
          state.tags[item.name] = first
          if is_open() then
            render()
          end
        end
      end)
    end
  end
end

local function refresh_data(keep_status)
  if not keep_status then
    state.status = {}
  end
  state.items = load_items()
  fetch_local_tags(state.items)
  render()
end

local function resolve_semver_update(item, done)
  run_git(item.path, { "tag", "--list", "--sort=-v:refname" }, function(res)
    if res.code ~= 0 then
      done({ state = "error", detail = vim.trim(res.stderr or "git tag failed") })
      return
    end
    local best_tag, best_ver
    for tag in vim.gsplit(res.stdout or "", "\n", { trimempty = true }) do
      local parsed = vim.version.parse(tag, { strict = true })
      if parsed and item.version:has(parsed) and (not best_ver or parsed > best_ver) then
        best_tag, best_ver = tag, parsed
      end
    end
    if not best_tag then
      done({ state = "latest" })
      return
    end
    run_git(item.path, { "rev-list", "-1", best_tag }, function(r2)
      if r2.code ~= 0 then
        done({ state = "error", detail = vim.trim(r2.stderr or "rev-list failed") })
        return
      end
      local target_sha = vim.trim(r2.stdout or "")
      if target_sha == "" or target_sha == item.rev then
        done({ state = "latest" })
      else
        done({ state = "outdated", label = best_tag, target = target_sha })
      end
    end)
  end)
end

local function resolve_branch_update(item, done)
  local function count_against(ref)
    run_git(item.path, { "rev-list", "--count", "HEAD.." .. ref }, function(res)
      if res.code ~= 0 then
        done({ state = "error", detail = vim.trim(res.stderr or "rev-list failed") })
        return
      end
      local behind = tonumber(vim.trim(res.stdout or "")) or 0
      if behind > 0 then
        done({ state = "outdated", label = ("+%d"):format(behind), behind = behind, ref = ref })
      else
        done({ state = "latest" })
      end
    end)
  end

  if type(item.version) == "string" then
    run_git(item.path, { "rev-parse", "--verify", "origin/" .. item.version }, function(res)
      if res.code == 0 then
        count_against("origin/" .. item.version)
      else
        count_against(item.version)
      end
    end)
  else
    run_git(item.path, { "rev-parse", "--abbrev-ref", "origin/HEAD" }, function(res)
      if res.code ~= 0 then
        done({ state = "error", detail = vim.trim(res.stderr or "origin/HEAD missing") })
        return
      end
      count_against(vim.trim(res.stdout or ""))
    end)
  end
end

local function check_updates()
  if state.checking then
    vim.notify("Already checking plugin updates…", vim.log.levels.INFO)
    return
  end

  local queue = {}
  for _, item in ipairs(state.items) do
    if item.active and item.path and vim.uv.fs_stat(item.path) then
      queue[#queue + 1] = item
      state.status[item.name] = { state = "checking" }
    end
  end

  if #queue == 0 then
    vim.notify("No active plugins to check.", vim.log.levels.WARN)
    return
  end

  state.checking = true
  state.check_done = 0
  state.check_total = #queue
  state.check_gen = state.check_gen + 1
  local gen = state.check_gen
  render()

  local idx = 1
  local running = 0
  local max_parallel = 6

  local function finish_one(name, result)
    if gen ~= state.check_gen then
      return
    end
    state.status[name] = result
    state.check_done = state.check_done + 1
    running = running - 1
    if state.check_done >= state.check_total then
      state.checking = false
      local outdated = 0
      for _, it in ipairs(queue) do
        local st = state.status[it.name]
        if st and st.state == "outdated" then
          outdated = outdated + 1
        end
      end
      if outdated > 0 then
        vim.notify(("Found updates for %d plugin%s. Press u/U to update."):format(outdated, outdated == 1 and "" or "s"), vim.log.levels.INFO)
      else
        vim.notify("All plugins are up to date.", vim.log.levels.INFO)
      end
    end
    if is_open() then
      render()
    end
  end

  local function pump()
    if gen ~= state.check_gen then
      return
    end
    while running < max_parallel and idx <= #queue do
      local item = queue[idx]
      idx = idx + 1
      running = running + 1
      run_git(item.path, { "fetch", "--quiet", "--tags", "--force", "origin" }, function(res)
        if gen ~= state.check_gen then
          return
        end
        if res.code ~= 0 then
          finish_one(item.name, { state = "error", detail = vim.trim(res.stderr or "git fetch failed") })
          pump()
          return
        end
        local on_done = function(result)
          finish_one(item.name, result)
          pump()
        end
        if type(item.version) == "table" and pcall(item.version.has, item.version, "1") then
          resolve_semver_update(item, on_done)
        else
          resolve_branch_update(item, on_done)
        end
      end)
    end
  end

  pump()
end

local function close()
  if state.win and state.win:valid() then
    state.win:close()
  end
  state.win = nil
  state.buf = nil
end

local function selected_or_cursor_names(only_active)
  local chosen = {}
  for _, item in ipairs(state.items) do
    if state.selected[item.name] and (not only_active or item.active) then
      chosen[#chosen + 1] = item.name
    end
  end
  if #chosen > 0 then
    return chosen
  end
  local cur = current_item()
  if cur and (not only_active or cur.active) then
    return { cur.name }
  end
  return {}
end

local function run_pack_update(names, opts, on_complete)
  opts = opts or {}
  if names and #names == 0 then
    vim.notify("No plugins selected to update.", vim.log.levels.WARN)
    return
  end
  if is_open() then
    close()
  end
  vim.schedule(function()
    local ok, err = pcall(vim.pack.update, names, opts)
    if not ok then
      state.pending_ts_update = false
      vim.notify("Plugin update failed: " .. tostring(err), vim.log.levels.ERROR)
      return
    end
    if on_complete then
      on_complete()
    end
  end)
end

local function show_details(item)
  if not item then
    return
  end
  local snacks = require("snacks")
  local st = state.status[item.name]
  local status_line = not item.active and "unused (not listed in init.lua)"
    or (st and st.state == "outdated" and ("update available (%s)"):format(st.label or "newer"))
    or (st and st.state == "latest" and "up to date")
    or (st and st.state == "error" and ("check failed: " .. (st.detail or "unknown")))
    or "locked to nvim-pack-lock.json"

  local base_lines = {
    "  Name      " .. item.name,
    "  Status    " .. status_line,
    "  Revision  " .. (item.rev ~= "" and item.rev or "unknown"),
    "  Track     " .. item.version_label,
    "  Source    " .. item.src,
    "  Path      " .. vim.fn.fnamemodify(item.path, ":~"),
    "",
    "  Recent commits:",
  }

  local detail_win = snacks.win({
    title = (" 󰏗 %s "):format(item.name),
    title_pos = "left",
    footer = " o Open Repo · u Update · q Close ",
    footer_pos = "center",
    border = "rounded",
    width = math.min(82, math.max(54, math.floor(vim.o.columns * 0.72))),
    height = 16,
    backdrop = 45,
    bo = {
      buftype = "nofile",
      bufhidden = "wipe",
      swapfile = false,
      modifiable = false,
      filetype = "editor_pack_detail",
    },
    wo = {
      cursorline = false,
      number = false,
      relativenumber = false,
      signcolumn = "no",
      wrap = true,
      winblend = 0,
      winhighlight = "NormalFloat:NormalFloat,FloatBorder:EditorConfirmBorder,FloatTitle:FloatTitle,FloatFooter:EditorConfirmTitle",
    },
    keys = {
      q = "close",
      ["<Esc>"] = "close",
      o = function()
        vim.ui.open(item.src)
      end,
      u = function(self)
        self:close()
        run_pack_update({ item.name })
      end,
    },
  })

  local function set_detail_lines(extra)
    if not detail_win:valid() then
      return
    end
    local lines = vim.deepcopy(base_lines)
    vim.list_extend(lines, extra)
    vim.bo[detail_win.buf].modifiable = true
    api.nvim_buf_set_lines(detail_win.buf, 0, -1, false, lines)
    vim.bo[detail_win.buf].modifiable = false
  end

  set_detail_lines({ "    Loading git log…" })
  run_git(item.path, { "log", "-n", "6", "--pretty=format:    %h  %ad  %s", "--date=short" }, function(res)
    if res.code == 0 and vim.trim(res.stdout or "") ~= "" then
      set_detail_lines(vim.split(vim.trim(res.stdout), "\n"))
    else
      set_detail_lines({ "    (unable to read git log)" })
    end
  end)
end

function M.clean_unused()
  local unused = inactive_names()
  if #unused == 0 then
    vim.notify("No unused plugins to clean.", vim.log.levels.INFO)
    return
  end
  local list = table.concat(unused, ", ")
  local choice = vim.fn.confirm(("Remove %d unused plugin(s) from disk & lockfile?\n\n%s"):format(#unused, list), "&Yes\n&No", 2, "Question")
  if choice ~= 1 then
    return
  end
  local ok, err = pcall(vim.pack.del, unused)
  if not ok then
    vim.notify("Failed to clean plugins: " .. tostring(err), vim.log.levels.ERROR)
    return
  end
  for _, name in ipairs(unused) do
    state.selected[name] = nil
    state.status[name] = nil
  end
  if is_open() then
    refresh_data(true)
  end
end

function M.update(names, opts)
  opts = opts or {}
  local targets = (names and #names > 0) and names or active_names()
  local update_all = not names or #names == 0
  local run_ts = update_all and opts.treesitter ~= false
  if opts.force then
    run_pack_update(targets, { force = true }, function()
      if run_ts and vim.fn.exists(":TSUpdate") == 2 then
        pcall(vim.cmd, "TSUpdate")
      end
    end)
  else
    state.pending_ts_update = run_ts
    run_pack_update(targets, { force = false })
  end
end

local function build_footer(width)
  local presets = {
    {
      { "Space", "Select" },
      { "u", "Update" },
      { "U", "All" },
      { "c", "Check" },
      { "s", "Sync" },
      { "x", "Clean" },
      { "T", "TS" },
      { "M", "Mason" },
      { "q", "Close" },
    },
    {
      { "Spc", "Sel" },
      { "u/U", "Upd" },
      { "c", "Chk" },
      { "s", "Sync" },
      { "x", "Clean" },
      { "T/M", "Tools" },
      { "q", "Quit" },
    },
    {
      { "Spc", "Sel" },
      { "u/U", "Upd" },
      { "c", "Chk" },
      { "x", "Cln" },
      { "q", "Quit" },
    },
  }

  local function to_chunks(items)
    local chunks = { { " ", "EditorConfirmTitle" } }
    local total = 1
    for i, item in ipairs(items) do
      local k = " " .. item[1] .. " "
      local d = " " .. item[2] .. (i < #items and "  " or " ")
      chunks[#chunks + 1] = { k, "EditorPackKey" }
      chunks[#chunks + 1] = { d, "EditorConfirmTitle" }
      total = total + vim.fn.strdisplaywidth(k) + vim.fn.strdisplaywidth(d)
    end
    return chunks, total
  end

  local limit = math.max(20, width - 4)
  for _, preset in ipairs(presets) do
    local chunks, total = to_chunks(preset)
    if total <= limit then
      return chunks
    end
  end
  return (to_chunks(presets[#presets]))
end

function M.open()
  if is_open() then
    api.nvim_set_current_win(state.win.win)
    refresh_data(true)
    return
  end

  local snacks = require("snacks")
  local width = math.min(102, math.max(66, math.floor(vim.o.columns * 0.90)))
  local height = math.min(34, math.max(18, math.floor(vim.o.lines * 0.80)))
  local footer = build_footer(width)

  state.win = snacks.win({
    title = " 󰏗 Plugins ",
    title_pos = "left",
    footer = footer,
    footer_pos = "center",
    border = "rounded",
    width = width,
    height = height,
    backdrop = 55,
    bo = {
      buftype = "nofile",
      bufhidden = "wipe",
      swapfile = false,
      modifiable = false,
      filetype = "editor_pack",
    },
    wo = {
      cursorline = true,
      number = false,
      relativenumber = false,
      signcolumn = "no",
      foldcolumn = "0",
      wrap = false,
      winblend = 0,
      winhighlight = "NormalFloat:NormalFloat,FloatBorder:EditorConfirmBorder,FloatTitle:FloatTitle,FloatFooter:EditorConfirmTitle,CursorLine:EditorPackCursorLine",
    },
    on_close = function()
      state.win = nil
      state.buf = nil
    end,
  })
  state.buf = state.win.buf

  local map = function(lhs, rhs, desc)
    vim.keymap.set("n", lhs, rhs, { buffer = state.buf, silent = true, nowait = true, desc = desc })
  end

  map("q", close, "Close plugin panel")
  map("<Esc>", close, "Close plugin panel")
  map("<Space>", function()
    local item = current_item()
    if not item or not item.active then
      return
    end
    state.selected[item.name] = not state.selected[item.name] or nil
    render()
    local row = api.nvim_win_get_cursor(state.win.win)[1]
    if row < HEADER_ROWS + #state.items then
      api.nvim_win_set_cursor(state.win.win, { row + 1, 0 })
    end
  end, "Toggle plugin selection")

  map("a", function()
    local any_unselected = false
    for _, item in ipairs(state.items) do
      if item.active and not state.selected[item.name] then
        any_unselected = true
        break
      end
    end
    state.selected = {}
    if any_unselected then
      for _, item in ipairs(state.items) do
        if item.active then
          state.selected[item.name] = true
        end
      end
    end
    render()
  end, "Toggle select all plugins")

  map("u", function()
    local targets = selected_or_cursor_names(true)
    if #targets == 0 then
      vim.notify("Select an active plugin to update.", vim.log.levels.WARN)
      return
    end
    run_pack_update(targets)
  end, "Update selected or current plugin")

  map("U", function()
    run_pack_update(active_names())
  end, "Update all plugins")

  map("c", check_updates, "Check remote updates")

  map("s", function()
    local targets = selected_or_cursor_names(true)
    if #targets == 0 then
      targets = active_names()
    end
    run_pack_update(targets, { target = "lockfile", force = true })
  end, "Sync selected/all plugins to lockfile")

  map("x", M.clean_unused, "Clean unused plugins")

  map("<CR>", function()
    show_details(current_item())
  end, "Plugin details")

  map("o", function()
    local item = current_item()
    if item and item.src then
      vim.ui.open(item.src)
    end
  end, "Open plugin repository")

  map("gx", function()
    local item = current_item()
    if item and item.src then
      vim.ui.open(item.src)
    end
  end, "Open plugin repository")

  map("T", function()
    close()
    vim.cmd("TSUpdate")
  end, "Update Treesitter parsers")

  map("M", function()
    close()
    vim.cmd("Mason")
  end, "Open Mason")

  map("R", function()
    refresh_data(false)
  end, "Refresh plugin list")

  api.nvim_create_autocmd("CursorMoved", {
    buffer = state.buf,
    callback = clamp_cursor,
  })
  api.nvim_create_autocmd("VimResized", {
    buffer = state.buf,
    callback = function()
      if is_open() then
        render()
      end
    end,
  })

  refresh_data(true)
  if #state.items > 0 then
    api.nvim_win_set_cursor(state.win.win, { HEADER_ROWS + 1, 0 })
  end
end

function M.setup()
  api.nvim_create_user_command("EditorPlugins", function()
    M.open()
  end, { desc = "Open plugin manager and update panel" })

  api.nvim_create_user_command("EditorUpdate", function(opts)
    M.update(opts.fargs, { force = opts.bang })
  end, {
    nargs = "*",
    bang = true,
    desc = "Update specified plugins or all plugins + Treesitter",
    complete = function(arg_lead)
      local matches = {}
      for _, name in ipairs(active_names()) do
        if arg_lead == "" or vim.startswith(name:lower(), arg_lead:lower()) then
          matches[#matches + 1] = name
        end
      end
      return matches
    end,
  })

  api.nvim_create_user_command("EditorClean", function()
    M.clean_unused()
  end, { desc = "Remove unused plugins from disk and nvim-pack-lock.json" })

  vim.keymap.set("n", "<leader>up", M.open, { desc = "Plugin manager & updates" })

  -- Make native vim.pack confirmation buffer friendlier (y = apply, q = cancel).
  local group = api.nvim_create_augroup("EditorPackConfirm", { clear = true })
  api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "nvim-pack",
    callback = function(ev)
      local buf = ev.buf
      vim.keymap.set("n", "y", "<Cmd>write<CR>", { buffer = buf, silent = true, nowait = true, desc = "Apply plugin updates" })
      vim.keymap.set("n", "q", "<Cmd>quit<CR>", { buffer = buf, silent = true, nowait = true, desc = "Cancel plugin updates" })
      vim.notify("Review plugin updates: press y (or :w) to apply, q to cancel.", vim.log.levels.INFO)
      api.nvim_create_autocmd("BufWriteCmd", {
        buffer = buf,
        once = true,
        callback = function()
          if state.pending_ts_update then
            state.pending_ts_update = false
            vim.schedule(function()
              if vim.fn.exists(":TSUpdate") == 2 then
                pcall(vim.cmd, "TSUpdate")
              end
            end)
          end
        end,
      })
      api.nvim_create_autocmd("BufWipeout", {
        buffer = buf,
        once = true,
        callback = function()
          state.pending_ts_update = false
        end,
      })
    end,
  })
  api.nvim_create_autocmd("PackChanged", {
    group = group,
    callback = function()
      state.status = {}
      if is_open() then
        vim.schedule(function()
          refresh_data(false)
        end)
      end
    end,
  })
end

return M
