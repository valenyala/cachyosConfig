-- Minimal Hyprland config used only for the greetd login screen.
-- Mirrors the real session's monitor layout and custom `valen` XKB layout
-- (Hyprland 0.57+ Lua config syntax).

hl.monitor({ output = "DVI-D-1",  mode = "1920x1080@60",  position = "0x0",  scale = 1.25 })
hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@144", position = "auto", scale = 1.6 })
hl.monitor({ output = "DP-1",     mode = "1920x1080@60",  position = "auto", scale = 1.25 })

hl.config({
  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
  },
  animations = {
    enabled = false,
  },
  input = {
    kb_layout = "valen",
    kb_variant = "dvorak-alt-intl",
  },
})

hl.on("hyprland.start", function()
  hl.exec_cmd("hyprpaper -c /etc/greetd/hyprpaper.conf")
  hl.exec_cmd("/usr/local/libexec/greeter/apply-wallpapers.sh")
  hl.exec_cmd("/usr/local/libexec/greeter/gtkgreet-run")
end)
