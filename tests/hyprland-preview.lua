-- Exercise the actual generated Lua without starting a compositor.
local bindings = {}
local bindingActions = {}
local seenChords = {}
local ids = {}
local commands
local original_dofile = dofile
function dofile(path)
  local value = original_dofile(path)
  if path:match('applications%.lua$') then commands = value end
  return value
end
local next_id = 0
local dispatcher = {}
setmetatable(dispatcher, {
  __index = function() return dispatcher end,
  __call = function() return {} end,
})
dispatcher.exec_cmd = function(command)
  assert(type(command) == 'string' and command ~= '', 'Invalid launch command')
  return { kind = 'exec', command = command }
end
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
    ids[chord] = next_id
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

local installed = arg[3] == 'installed'
assert(commands and commands.terminal, 'Missing required terminal command')
local registered = {}
for id in nixos_shortcuts.list():gmatch('%d+') do
  registered[tonumber(id)] = true
end
-- Verify both the native binding and its presence in the search registry.
local function check_command(role, description, chord, suffix)
  local key = chord:upper()
  local parts = {}
  for part in key:gmatch('[^+]+') do
    parts[#parts + 1] = part:match('^%s*(.-)%s*$')
  end
  table.sort(parts)
  key = table.concat(parts, '+')
  if commands[role] then
    assert(seenChords[key] == description, description)
    assert(registered[ids[key]], 'Not discoverable: ' .. description)
    assert(
      bindingActions[description].command == commands[role] .. (suffix or ''),
      description
    )
  else
    assert(not seenChords[key], 'Stale binding: ' .. description)
    assert(not bindings[description], 'Stale shortcut: ' .. description)
  end
end
check_command(
  'terminal',
  'Applications: Open terminal',
  modifier .. ' + RETURN'
)
check_command('browser', 'Applications: Open browser', modifier .. ' + B')
check_command(
  'fileManager',
  'Applications: Open file manager',
  modifier .. ' + E'
)
check_command(
  'emojiPicker',
  'Applications: Open emoji picker',
  modifier .. ' + CTRL + E'
)
check_command(
  'calculator',
  'Applications: Open calculator',
  modifier .. ' + CTRL + C'
)
check_command('calculator', 'Applications: Open calculator', 'XF86Calculator')
check_command(
  'volume',
  'Audio: Raise volume',
  'XF86AudioRaiseVolume',
  ' set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+'
)
check_command('media', 'Media: Play or pause', 'XF86AudioPlay', ' play-pause')
check_command(
  'brightness',
  'Display: Increase brightness',
  'XF86MonBrightnessUp',
  ' -q s +10%'
)
check_command(
  'recording',
  'Capture: Record screen or stop recording',
  modifier .. ' + ' .. secondary .. ' + R',
  ' screen'
)
check_command(
  'recording',
  'Capture: Record area or stop recording',
  modifier .. ' + SHIFT + R',
  ' area'
)
check_command(
  'recording',
  'Capture: Record screen with microphone or stop recording',
  modifier .. ' + CTRL + ALT + R',
  ' screen --mic'
)
check_command(
  'recording',
  'Capture: Record area with microphone or stop recording',
  modifier .. ' + CTRL + SHIFT + R',
  ' area --mic'
)
if installed then
  assert(bindings['Session: Lock screen'], 'Required lock binding absent')
  assert(seenChords['XF86SCREENSAVER'] == 'Session: Lock screen')
  assert(seenChords['CTRL+L+SUPER'] == 'Session: Lock screen')
else
  for description, keys in pairs(bindings) do
    assert(not description:match('^Session:'), description)
    assert(not description:match('^Audio:'), description)
    assert(not description:match('^Media:'), description)
    assert(not description:match('brightness$'), description)
    assert(not description:match('^Capture: Record'), description)
    if modifier == 'ALT' then assert(not keys:find('SUPER', 1, true), keys) end
  end
  assert(bindings['Preview: Close desktop'], 'Missing preview exit')
end
for _, description in ipairs({
  'Windows: Switch window',
  'Help: Search keyboard shortcuts',
  'Applications: Open application launcher',
}) do
  assert(
    assert(bindings[description], description):match(
      '^' .. modifier .. ' %s*%+'
    ),
    description
  )
end
print(
  'Command selection, shortcut registry and session boundaries passed: '
    .. modifier
)
