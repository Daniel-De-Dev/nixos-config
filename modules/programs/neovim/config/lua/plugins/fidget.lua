-- TODO: Test 0.13 built-in progress messages and vim.lsp.status()
-- against Fidget notifications during indexing, builds and cancellation.
-- Remove Fidget only if native progress reporting is sufficient.
vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('FidgetLazyLoad', { clear = true }),
  callback = function()
    require('fidget').setup({})
    return true
  end,
})
