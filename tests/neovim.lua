-- Verify the actual wrapped editor after its normal startup sequence.
local ok, err = pcall(function()
  assert(vim.v.errmsg == '', 'startup error: ' .. vim.v.errmsg)
  assert(package.loaded['core.lsp'], 'repository configuration was not loaded')
  assert(vim.g.colors_name == 'nixos-carbon', 'repository theme was not loaded')
  local expected = vim.json.decode(
    table.concat(vim.fn.readfile(vim.env.NVIM_TEST_THEME_FILE), '\n')
  )
  assert(
    vim.deep_equal(require('core.theme').colors, expected),
    'wrapper did not supply the evaluated theme'
  )

  local function assert_color(name, field, role)
    local actual = vim.api.nvim_get_hl(0, { name = name, link = false })[field]
    assert(
      actual == tonumber(expected[role]:sub(2), 16),
      name .. '.' .. field .. ' does not use ' .. role
    )
  end

  assert(
    vim.wait(1000, function() return require('todo-comments.config').loaded end),
    'TODO comments did not initialize'
  )
  for _, entry in ipairs({
    { 'Normal', 'bg', 'background' },
    { 'Normal', 'fg', 'text' },
    { 'NormalFloat', 'bg', 'surface' },
    { 'FloatBorder', 'fg', 'borderStrong' },
    { 'Visual', 'bg', 'surfaceSelected' },
    { 'String', 'fg', 'success' },
    { 'DiagnosticError', 'fg', 'dangerText' },
    { 'DiagnosticWarn', 'fg', 'warning' },
    { 'DiagnosticVirtualTextWarn', 'fg', 'warning' },
    { 'DiagnosticUnderlineWarn', 'sp', 'warning' },
    { 'WarningMsg', 'fg', 'warning' },
    { 'GitSignsAdd', 'fg', 'success' },
    { 'GitSignsChange', 'fg', 'warning' },
    { 'BlinkCmpMenu', 'bg', 'surface' },
    { 'BlinkCmpMenuSelection', 'bg', 'surfaceSelected' },
    { 'FzfLuaBorder', 'fg', 'borderStrong' },
    { 'TodoFgFIX', 'fg', 'dangerText' },
    { 'TodoFgTODO', 'fg', 'accent' },
  }) do
    assert_color(unpack(entry))
  end

  local status = require('core.theme').statusline()
  assert(status.normal.a.bg == expected.accent)
  assert(status.insert.a.bg == expected.success)
  assert(status.replace.a.bg == expected.dangerText)
  assert(package.loaded['mini.ai'], 'mini.ai was not initialized')
  assert(vim.g.terminal_color_2 == expected.success)
  assert(vim.g.terminal_color_3 == expected.warning)
  assert(vim.g.terminal_color_4 == expected.accent)
  assert(vim.o.winborder == 'single')
  assert(vim.lsp.config.harper.settings['harper-ls'].dialect == 'American')
  assert(
    vim.env.NVIM_APPNAME == 'nixos-config-nvim',
    'app data is not isolated'
  )
  assert(not vim.g.unexpected_user_plugin, 'user plugins leaked into the app')

  local project_config = vim.env.NVIM_TEST_PROJECT_CONFIG
  if project_config then
    local expected = project_config == 'trusted'
    assert(
      (vim.g.nvim_project_config_loaded == true) == expected,
      'project configuration did not respect native trust'
    )
  end

  for _, executable in ipairs({ 'git', 'bat', 'nixd', 'fzf', 'rg' }) do
    assert(
      vim.fn.executable(executable) == 1,
      'missing runtime tool: ' .. executable
    )
  end
  -- The following checks exercise editor behavior without launching external
  -- language servers inside the build sandbox.
  vim.api.nvim_clear_autocmds({ group = 'LspActivation' })
  local buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_lines(
    buf,
    0,
    -1,
    false,
    { 'local function example()', '  return 1', 'end' }
  )
  vim.bo[buf].filetype = 'lua'
  assert(vim.treesitter.highlighter.active[buf], 'Lua highlighting not active')
  assert(
    vim.bo[buf].indentexpr:find('nvim-treesitter', 1, true),
    'Lua indentation not active'
  )
  assert(
    vim.wo.foldexpr == 'v:lua.vim.treesitter.foldexpr()',
    'Lua folding not active'
  )

  -- Fold options must follow the buffer across multiple windows and return to
  -- Tree-sitter when no folding-capable LSP remains.
  vim.cmd('split')
  local get_clients = vim.lsp.get_clients
  vim.lsp.get_clients = function(filter)
    if
      filter
      and filter.bufnr == buf
      and filter.method == 'textDocument/foldingRange'
    then
      return { {} }
    end
    return get_clients(filter)
  end
  vim.api.nvim_exec_autocmds(
    'BufWinEnter',
    { group = 'TreesitterNative', buf = buf }
  )
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    assert(vim.wo[win][0].foldexpr == 'v:lua.vim.lsp.foldexpr()')
    assert(vim.wo[win][0].foldtext == 'v:lua.vim.lsp.foldtext()')
  end
  vim.lsp.get_clients = get_clients
  vim.api.nvim_exec_autocmds(
    'BufWinEnter',
    { group = 'TreesitterNative', buf = buf }
  )
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    assert(vim.wo[win][0].foldexpr == 'v:lua.vim.treesitter.foldexpr()')
  end
  vim.cmd('close')

  local typst = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_current_buf(typst)
  vim.api.nvim_buf_set_lines(typst, 0, -1, false, { '= Heading', 'Some text.' })
  vim.bo[typst].filetype = 'typst'
  assert(
    vim.treesitter.highlighter.active[typst],
    'Typst highlighting not active'
  )
  local mapping = vim.fn.maparg('<Space>tp', 'n', false, true)
  assert(mapping.buffer == 1 and mapping.desc == 'Typst: Toggle Preview')
  assert(vim.fn.exists(':TypstPreviewToggle') == 2)
  assert(vim.fn.exists(':TodoFzfLua') == 2)
  local clear_cursors = vim.fn.maparg('<Space>mc', 'n', false, true)
  assert(
    clear_cursors.desc == 'Multicursor: Clear Cursors'
      and clear_cursors.noremap == 1
  )
  assert(vim.v.errmsg == '', 'editor check error: ' .. vim.v.errmsg)
end)

if not ok then
  vim.api.nvim_err_writeln(tostring(err))
  vim.cmd('cquit 1')
else
  vim.cmd('qa!')
end
