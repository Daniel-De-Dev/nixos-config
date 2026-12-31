vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('LazyDevLoad', { clear = true }),
  pattern = 'lua',
  callback = function()
    local library = {}
    local stubs = vim.env.HYPRLAND_STUBS
    if stubs and vim.uv.fs_stat(stubs) then
      table.insert(library, { path = stubs, words = { 'hl%.', 'hl%[' } })
    end

    require('lazydev').setup({
      library = library,
      integrations = { cmp = false, lspconfig = false },
      enabled = function(root)
        if vim.g.lazydev_enabled ~= nil then return vim.g.lazydev_enabled end
        return not (
          vim.uv.fs_stat(root .. '/.luarc.json')
          or vim.uv.fs_stat(root .. '/.luarc.jsonc')
        )
      end,
    })
    return true
  end,
})
