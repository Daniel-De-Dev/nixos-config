---@type vim.lsp.Config
return {
  cmd = { 'lua-language-server' },
  filetypes = { 'lua' },
  root_markers = {
    { '.emmyrc.json', '.luarc.json', '.luarc.jsonc' },
    {
      '.luacheckrc',
      '.stylua.toml',
      'stylua.toml',
      'selene.toml',
      'selene.yml',
    },
    { '.git' },
  },
  settings = {
    Lua = {
      diagnostics = {
        disable = { 'spell-check', 'name-style-check', 'codestyle-check' },
        groupFileStatus = {
          strong = 'Opened',
          await = 'Opened',
          codestyle = 'Opened',
          luadoc = 'Opened',
        },
        neededFileStatus = {
          ['global-elements'] = 'Opened',
        },
        groupSeverity = {
          ['type-check'] = 'Error',
          ambiguity = 'Error',
          global = 'Error',
          unbalanced = 'Error',
          strong = 'Error',
          await = 'Error',
          unused = 'Warning',
          redefined = 'Warning',
          codestyle = 'Hint',
          luadoc = 'Information',
        },
        severity = {
          ['lowercase-global'] = 'Warning',
        },
      },
      completion = {
        callSnippet = 'Replace',
      },
      type = {
        castNumberToInteger = true,
        inferParamType = true,
      },
      hint = {
        enable = true,
        setType = true,
        awaitPropagate = true,
      },
      format = {
        enable = false,
        defaultConfig = {
          indent_size = '2',
        },
      },
    },
  },
}
