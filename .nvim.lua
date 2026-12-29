-- Project-specific TypeScript and ESLint integration
local root = vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2))
local ags = vim.fs.joinpath(root, 'packages', 'ags-shell')
local node_modules = vim.fs.joinpath(ags, 'node_modules')
local resolved = vim.uv.fs_realpath(node_modules)
local tooling_bin
if resolved and vim.startswith(resolved, '/nix/store/') then
  tooling_bin = vim.fs.joinpath(vim.fs.dirname(resolved), 'bin')
end

local function executable(name)
  if tooling_bin then
    local command = vim.fs.joinpath(tooling_bin, name)
    if vim.fn.executable(command) == 1 then return command end
  end
  return name
end

local eslint = executable('vscode-eslint-language-server')
local typescript = executable('typescript-language-server')

vim.lsp.config('ags_eslint', {
  cmd = { eslint, '--stdio' },
  filetypes = { 'typescript', 'typescriptreact' },
  root_dir = function(bufnr, on_dir)
    local file = vim.api.nvim_buf_get_name(bufnr)
    if vim.fs.root(file, 'eslint.config.mjs') == ags then on_dir(ags) end
  end,
  settings = {
    validate = 'on',
    run = 'onType',
    format = false,
    quiet = false,
    onIgnoredFiles = 'off',
    nodePath = node_modules,
    workingDirectory = { mode = 'location' },
    codeActionOnSave = { enable = false, mode = 'all' },
    rulesCustomizations = {},
  },
})

if vim.fn.executable(eslint) == 1 then vim.lsp.enable('ags_eslint') end
if vim.fn.executable(typescript) == 1 then vim.lsp.enable('ts_ls') end
