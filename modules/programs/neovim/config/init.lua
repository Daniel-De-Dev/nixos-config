vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

require('core.options')
require('core.keymaps')

-- Initialize Plugins
vim.cmd.colorscheme('nixos-carbon')

local icons = require('nvim-web-devicons')
icons.setup({ color_icons = false })
local default_icon = icons.get_default_icon()
icons.set_default_icon(
  default_icon.icon,
  require('core.theme').colors.textMuted,
  default_icon.cterm_color
)
require('plugins.treesitter')
require('plugins.gitsigns')
require('plugins.autopairs')
require('plugins.surround')
require('mini.ai').setup({ search_method = 'cover' })
require('plugins.fzf-lua')
require('plugins.blink-cmp')
require('plugins.oil')
require('plugins.fidget')
require('plugins.lazydev')
require('plugins.lualine')
require('plugins.todo-comments')
require('plugins.harpoon')
require('plugins.typst-preview')

require('core.lsp')
