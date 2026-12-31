local theme = require('core.theme')
local c = theme.colors
local hl = vim.api.nvim_set_hl

vim.o.background = 'dark'
vim.cmd('highlight clear')
vim.g.colors_name = 'nixos-carbon'

local groups = {
  Normal = { fg = c.text, bg = c.background },
  NormalNC = { fg = c.textMuted, bg = c.background },
  NormalFloat = { fg = c.text, bg = c.surface },
  FloatBorder = { fg = c.borderStrong, bg = c.surface },
  FloatTitle = { fg = c.accent, bg = c.surface, bold = true },
  FloatFooter = { fg = c.textMuted, bg = c.surface },
  Cursor = { fg = c.background, bg = c.focus },
  CursorLine = { bg = c.surfaceHover },
  CursorLineNr = { fg = c.focus, bold = true },
  LineNr = { fg = c.borderStrong },
  SignColumn = { bg = c.background },
  ColorColumn = { bg = c.surface },
  WinSeparator = { fg = c.borderStrong },
  Visual = { bg = c.surfaceSelected },
  Search = { fg = c.background, bg = c.warning },
  IncSearch = { fg = c.background, bg = c.accent, bold = true },
  CurSearch = { fg = c.background, bg = c.accent, bold = true },
  QuickFixLine = { bg = c.surfaceSelected },
  MatchParen = { fg = c.focus, bg = c.surfaceActive, bold = true },
  Pmenu = { fg = c.text, bg = c.surface },
  PmenuSel = { fg = c.text, bg = c.surfaceSelected, bold = true },
  PmenuKind = { fg = c.accent, bg = c.surface },
  PmenuKindSel = { fg = c.accent, bg = c.surfaceSelected },
  PmenuExtra = { fg = c.textMuted, bg = c.surface },
  PmenuExtraSel = { fg = c.textMuted, bg = c.surfaceSelected },
  PmenuSbar = { bg = c.surfaceAlternate },
  PmenuThumb = { bg = c.borderStrong },
  PmenuMatch = { fg = c.accent, bold = true },
  PmenuMatchSel = { fg = c.accent, bold = true },
  StatusLine = { fg = c.text, bg = c.surface },
  StatusLineNC = { fg = c.textMuted, bg = c.background },
  TabLine = { fg = c.textMuted, bg = c.surface },
  TabLineSel = { fg = c.text, bg = c.surfaceSelected, bold = true },
  TabLineFill = { bg = c.surface },
  Folded = { fg = c.textMuted, bg = c.surface },
  FoldColumn = { fg = c.borderStrong },
  NonText = { fg = c.borderStrong },
  EndOfBuffer = { fg = c.background },
  SpecialKey = { fg = c.borderStrong },
  Directory = { fg = c.accent },
  Title = { fg = c.text, bold = true },
  MoreMsg = { fg = c.success },
  Question = { fg = c.accent },
  ErrorMsg = { fg = c.dangerText },
  WarningMsg = { fg = c.warning },
  ModeMsg = { fg = c.text, bold = true },

  Comment = { fg = c.textMuted, italic = true },
  Constant = { fg = c.accent },
  String = { fg = c.success },
  Character = { fg = c.success },
  Number = { fg = c.accent },
  Boolean = { fg = c.accent, bold = true },
  Identifier = { fg = c.text },
  Function = { fg = c.text, bold = true },
  Statement = { fg = c.accent, bold = true },
  PreProc = { fg = c.accent },
  Type = { fg = c.textMuted, bold = true },
  Special = { fg = c.accent },
  Delimiter = { fg = c.textMuted },
  Underlined = { fg = c.accent, underline = true },
  Error = { fg = c.dangerText },
  Todo = { fg = c.warning, bold = true },
  DiffAdd = { fg = c.success, bg = c.surface },
  DiffChange = { fg = c.warning, bg = c.surface },
  DiffDelete = { fg = c.dangerText, bg = c.surface },
  DiffText = { fg = c.text, bg = c.surfaceActive, bold = true },
  Added = { fg = c.success },
  Changed = { fg = c.warning },
  Removed = { fg = c.dangerText },
  LspInlayHint = { fg = c.textMuted, bg = c.surface, italic = true },
  LspReferenceText = { bg = c.surfaceSelected },
  LspReferenceRead = { bg = c.surfaceSelected },
  LspReferenceWrite = { bg = c.surfaceSelected, underline = true },
  LspCodeLens = { fg = c.textMuted },
  SpellBad = { sp = c.dangerText, undercurl = true },
  SpellCap = { sp = c.warning, undercurl = true },
  SpellRare = { sp = c.accent, undercurl = true },
  SpellLocal = { sp = c.accent, undercurl = true },
  MiniSurround = { fg = c.background, bg = c.warning },

  GitSignsAdd = { fg = c.success },
  GitSignsChange = { fg = c.warning },
  GitSignsDelete = { fg = c.dangerText },
  GitSignsCurrentLineBlame = { fg = c.textMuted, italic = true },
}

