local todo = require('todo-comments')
local c = require('core.theme').colors

todo.setup({
  signs = true,
  highlight = {
    multiline = true,
    keyword = 'wide',
    after = 'fg',
    pattern = [[.*<(KEYWORDS)\s*:]],
  },
  colors = {
    error = { c.dangerText },
    warning = { c.warning },
    info = { c.accent },
    hint = { c.success },
    default = { c.accent },
    test = { c.textMuted },
  },
  search = {
    command = 'rg',
    args = {
      '--color=never',
      '--no-heading',
      '--with-filename',
      '--line-number',
      '--column',
    },
    pattern = [[\b(KEYWORDS):]],
  },
})

vim.keymap.set(
  'n',
  '<leader>st',
  '<cmd>TodoFzfLua<cr>',
  { desc = 'Fzf: Search TODOs' }
)
vim.keymap.set(
  'n',
  '<leader>sT',
  '<cmd>TodoFzfLua keywords=TODO,FIXME<cr>',
  { desc = 'Fzf: Search TODO/FIXME only' }
)
vim.keymap.set('n', ']t', todo.jump_next, { desc = 'Next TODO comment' })
vim.keymap.set('n', '[t', todo.jump_prev, { desc = 'Previous TODO comment' })
