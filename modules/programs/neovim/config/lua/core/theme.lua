-- The Nix wrapper supplies the evaluated host palette as immutable JSON.
local path =
  assert(vim.env.NIXOS_NVIM_THEME_FILE, 'Missing NIXOS_NVIM_THEME_FILE')
local palette = vim.json.decode(table.concat(vim.fn.readfile(path), '\n'))
local colors = palette.colors

local function statusline()
  local c = colors
  local function mode(color)
    return {
      a = { fg = c.background, bg = color, gui = 'bold' },
      b = { fg = c.text, bg = c.surfaceAlternate },
      c = { fg = c.textMuted, bg = c.surface },
    }
  end
  return {
    normal = mode(c.accent),
    insert = mode(c.success),
    visual = mode(c.focus),
    replace = mode(c.dangerText),
    command = mode(c.warning),
    terminal = mode(c.success),
    inactive = {
      a = { fg = c.textMuted, bg = c.surface },
      b = { fg = c.textMuted, bg = c.surface },
      c = { fg = c.textMuted, bg = c.background },
    },
  }
end

return { colors = colors, terminal = palette.terminal, statusline = statusline }