local diagnostics = {
  Error = c.dangerText,
  Warn = c.warning,
  Info = c.accent,
  Hint = c.textMuted,
  Ok = c.success,
}
for severity, color in pairs(diagnostics) do
  groups['Diagnostic' .. severity] = { fg = color }
  groups['DiagnosticVirtualText' .. severity] = { fg = color }
  groups['DiagnosticVirtualLines' .. severity] = { fg = color }
  groups['DiagnosticUnderline' .. severity] = { sp = color, undercurl = true }
end

for name, attrs in pairs(groups) do
  hl(0, name, attrs)
end

local links = {
  ['@variable'] = 'Identifier',
  ['@variable.builtin'] = 'Special',
  ['@variable.parameter'] = 'Identifier',
  ['@variable.member'] = 'Identifier',
  ['@constant.builtin'] = 'Constant',
  ['@module'] = 'Type',
  ['@module.builtin'] = 'Type',
  ['@string.escape'] = 'Special',
  ['@string.special'] = 'Special',
  ['@markup.heading'] = 'Title',
  ['@markup.link'] = 'Underlined',
  ['@markup.link.url'] = 'Underlined',
  ['@markup.raw'] = 'String',
  ['@markup.list'] = 'Special',
  ['@diff.plus'] = 'Added',
  ['@diff.minus'] = 'Removed',
  ['@diff.delta'] = 'Changed',
  ['@lsp.mod.deprecated'] = 'DiagnosticDeprecated',
  BlinkCmpMenu = 'Pmenu',
  BlinkCmpMenuBorder = 'FloatBorder',
  BlinkCmpMenuSelection = 'PmenuSel',
  BlinkCmpLabel = 'Pmenu',
  BlinkCmpKind = 'PmenuKind',
  BlinkCmpLabelMatch = 'PmenuMatch',
  BlinkCmpLabelDescription = 'Comment',
  BlinkCmpLabelDetail = 'Comment',
  BlinkCmpGhostText = 'Comment',
  BlinkCmpDoc = 'NormalFloat',
  BlinkCmpDocBorder = 'FloatBorder',
  BlinkCmpSignatureHelp = 'NormalFloat',
  BlinkCmpSignatureHelpBorder = 'FloatBorder',
  BlinkCmpSignatureHelpActiveParameter = 'Search',
  GitSignsTopdelete = 'GitSignsDelete',
  GitSignsChangedelete = 'GitSignsChange',
  GitSignsUntracked = 'GitSignsAdd',
  OilDir = 'Directory',
  OilDirIcon = 'Directory',
  OilFile = 'Normal',
  OilLink = 'Underlined',
  OilCreate = 'Added',
  OilDelete = 'Removed',
  OilChange = 'Changed',
  OilMove = 'Changed',
  OilCopy = 'Added',
  FidgetTitle = 'Title',
  FidgetTask = 'Comment',
  FzfLuaNormal = 'NormalFloat',
  FzfLuaBorder = 'FloatBorder',
  FzfLuaTitle = 'FloatTitle',
  FzfLuaPreviewNormal = 'NormalFloat',
  FzfLuaPreviewBorder = 'FloatBorder',
  FzfLuaPreviewTitle = 'FloatTitle',
}
for name, target in pairs(links) do
  hl(0, name, { link = target })
end

for i, color in ipairs(theme.terminal) do
  vim.g['terminal_color_' .. (i - 1)] = color
end
