-- TODO: Review UWSM 0.28 and Hyprland 0.57 native Lua lifecycle APIs
-- (hl.reload_config, teardown/unload callbacks). Evaluate simpler
-- cursor/config setup and ensure reloads do not accumulate bindings,
-- callbacks or launch duplicate services; retain correct UWSM finalization.
-- Run once the compositor is ready.
hl.on('hyprland.start', function()
  hl.exec_cmd('@uwsm@ finalize QT_QPA_PLATFORM GDK_BACKEND')
  hl.exec_cmd('@hyprctl@ setcursor @cursorTheme@ @cursorSize@')
end)
