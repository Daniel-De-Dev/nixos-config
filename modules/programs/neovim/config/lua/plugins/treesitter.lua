local group = vim.api.nvim_create_augroup('TreesitterNative', { clear = true })
local ts = vim.treesitter

local function has_query(lang, kind)
  local ok, query = pcall(ts.query.get, lang, kind)
  return ok and query ~= nil
end

local function configure_buffer(buf)
  local ft = vim.bo[buf].filetype
  if vim.bo[buf].buftype ~= '' or ft == '' then return end

  local lang = ts.language.get_lang(ft)
  if not lang or not ts.get_parser(buf, lang) then return end

  if has_query(lang, 'highlights') then ts.start(buf, lang) end
  if has_query(lang, 'indents') then
    vim.bo[buf].indentexpr = 'v:lua.require\'nvim-treesitter\'.indentexpr()'
  end
end

-- Folding is window-local; prefer the language server in each window when
-- available, falling back to Tree-sitter only when a folds query exists.
local function configure_folds(buf)
  if vim.bo[buf].buftype ~= '' then return end

  local expr, foldtext
  if
    #vim.lsp.get_clients({ bufnr = buf, method = 'textDocument/foldingRange' })
    > 0
  then
    expr = 'v:lua.vim.lsp.foldexpr()'
    foldtext = 'v:lua.vim.lsp.foldtext()'
  else
    local lang = ts.language.get_lang(vim.bo[buf].filetype)
    if lang and ts.get_parser(buf, lang) and has_query(lang, 'folds') then
      expr = 'v:lua.vim.treesitter.foldexpr()'
      foldtext = ''
    end
  end

  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    local wo = vim.wo[win][0]
    if expr then
      wo.foldexpr = expr
      wo.foldtext = foldtext
      wo.foldmethod = 'expr'
    elseif
      wo.foldexpr == 'v:lua.vim.lsp.foldexpr()'
      or wo.foldexpr == 'v:lua.vim.treesitter.foldexpr()'
    then
      wo.foldmethod = 'manual'
      wo.foldexpr = '0'
      wo.foldtext = 'foldtext()'
    end
  end
end

vim.api.nvim_create_autocmd('FileType', {
  group = group,
  callback = function(args)
    configure_buffer(args.buf)
    configure_folds(args.buf)
  end,
})

vim.api.nvim_create_autocmd({ 'BufWinEnter', 'LspAttach' }, {
  group = group,
  callback = function(args) configure_folds(args.buf) end,
})

vim.api.nvim_create_autocmd('LspDetach', {
  group = group,
  callback = function(args)
    -- The detaching client is still registered during LspDetach.
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(args.buf) then configure_folds(args.buf) end
    end)
  end,
})
