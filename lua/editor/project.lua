local M = {}
local use_working_directory = false

M.excluded = { ".git", "node_modules", "target", "dist", "build" }

function M.buffer_root(buf)
  buf = buf or 0
  if vim.b[buf].editor_project_root then
    return vim.b[buf].editor_project_root
  end
  if vim.bo[buf].buftype == "" then
    local file = vim.api.nvim_buf_get_name(buf)
    if file ~= "" then
      return vim.fs.root(file, ".git") or vim.fs.dirname(file)
    end
  end
  local cwd = vim.fn.getcwd()
  return vim.fs.root(cwd, ".git") or cwd
end

function M.root()
  return vim.b.editor_project_root
    or (use_working_directory and vim.fn.getcwd(-1))
    or M.buffer_root()
end

function M.setup()
  vim.api.nvim_create_autocmd("DirChanged", {
    group = vim.api.nvim_create_augroup("EditorProject", { clear = true }),
    pattern = "global",
    callback = function()
      if not vim.v.event.changed_window then
        use_working_directory = true
      end
    end,
  })
end

return M
