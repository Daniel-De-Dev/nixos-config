local native_icon = Entity.icon
local native_padding = Entity.padding
local native_linemode_padding = Linemode.padding
local neutral_icons = { [''] = true, ['󰈙'] = true, ['󰌱'] = true }
local neutral_color = '@textMuted@'

-- Resolve neutral icon contrast against the active semantic theme at render time.
function Entity:icon()
  if not self._file.is_hovered then
    local icon = th.icon:match(self._file, { hovered = false })
    if icon and neutral_icons[icon.text] then
      return ui.Line(icon.text .. ' '):style(icon.style:fg(neutral_color))
    end
  end
  return native_icon(self)
end

-- Whitespace padding belongs inside the highlighted row. The native padding
-- style uses the application background for powerline separator glyphs.
function Entity:padding()
  local padding = th.indicator.padding.open
  if self._file.is_hovered and padding:match('^ +$') then
    return ui.Span(padding):style(self:style())
  end
  return native_padding(self)
end

function Linemode:padding()
  local padding = th.indicator.padding.close
  if self._file.is_hovered and padding:match('^ +$') then
    return ui.Span(padding):style(Entity:new(self._file):style())
  end
  return native_linemode_padding(self)
end
