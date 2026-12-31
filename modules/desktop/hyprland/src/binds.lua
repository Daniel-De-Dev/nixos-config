-- TODO: Fix lsp to work on lua files here (via a repo specific .nvim file?)
local mainMod = 'SUPER'
local nested = '@nested@' == 'true'
local commands = dofile('@applicationsPath@')

-- TODO: Audit the shortcut registry against Hyprland 0.57's newer Lua
-- binding/dispatch/query API and stable IDs. Simplify only if action
-- descriptions, submaps, stale-selection rejection and nested ALT preview
-- semantics survive; run hyprland config/shortcut checks and AGS tests.
-- Expose supported actions to shortcut search alongside their keyboard bindings.
local actions = {}
nixos_shortcuts = {}

function nixos_shortcuts.list()
  local ids = {}
  for id, entry in pairs(actions) do
    if entry.binding.enabled and entry.binding.submap == '' then
      ids[#ids + 1] = id
    end
  end
  table.sort(ids)
  return '[' .. table.concat(ids, ',') .. ']'
end

function nixos_shortcuts.run(id, description)
  local entry = actions[id]
  assert(
    entry
      and entry.binding.enabled
      and entry.binding.submap == ''
      and entry.binding.description == description,
    'Shortcut changed or is unavailable; reopen shortcut search'
  )
  return hl.dispatch(entry.action)
end

-- In ALT preview mode, reserve CTRL + SHIFT for the original secondary ALT
-- modifier. A nested shortcut must not require SUPER (the host may intercept it),
-- and collapsing SUPER + ALT into ALT would alias distinct actions.
local function preview_keys(keys)
  if not nested or os.getenv('NIXOS_HYPRLAND_MOD') ~= 'ALT' then return keys end

  local parts = {}
  local present = {}
  for part in keys:gmatch('[^+]+') do
    local key = part:match('^%s*(.-)%s*$')
    parts[#parts + 1] = key
    present[key:upper()] = true
  end
  if not present.SUPER then return keys end

  local remapped = {}
  for _, key in ipairs(parts) do
    local name = key:upper()
    if name == 'SUPER' then
      remapped[#remapped + 1] = 'ALT'
    elseif name == 'ALT' then
      if not present.CTRL then remapped[#remapped + 1] = 'CTRL' end
      if not present.SHIFT then remapped[#remapped + 1] = 'SHIFT' end
    else
      remapped[#remapped + 1] = key
    end
  end
  return table.concat(remapped, ' + ')
end

-- Keep the complete key specification in native descriptions, including keycodes.
local function bind(keys, action, description, flags, launchable)
  keys = preview_keys(keys)
  flags = flags or {}
  flags.description = description .. ' [' .. keys .. ']'
  local binding = hl.bind(keys, action, flags)
  if
    binding
    and launchable ~= false
    and not (
      flags.mouse
      or flags.release
      or flags.long_press
      or flags.click
      or flags.drag
      or keys:find('mouse:', 1, true)
      or keys:find('switch:', 1, true)
      or keys == 'catchall'
    )
  then
    actions[tonumber(binding.arg)] = { binding = binding, action = action }
  end
  return binding
end

nixos_shortcuts.bind = bind

-- The composition supplies only installed/selected commands. Do not register
-- missing actions, including in the shortcut search registry.
local function bind_command(keys, role, description, args, flags)
  local command = commands[role]
  if command then
    return bind(
      keys,
      hl.dsp.exec_cmd(command .. (args or '')),
      description,
      flags
    )
  end
end

-- Hardware/session controls belong to the installed desktop.
local function host_command(...)
  if not nested then return bind_command(...) end
end

-- Core Applications
bind_command(mainMod .. ' + RETURN', 'terminal', 'Applications: Open terminal')
bind_command(mainMod .. ' + B', 'browser', 'Applications: Open browser')
bind_command(
  mainMod .. ' + E',
  'fileManager',
  'Applications: Open file manager'
)
-- TODO: Make the emoji picker consitantly styled, maybe integrated to the same
-- type of if not a simialry styled menu with fuzzy search ect, recently used ect
bind_command(
  mainMod .. ' + CTRL + E',
  'emojiPicker',
  'Applications: Open emoji picker'
)
bind_command(
  mainMod .. ' + CTRL + C',
  'calculator',
  'Applications: Open calculator'
)

-- Window State Management
bind(mainMod .. ' + Q', hl.dsp.window.close(), 'Windows: Close active window')
bind(
  mainMod .. ' + SHIFT + Q',
  hl.dsp.window.kill(),
  'Windows: Force kill active window'
)
bind(
  mainMod .. ' + F',
  hl.dsp.window.fullscreen({ mode = 'fullscreen', action = 'toggle' }),
  'Windows: Toggle fullscreen'
)
bind(
  mainMod .. ' + M',
  hl.dsp.window.fullscreen({ mode = 'maximized', action = 'toggle' }),
  'Windows: Toggle maximized state'
)
bind(
  mainMod .. ' + T',
  hl.dsp.window.float({ action = 'toggle' }),
  'Windows: Toggle floating state'
)
bind(
  mainMod .. ' + J',
  hl.dsp.layout('togglesplit'),
  'Layout: Toggle split orientation'
)
bind(
  mainMod .. ' + K',
  hl.dsp.layout('swapsplit'),
  'Layout: Swap split orientation'
)
bind(mainMod .. ' + G', hl.dsp.group.toggle(), 'Windows: Toggle window group')

-- Directional Window Management (Focus, Swap, Resize)
local steps = 50
local dirs = {
  left = { dir = 'l', rx = -steps, ry = 0 },
  right = { dir = 'r', rx = steps, ry = 0 },
  up = { dir = 'u', rx = 0, ry = -steps },
  down = { dir = 'd', rx = 0, ry = steps },
}

for key, data in pairs(dirs) do
  -- Move Focus
  bind(
    mainMod .. ' + ' .. key,
    hl.dsp.focus({ direction = data.dir }),
    'Windows: Focus ' .. key
  )

  -- Swap Window
  bind(
    mainMod .. ' + ALT + ' .. key,
    hl.dsp.window.swap({ direction = data.dir }),
    'Windows: Swap ' .. key
  )

  -- Resize Window
  bind(
    mainMod .. ' + SHIFT + ' .. key,
    hl.dsp.window.resize({
      x = data.rx,
      y = data.ry,
      relative = true,
    }),
    'Windows: Resize ' .. key,
    { repeating = true }
  )
end

-- Mouse Window Control
bind(
  mainMod .. ' + mouse:272',
  hl.dsp.window.drag(),
  'Windows: Drag with mouse',
  { mouse = true }
)
bind(
  mainMod .. ' + mouse:273',
  hl.dsp.window.resize(),
  'Windows: Resize with mouse',
  { mouse = true }
)

-- Workspaces & Navigation
for i = 1, 10 do
  local code = i + 9
  local ws = i

  -- Open workspace
  bind(
    mainMod .. ' + code:' .. code,
    hl.dsp.focus({ workspace = ws, on_current_monitor = false }),
    'Workspaces: Open workspace ' .. ws
  )

  -- Move active window to workspace
  bind(
    mainMod .. ' + SHIFT + code:' .. code,
    hl.dsp.window.move({ workspace = ws, follow = true }),
    'Workspaces: Move window to workspace ' .. ws
  )

  -- Move workspace to active monitor and focus on it
  bind(
    mainMod .. ' + CTRL + code:' .. code,
    hl.dsp.workspace.move({ workspace = ws, monitor = 'current' }),
    'Workspaces: Move workspace ' .. ws .. ' to current monitor'
  )
end

-- Special Workspace
bind(
  mainMod .. ' + SHIFT + S',
  hl.dsp.window.move({ workspace = 'special:magic', follow = true }),
  'Workspaces: Move window to special workspace'
)

-- For toggling special workspace
bind(
  mainMod .. ' + S',
  hl.dsp.workspace.toggle_special('magic'),
  'Workspaces: Toggle special workspace'
)

-- Workspace Navigation
bind(
  mainMod .. ' + Tab',
  hl.dsp.focus({ workspace = 'm+1' }),
  'Workspaces: Next on current monitor'
)
bind(
  mainMod .. ' + SHIFT + Tab',
  hl.dsp.focus({ workspace = 'm-1' }),
  'Workspaces: Previous on current monitor'
)

-- Workspace Navigation
bind(
  mainMod .. ' + mouse_down',
  hl.dsp.focus({ workspace = 'e+1' }),
  'Workspaces: Scroll to next workspace'
)
bind(
  mainMod .. ' + mouse_up',
  hl.dsp.focus({ workspace = 'e-1' }),
  'Workspaces: Scroll to previous workspace'
)

-- Empty Workspace
bind(
  mainMod .. ' + CTRL + down',
  hl.dsp.focus({ workspace = 'empty' }),
  'Workspaces: Open empty workspace'
)

-- System & Media Controls (Function Keys)
host_command(
  'XF86AudioRaiseVolume',
  'volume',
  'Audio: Raise volume',
  ' set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+',
  { repeating = true }
)
host_command(
  'XF86AudioLowerVolume',
  'volume',
  'Audio: Lower volume',
  ' set-volume @DEFAULT_AUDIO_SINK@ 5%-',
  { repeating = true }
)
host_command(
  'XF86AudioMute',
  'volume',
  'Audio: Toggle output mute',
  ' set-mute @DEFAULT_AUDIO_SINK@ toggle'
)
host_command(
  'XF86AudioMicMute',
  'volume',
  'Audio: Toggle microphone mute',
  ' set-mute @DEFAULT_SOURCE@ toggle'
)

host_command('XF86AudioPlay', 'media', 'Media: Play or pause', ' play-pause')
host_command('XF86AudioPause', 'media', 'Media: Pause', ' pause')
host_command('XF86AudioNext', 'media', 'Media: Next track', ' next')
host_command('XF86AudioPrev', 'media', 'Media: Previous track', ' previous')

host_command(
  'XF86MonBrightnessUp',
  'brightness',
  'Display: Increase brightness',
  ' -q s +10%'
)
host_command(
  'XF86MonBrightnessDown',
  'brightness',
  'Display: Decrease brightness',
  ' -q s 10%-'
)

bind_command('XF86Calculator', 'calculator', 'Applications: Open calculator')

-- Planned AGS utility bindings
-- TODO: SUPER + CTRL + Q: open the power menu.
-- TODO: SUPER + SHIFT + B: reload or restart the shell.

-- Screenshots
bind_command(
  mainMod .. ' + PRINT',
  'screenshot',
  'Capture: Screenshot screen',
  ' screen'
)
bind_command(
  mainMod .. ' + ALT + S',
  'screenshot',
  'Capture: Screenshot area',
  ' area'
)
bind_command(
  mainMod .. ' + ALT + F',
  'screenshot',
  'Capture: Screenshot active window',
  ' active'
)

-- Screen Recording (installed profile only)
host_command(
  mainMod .. ' + ALT + R',
  'recording',
  'Capture: Record screen or stop recording',
  ' screen'
)
host_command(
  mainMod .. ' + SHIFT + R',
  'recording',
  'Capture: Record area or stop recording',
  ' area'
)
host_command(
  mainMod .. ' + CTRL + ALT + R',
  'recording',
  'Capture: Record screen with microphone or stop recording',
  ' screen --mic'
)
host_command(
  mainMod .. ' + CTRL + SHIFT + R',
  'recording',
  'Capture: Record area with microphone or stop recording',
  ' area --mic'
)

-- TODO: Implement Blue light filter logic (time based and binds)

-- Helper function to dynamically calculate and apply the new zoom level
local function adjust_zoom(step)
  local current_zoom = hl.get_config('cursor:zoom_factor')

  if not current_zoom then current_zoom = 1.0 end

  local new_zoom = current_zoom + step

  -- Prevent zooming out past the default 1.0 scale
  if new_zoom < 1.0 then new_zoom = 1.0 end

  -- Apply the new zoom factor
  hl.config({
    cursor = {
      zoom_factor = new_zoom,
    },
  })
end

-- TODO: make it so touchpad pinches require SUPER at least to be pressed,
-- as now it zooms by simply gesturing on the mouse pad.

-- Increase display zoom
bind(
  mainMod .. ' + SHIFT + mouse_down',
  function() adjust_zoom(0.5) end,
  'Display: Zoom in'
)

-- Decrease display zoom
bind(
  mainMod .. ' + SHIFT + mouse_up',
  function() adjust_zoom(-0.5) end,
  'Display: Zoom out'
)

-- Reset display zoom
bind(
  mainMod .. ' + SHIFT + Z',
  function()
    hl.config({
      cursor = {
        zoom_factor = 1.0,
      },
    })
  end,
  'Display: Reset zoom'
)

-- Planned AGS keyboard preview binding
-- TODO: SUPER + I: show the layout preview on press and hide it on release.
