-- TODO: Compare Neovim 0.13 native LSP foldtext() and foldingRange with
-- the existing Tree-sitter folds; retain syntax-based fallback for servers
-- without folding support. Benchmark updated parsers and injected-language
-- performance in Astro, Svelte and Typst; verify highlights and indentation.
local supported_filetypes = {
  lua = true,
  nix = true,
  sh = true,
  markdown = true,
  gitconfig = true,
  diff = true,
  rust = true,
  javascript = true,
  typescript = true,
  typescriptreact = true,
  css = true,
  html = true,
  astro = true,
  svelte = true,
  python = true,
  cs = true,
}

vim.api.nvim_create_autocmd({ 'FileType', 'BufWinEnter' }, {
  group = vim.api.nvim_create_augroup('TreesitterNative', { clear = true }),
  pattern = '*',
  callback = function(args)
    local ft = vim.bo[args.buf].filetype
    if not supported_filetypes[ft] then return end

    -- Retry when entering a buffer if its parser was unavailable at FileType.
    if not vim.treesitter.highlighter.active[args.buf] then
      local ok, err = pcall(vim.treesitter.start, args.buf)
      if not ok then
        vim.notify_once('Tree-sitter: ' .. tostring(err), vim.log.levels.WARN)
        return
      end
    end

    vim.bo[args.buf].indentexpr =
      'v:lua.require\'nvim-treesitter\'.indentexpr()'
    vim.wo.foldmethod = 'expr'
    vim.wo.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
  end,
})
