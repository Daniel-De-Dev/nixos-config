local darkvoid = require('darkvoid')

darkvoid.setup({
  colors = {
    string = '#599999',
    bool = '#71c5c5',
    warning = vim.env.NIXOS_NVIM_WARNING_COLOR,
  },
})

-- Keep native messages and the colorscheme's diagnostics on the same warning role.
vim.api.nvim_create_autocmd('ColorScheme', {
  group = vim.api.nvim_create_augroup('DarkvoidWarnings', { clear = true }),
  pattern = 'darkvoid',
  callback = function()
    vim.api.nvim_set_hl(0, 'WarningMsg', { link = 'DiagnosticWarn' })
  end,
})

vim.cmd.colorscheme('darkvoid')
