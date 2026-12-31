local lualine = require('lualine')
local theme = require('core.theme')
local c = theme.colors

local function macro_recording()
  local reg = vim.fn.reg_recording()
  if reg == '' then return '' end
  return '  Recording @' .. reg
end

local function lsp_clients()
  local clients = vim.lsp.get_clients({ bufnr = 0 })
  if #clients == 0 then return '' end
  local client_names = {}
  for _, client in ipairs(clients) do
    table.insert(client_names, client.name)
  end
  return '⚙ ' .. table.concat(client_names, ', ')
end

lualine.setup({
  options = {
    theme = theme.statusline(),
    globalstatus = true,
    component_separators = { left = '│', right = '│' },
    section_separators = { left = '', right = '' },
    disabled_filetypes = {
      statusline = { 'fzf' },
    },
  },
  sections = {
    lualine_a = { 'mode' },
    lualine_b = {
      'branch',
      {
        'diff',
        diff_color = {
          added = { fg = c.success },
          modified = { fg = c.warning },
          removed = { fg = c.dangerText },
        },
      },
      {
        'diagnostics',
        diagnostics_color = {
          error = { fg = c.dangerText },
          warn = { fg = c.warning },
          info = { fg = c.accent },
          hint = { fg = c.textMuted },
        },
      },
    },
    lualine_c = {
      {
        'filename',
        path = 1,
        symbols = { modified = '●', readonly = '󰌾', unnamed = '[No Name]' },
      },
    },
    lualine_x = {
      { macro_recording, color = { fg = c.warning } },
      lsp_clients,
      'encoding',
      'fileformat',
      'filetype',
    },
    lualine_y = { 'progress' },
    lualine_z = { 'location' },
  },
  extensions = { 'oil', 'quickfix' },
})
