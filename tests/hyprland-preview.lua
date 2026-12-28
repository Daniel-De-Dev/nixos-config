-- Exercise the actual generated Lua without starting a compositor.
local bindings = {}
local bindingActions = {}
local seenChords = {}
local next_id = 0
local dispatcher = {}
setmetatable(dispatcher, {
  __index = function() return dispatcher end,
  __call = function() return {} end,
})
-- These dispatchers accept one options table in Hyprland 0.57.
dispatcher.window = setmetatable({
  fullscreen = function(options, ...)
    assert(select('#', ...) == 0, 'fullscreen: expected one options table')
    assert(type(options) == 'table', 'fullscreen: expected options table')
    return { kind = 'fullscreen', options = options }
  end,
  float = function(options, ...)
    assert(select('#', ...) == 0, 'float: expected one options table')
    assert(type(options) == 'table', 'float: expected options table')
    return { kind = 'float', options = options }
  end,
}, { __index = function() return dispatcher end })
hl = setmetatable({
  dsp = dispatcher,
  get_active_window = function()
    error('Active window must be selected at dispatch time')
  end,
  bind = function(keys, action, flags)
    local description = flags.description:gsub(' %b[]$', '')
    -- Check every chord, even when different bindings share a description.
    local seenKeys = {}
    local components = {}
    for part in keys:gmatch('[^+]+') do
      local key = part:match('^%s*(.-)%s*$'):upper()
      assert(not seenKeys[key], 'Repeated key in shortcut: ' .. keys)
      seenKeys[key] = true
      components[#components + 1] = key
    end
    table.sort(components)
    local chord = table.concat(components, '+')
    assert(
      not seenChords[chord],
      'Conflicting shortcut: '
        .. keys
        .. ' ('
        .. (seenChords[chord] or '')
        .. ')'
    )
    seenChords[chord] = description
    bindings[description] = keys
    bindingActions[description] = action
    next_id = next_id + 1
    return {
      arg = next_id,
      enabled = true,
      submap = '',
      description = flags.description,
    }
  end,
}, {
  __index = function()
    return function() return {} end
  end,
})

dofile(arg[1])
local modifier = assert(arg[2])
for _, expected in ipairs({
  { 'Windows: Toggle fullscreen', 'F', 'fullscreen', 'fullscreen' },
  { 'Windows: Toggle maximized state', 'M', 'fullscreen', 'maximized' },
  { 'Windows: Toggle floating state', 'T', 'float' },
}) do
  local description, key = expected[1], expected[2]
  local kind, mode = expected[3], expected[4]
  assert(bindings[description] == modifier .. ' + ' .. key, description)
  local action = assert(bindingActions[description], description)
  assert(action.kind == kind, description)
  assert(action.options.action == 'toggle', description)
  assert(action.options.mode == mode, description)
  assert(action.options.window == nil, description)
end
-- Preserve distinct focus, swap, resize, fullscreen and screenshot shortcuts.
local secondary = modifier == 'ALT' and 'CTRL + SHIFT' or 'ALT'
for _, direction in ipairs({ 'left', 'right', 'up', 'down' }) do
  assert(
    bindings['Windows: Focus ' .. direction] == modifier .. ' + ' .. direction
  )
  assert(
    bindings['Windows: Swap ' .. direction]
      == modifier .. ' + ' .. secondary .. ' + ' .. direction
  )
  assert(
    bindings['Windows: Resize ' .. direction]
      == modifier .. ' + SHIFT + ' .. direction
  )
end
assert(
  bindings['Capture: Screenshot area']
    == modifier .. ' + ' .. secondary .. ' + S'
)
assert(
  bindings['Capture: Screenshot active window']
    == modifier .. ' + ' .. secondary .. ' + F'
)
assert(bindings['Workspaces: Toggle special workspace'] == modifier .. ' + S')

for _, description in ipairs({
  'Applications: Open terminal',
  'Applications: Open browser',
  'Applications: Open file manager',
  'Windows: Switch window',
  'Help: Search keyboard shortcuts',
  'Applications: Open application launcher',
  'Preview: Close desktop',
}) do
  assert(
    assert(bindings[description], description):match(
      '^' .. modifier .. ' %s*%+'
    ),
    description
  )
end
for description, keys in pairs(bindings) do
  assert(not description:match('^Session:'), description)
  assert(not description:match('^Audio:'), description)
  assert(not description:match('^Media:'), description)
  assert(not description:match('brightness$'), description)
  assert(not description:match('^Capture: Record'), description)
  if modifier == 'ALT' then assert(not keys:find('SUPER', 1, true), keys) end
end
print(
  'Preview application/AGS modifiers and host-control exclusions passed: '
    .. modifier
)
