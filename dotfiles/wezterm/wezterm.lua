local wezterm = require 'wezterm'

local mux = wezterm.mux
wezterm.on("gui-startup", function (cmd)
  local _, _, window=  mux.spawn_window(cmd or {})
  window:gui_window():maximize()
end)

local config = wezterm.config_builder()

config.color_scheme='Panda (Gogh)'
config.window_background_opacity=0.9
config.font_size=16.0
config.window_decorations='RESIZE'

config.mouse_bindings = {
  {
    event = { Down = { streak = 1, button = { WheelUp = 1 } } },
    mods = 'NONE',
    action = wezterm.action.ScrollByLine(-8),
  },
  {
    event = { Down = { streak = 1, button = { WheelDown = 1 } } },
    mods = 'NONE',
    action = wezterm.action.ScrollByLine(8),
  },
}

return config
