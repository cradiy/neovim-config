local M = {}

M.excluded = { ".git", "node_modules", "target", "dist", "build" }

function M.root()
  if vim.b.editor_project_root then
    return vim.b.editor_project_root
  end
  if vim.bo.buftype == "" then
    local file = vim.api.nvim_buf_get_name(0)
    if file ~= "" then
      return vim.fs.root(file, ".git") or vim.fs.dirname(file)
    end
  end
  local cwd = vim.fn.getcwd()
  return vim.fs.root(cwd, ".git") or cwd
end

return M
