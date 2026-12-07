local M = {}

local preview_only_formats = {
  svg = true,
}

M.config = {
  enabled = true,
  force = true, -- The terminal supports Kitty graphics even if Snacks does not recognize its name.
  formats = { "png", "jpg", "jpeg", "webp", "gif", "bmp", "tif", "tiff", "avif", "heic", "icns" },
  resolve = function(_, src)
    local owner, repo, branch, path = src:match("^https://github%.com/([^/]+)/([^/]+)/blob/([^/]+)/(.*)$")
    if owner and repo and branch and path then
      return ("https://raw.githubusercontent.com/%s/%s/%s/%s"):format(owner, repo, branch, path)
    end

    owner, repo, branch, path = src:match("^https://github%.com/([^/]+)/([^/]+)/raw/([^/]+)/(.*)$")
    if owner and repo and branch and path then
      return ("https://raw.githubusercontent.com/%s/%s/%s/%s"):format(owner, repo, branch, path)
    end
  end,
  doc = {
    enabled = true,
    inline = true,
    float = true,
    max_width = 80,
    max_height = 40,
    conceal = function(_, type)
      return type == "math"
    end,
  },
  wo = { cursorline = false, winbar = "" },
}

local function configure_placements()
  local image = Snacks.image.image
  local placement = Snacks.image.placement
  local terminal = Snacks.image.terminal
  local get_state, hide = placement.state, placement.hide

  -- Clear screen placements when their window disappears, then render them again on return.
  function placement:hide()
    if not self.opts.inline and not self.hidden and self:ready() then
      self:del()
    end
    hide(self)
  end

  function placement:state()
    local state = get_state(self)
    if not self.opts.inline and #state.wins > 0 then
      self.hidden, state.hidden = false, false
    end
    return state
  end

  -- Delete by the actual placement ID when another window shares the same image.
  function image:del(id)
    local request = { a = "d", d = "i", i = self.id }
    if id then
      if not self.placements[id] then
        return
      end
      self.placements[id] = nil
      if next(self.placements) then
        request.p = id
      end
    else
      self.placements = {}
    end
    terminal.request(request)
  end
end

function M.setup()
  configure_placements()
  -- Snacks registers the lowercase extensions. Match the other spellings by their first uppercase letter.
  local patterns = {}
  for _, extension in ipairs(M.config.formats) do
    for index = 1, #extension do
      local suffix = extension:sub(index + 1):gsub("%a", function(letter)
        return "[" .. letter .. letter:upper() .. "]"
      end)
      patterns[#patterns + 1] = "*." .. extension:sub(1, index - 1) .. extension:sub(index, index):upper() .. suffix
    end
  end

  local group = vim.api.nvim_create_augroup("EditorImage", { clear = true })
  vim.api.nvim_create_autocmd("BufModifiedSet", {
    group = group,
    callback = function(event)
      if vim.bo[event.buf].filetype == "image" then
        -- The loading indicator changes the preview buffer while decoding the image.
        vim.bo[event.buf].modified = false
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufReadCmd", {
    group = group,
    pattern = patterns,
    callback = function(event)
      vim.bo[event.buf].modifiable = false
      Snacks.image.buf.attach(event.buf)
    end,
  })
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    group = group,
    pattern = patterns,
    callback = function()
      error("Image previews are read-only")
    end,
  })
end

function M.can_preview(path)
  local ext = vim.fn.fnamemodify(path, ":e"):lower()
  return Snacks.image.supports_file(path) or preview_only_formats[ext] == true
end

function M.preview(path)
  local preview = Snacks.win({
    position = "float",
    width = 0.82,
    height = 0.8,
    border = "rounded",
    title = " " .. vim.fn.strtrans(vim.fs.basename(path)) .. " ",
    enter = true,
    keys = { ["<Esc>"] = "close" },
    wo = Snacks.image.config.wo,
  })
  if Snacks.image.supports_file(path) then
    Snacks.image.buf.attach(preview.buf, { src = path })
    return
  end
  Snacks.image.terminal.detect(function()
    if not vim.api.nvim_buf_is_valid(preview.buf) then
      return
    end
    Snacks.util.bo(preview.buf, {
      filetype = "image",
      modifiable = false,
      modified = false,
      swapfile = false,
    })
    Snacks.image.placement.new(preview.buf, path, { conceal = true, auto_resize = true })
  end)
end

return M
