local M = {}

M.excluded = { ".git", "node_modules", "target", "dist", "build" }

function M.root(buf)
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

return M
