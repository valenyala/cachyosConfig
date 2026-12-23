------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
--
-- Positions are explicit, not `auto`. They are exactly what auto resolved to
-- -- 1920/1.25 = 1536 logical for DVI-D-1, then 2560/1.6 = 1600 for HDMI-A-1 --
-- but auto means "to the right of everything placed so far", so it recomputes
-- whenever any output appears. The virtual screen from nixos/wayvnc.nix is an
-- output, and under auto it shoved these two 1280px to the right every time it
-- came up. Pinning them makes the layout independent of what else is attached.
hl.monitor({ output = "DVI-D-1",  mode = "1920x1080@60",  position = "0x0",    scale = 1.25 })
hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@144", position = "1536x0", scale = 1.6 })
-- hl.monitor({ output = "DP-1", disabled = true })
hl.monitor({ output = "DP-1",     mode = "1920x1080@60",  position = "3136x0", scale = 1.25 })

-- The virtual screens cannot be pinned the same way. Their outputs are headless
-- ones created at runtime, and where each one belongs depends on whether the
-- other is up -- so a rule here could only ever be right for one of the two
-- arrangements. They get a runtime `hl.monitor` instead, applied by
-- virtual-screens-place (lib/virtual-screens.nix), which is the one place that
-- knows the whole row.
--
-- Sunshine's screen is not even up most of the time: it is built when a
-- Moonlight client connects, at the size that client asked for, and removed
-- when the session ends. See nixos/sunshine.nix.
--
-- A config reload wipes runtime rules, which is exactly what dropped the
-- virtual screen back to `auto` -- i.e. off to the right of DP-1 -- every time
-- this file was reloaded. Old-style `exec` (unlike `exec-once`) reran on every
-- reload, so this is hooked to both `hyprland.start` and `config.reloaded` to
-- put the geometry back right after the rules above are re-applied. It is a
-- no-op when no virtual screen is up. The other half of the fix is in
-- hypridle.conf, for the resume case, which does not come through here.
local function placeVirtualScreens()
    hl.exec_cmd("virtual-screens-place")
end
hl.on("hyprland.start", placeVirtualScreens)
hl.on("config.reloaded", placeVirtualScreens)


---------------------
---- MY PROGRAMS ----
---------------------

-- See https://wiki.hypr.land/Configuring/Basics/Variables/

-- Set programs that you use
local terminal    = "kitty"
local fileManager = "atlas"
local menu        = "wofi --show drun,run"


-------------------
---- AUTOSTART ----
-------------------

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:

hl.on("hyprland.start", function()
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    -- hl.exec_cmd(terminal)
    hl.exec_cmd("hypridle")
    -- wallpaper behind the special workspaces, SUPER+S/N/T (parks the windows underneath)
    hl.exec_cmd("~/.config/hypr/scripts/special-wallpaper.sh")
    -- Bar: quickshell draws the widgets. One process for every monitor, and it
    -- follows monitor hotplug on its own, so there is no launcher script here -- see the
    -- note at the top of ~/.config/quickshell/shell.qml.
    -- It also renders a real system tray, which is why there is no longer a
    -- hand-drawn one (or the tray-only Waybar that predated it).
    --
    -- Waybar is still installed and configured. To go back, swap the two lines
    -- below for hl.exec_cmd("waybar").
    hl.exec_cmd("quickshell")
    -- Recolours the bar from each monitor's wallpaper (it follows
    -- randomizeWallpapers.sh below, and any wallpaper set by hand). Separate from
    -- the bar so a crash here only costs the colours -- the bar itself keeps its
    -- checked-in fallback palette.
    hl.exec_cmd("~/.config/quickshell/scripts/wallcolors.sh")
    -- hl.exec_cmd("nm-applet")
    -- ibus starts below, chained onto dbus-update-activation-environment -- its unit
    -- needs WAYLAND_DISPLAY in the systemd user manager, which that line is what
    -- provides.
    hl.exec_cmd("~/.config/hypr/randomizeWallpapers.sh")
    -- Same wallpapers, but as Brave's new-tab backgrounds. Must run before Brave is
    -- launched -- it rewrites its own Preferences on exit and would undo this.
    hl.exec_cmd("~/.config/hypr/scripts/brave-ntp-wallpapers.sh")
    hl.exec_cmd("~/.scripts/a2n.sh")
    -- One call, in this order, on purpose. ibus.service (programs/desktop/input.nix)
    -- is a plain user unit with no WantedBy -- there is no graphical-session.target
    -- in this session to hang it off, and it cannot start before the systemd user
    -- manager has WAYLAND_DISPLAY. Two separate calls would race.
    --
    -- The rm forces English at login: ibus remembers the last-used engine (dconf
    -- engines-order) and would otherwise come up in rime days after a Chinese
    -- session. The unit's ExecStartPost reads that file, so deleting it means
    -- "no preference", which it reads as English. See ibus-engine.sh.
    hl.exec_cmd([[sh -c 'dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP; rm -f "$XDG_RUNTIME_DIR/ibus-last-engine"; systemctl --user restart ibus.service']])
    -- LAN audio server for the Android app. --auto waits for the network, then
    -- rebinds to the interface picked last time without asking; if that interface
    -- is gone it opens a wofi picker instead. Defined in nixos/audio-share.nix.
    hl.exec_cmd("audio-share-up --auto --background")
    -- Moonlight host. It listens from here on, with no virtual screen behind it
    -- until a client actually connects -- Sunshine's own prep command builds
    -- one then, sized to whatever that client asked for. Needs this session's
    -- environment for its capture and for the hyprctl calls that prep command
    -- makes, which is why it starts here rather than from a systemd user unit.
    -- Defined in nixos/sunshine.nix.
    hl.exec_cmd("sunshine-server")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/

hl.env("HYPRCURSOR_THEME", "hollow-knight-cursor")
hl.env("XCURSOR_THEME", "hollow-knight-cursor")
hl.env("HYPRCURSOR_SIZE", "40")
hl.env("XCURSOR_SIZE", "40")
hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("GBM_BACKEND", "nvidia-drm")
hl.env("SUDO_ASKPASS", "/home/valenyala/.config/cachyos/scripts/askpass.sh")

-- environment.d/10-user-path.conf only reaches the systemd --user manager, not
-- this process (the display manager starts Hyprland), so ~/.local/bin was
-- missing here. Without it, binds like fileManager fail and wofi's drun hides
-- any .desktop entry whose Exec it cannot find on PATH (Atlas). Guarded so a
-- config reload does not prepend it again.
do
    local userBin = os.getenv("HOME") .. "/.local/bin"
    local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
    if not (":" .. path .. ":"):find(":" .. userBin .. ":", 1, true) then
        hl.env("PATH", userBin .. ":" .. path)
    end
end


-----------------------
----- PERMISSIONS -----
-----------------------

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Permissions/
-- Please note permission changes here require a Hyprland restart and are not applied on-the-fly
-- for security reasons

-- hl.config({
--   ecosystem = {
--     enforce_permissions = true,
--   },
-- })

-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")
-- hl.permission("/usr/(bin|local/bin)/hyprpm", "plugin", "allow")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Refer to https://wiki.hypr.land/Configuring/Basics/Variables/
hl.config({
    general = {
        gaps_in  = 5,
        -- bottom = the quickshell bottom dock's height (keyHeight + topPadding
        -- in ~/.config/quickshell/modules/BottomDock.qml), so tiled windows
        -- stop where the dock starts. Change the two together.
        gaps_out = { top = 5, right = 5, bottom = 10, left = 5 },

        border_size = 2,

        -- https://wiki.hypr.land/Configuring/Basics/Variables/#variable-types for info about colors
        col = {
            active_border   = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
            inactive_border = "rgba(595959aa)",
        },

        -- Set to true enable resizing windows by clicking and dragging on borders and gaps
        resize_on_border = false,

        -- Please see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Tearing/ before you turn this on
        allow_tearing = false,

        layout = "dwindle",
    },

    -- https://wiki.hypr.land/Configuring/Basics/Variables/#decoration
    decoration = {
        rounding       = 10,
        rounding_power = 2,

        -- Change transparency of focused and unfocused windows
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },

        -- https://wiki.hypr.land/Configuring/Basics/Variables/#blur
        blur = {
            enabled  = false,
            size     = 3,
            passes   = 1,

            vibrancy = 0.1696,
        },
    },

    -- https://wiki.hypr.land/Configuring/Basics/Variables/#animations
    animations = {
        enabled = true,
    },
})

-- Default curves, see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/#curves
--        NAME,           X0,   Y0,   X1,   Y1
hl.curve("easeOutQuint",   { type = "bezier", points = { { 0.23, 1 },    { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear",         { type = "bezier", points = { { 0, 0 },       { 1, 1 } } })
hl.curve("almostLinear",   { type = "bezier", points = { { 0.5, 0.5 },   { 0.75, 1 } } })
hl.curve("quick",          { type = "bezier", points = { { 0.15, 0 },    { 0.1, 1 } } })

-- Default animations, see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
--            NAME,          ONOFF,          SPEED, CURVE,        [STYLE]
hl.animation({ leaf = "global",        enabled = true, speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.1,  bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 7,    bezier = "quick" })

-- Ref https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/
-- "Smart gaps" / "No gaps when only"
-- uncomment all if you wish to use that.
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]", gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({ match = { float = false, workspace = "w[tv1]" }, border_size = 0 })
-- hl.window_rule({ match = { float = false, workspace = "w[tv1]" }, rounding = 0 })
-- hl.window_rule({ match = { float = false, workspace = "f[1]" }, border_size = 0 })
-- hl.window_rule({ match = { float = false, workspace = "f[1]" }, rounding = 0 })

-- See https://wiki.hypr.land/Configuring/Layouts/Dwindle-Layout/ for more
-- hl.config({
--   dwindle = {
--     pseudotile = true, -- Master switch for pseudotiling. Enabling is bound to mainMod + P in the keybinds section below
--     preserve_split = true, -- You probably want this
--   },
-- })

-- See https://wiki.hypr.land/Configuring/Layouts/Master-Layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

-- https://wiki.hypr.land/Configuring/Basics/Variables/#misc
hl.config({
    misc = {
        force_default_wallpaper = 1, -- Set to 0 or 1 to disable the anime mascot wallpapers
        disable_hyprland_logo   = false, -- If true disables the random hyprland logo / anime girl background. :(
        mouse_move_enables_dpms = true,
        key_press_enables_dpms  = true,
    },
    -- Keep HDMI-A-1 (Samsung LC32G5xT) in SDR instead of auto-switching to HDR
    -- and triggering an HDMI InfoFrame modeset when entering/exiting fullscreen.
    render = {
        cm_auto_hdr = 0,
    },
})


---------------
---- INPUT ----
---------------

-- https://wiki.hypr.land/Configuring/Basics/Variables/#input
hl.config({
    input = {
        -- "valen" is ~/.config/cachyos/xkb/symbols/valen, installed to /etc/xkb by
        -- system/01-base-locale-xkb.sh: us(dvorak-alt-intl) plus ñ and the acute vowels.
        kb_layout  = "valen",
        -- kb_variant =
        kb_variant = "dvorak-alt-intl",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        follow_mouse = 1,

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad = {
            natural_scroll = false,
        },
    },
})

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Example per-device config
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Devices/ for more
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})


---------------------
---- KEYBINDINGS ----
---------------------

-- See https://wiki.hypr.land/Configuring/Basics/Binds/
local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/Configuring/Basics/Binds/ for more
-- hl.bind(mainMod .. " + T", hl.dsp.layout("tile"))
-- hl.bind(mainMod .. " + Z", hl.dsp.layout("stack"))
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exit())
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("brave --password-store=basic"))
-- hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())    -- dwindle
-- hl.bind(mainMod .. " + Z", hl.dsp.layout("togglesplit"))    -- dwindle
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd("~/.scripts/swich.sh"))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
-- The screensaver and the lock, on P and SHIFT+P: the same picture, one of them
-- with the session still unlocked behind it. P was free because the dwindle
-- pseudotile bind above it has been commented out since this file was written.
--
-- Fires on press like every other bind here, which is why screensaver.qml waits
-- half a second before it will accept a dismiss -- SUPER and P are still held
-- down when its surfaces map, and it has keyboard focus by then. See the note
-- there.
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("~/.config/hypr/scripts/screensaver.sh"))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd("~/.config/hypr/scripts/lock.sh"))
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd([[grim -g "$(slurp)" - | wl-copy]]))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd([[grim -g "$(slurp)" ~/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png]]))
-- Plain bind (on press) again: releasing this chord re-woke the monitors either
-- way -- key_press_enables_dpms does not distinguish a press from a release --
-- so the script suspends that path around the blank instead, and firing on
-- release bought nothing but a slower keybind. See monitors-off.sh.
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("~/.config/hypr/scripts/monitors-off.sh"))
hl.bind(mainMod .. " + O", hl.dsp.exec_cmd("~/.config/hypr/scripts/monitors-on.sh"))

-- ProtoArc EM11 NL side buttons: back pastes, forward presses Enter, and holding
-- Shift on the keyboard turns them into Ctrl+Shift+V (for terminals) and
-- Shift+Enter. Copying lives on the quickshell bottom dock. Its 2.4G
-- receiver ("Compx 2.4G Receiver", 25a7:fa61) reports them as plain BTN_SIDE
-- (mouse:275) and BTN_EXTRA (mouse:276), so there is nothing to install --
-- Hyprland binds them directly, and since it knows the keyboard modifiers
-- itself, the Shift variant is just a second bind. The binds consume the click,
-- so browsers no longer see back/forward from this mouse.
--
-- send_shortcut rather than wtype or a uinput keypress: Hyprland resolves the
-- keysym against the keymap it is about to send the event with, so Ctrl+V is V
-- whatever layout (valen/dvorak) or ibus engine is active, and it uploads no
-- keymap of its own. wtype does upload one, and Hyprland broadcasts it to every
-- client without restoring the real one until the next focus change.
--
-- The DPI button cannot be bound: it cycles the mouse's own 1000/1600/2400 DPI
-- in firmware and sends nothing to the host on any of the receiver's interfaces.
hl.bind("mouse:275",         hl.dsp.send_shortcut({ mods = "CTRL",       key = "V",      window = "activewindow" }))
hl.bind("SHIFT + mouse:275", hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = "V",      window = "activewindow" }))
hl.bind("mouse:276",         hl.dsp.send_shortcut({ mods = "",           key = "Return", window = "activewindow" }))
hl.bind("SHIFT + mouse:276", hl.dsp.send_shortcut({ mods = "SHIFT",      key = "Return", window = "activewindow" }))

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "l" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "r" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "u" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "d" }))
hl.bind(mainMod .. " + h", hl.dsp.focus({ direction = "l" }))
hl.bind(mainMod .. " + l", hl.dsp.focus({ direction = "r" }))
hl.bind(mainMod .. " + k", hl.dsp.focus({ direction = "u" }))
hl.bind(mainMod .. " + j", hl.dsp.focus({ direction = "d" }))

-- Switch workspaces with mainMod + [0-9]
hl.bind(mainMod .. " + 1", hl.dsp.focus({ workspace = 1 }))
hl.bind(mainMod .. " + 2", hl.dsp.focus({ workspace = 2 }))
hl.bind(mainMod .. " + 3", hl.dsp.focus({ workspace = 3 }))
hl.bind(mainMod .. " + 4", hl.dsp.focus({ workspace = 4 }))
hl.bind(mainMod .. " + 5", hl.dsp.focus({ workspace = 5 }))
hl.bind(mainMod .. " + 6", hl.dsp.focus({ workspace = 6 }))
hl.bind(mainMod .. " + 7", hl.dsp.focus({ workspace = 7 }))
hl.bind(mainMod .. " + 8", hl.dsp.focus({ workspace = 8 }))
hl.bind(mainMod .. " + 9", hl.dsp.focus({ workspace = 9 }))
hl.bind(mainMod .. " + 0", hl.dsp.focus({ workspace = 10 }))

-- Move active window to a workspace with mainMod + SHIFT + [0-9]
hl.bind(mainMod .. " + SHIFT + 1", hl.dsp.window.move({ workspace = 1 }))
hl.bind(mainMod .. " + SHIFT + 2", hl.dsp.window.move({ workspace = 2 }))
hl.bind(mainMod .. " + SHIFT + 3", hl.dsp.window.move({ workspace = 3 }))
hl.bind(mainMod .. " + SHIFT + 4", hl.dsp.window.move({ workspace = 4 }))
hl.bind(mainMod .. " + SHIFT + 5", hl.dsp.window.move({ workspace = 5 }))
hl.bind(mainMod .. " + SHIFT + 6", hl.dsp.window.move({ workspace = 6 }))
hl.bind(mainMod .. " + SHIFT + 7", hl.dsp.window.move({ workspace = 7 }))
hl.bind(mainMod .. " + SHIFT + 8", hl.dsp.window.move({ workspace = 8 }))
hl.bind(mainMod .. " + SHIFT + 9", hl.dsp.window.move({ workspace = 9 }))
hl.bind(mainMod .. " + SHIFT + 0", hl.dsp.window.move({ workspace = 10 }))

hl.bind(mainMod .. " + SHIFT + H", hl.dsp.window.move({ direction = "l" }))
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.window.move({ direction = "r" }))
-- Vertically these send the window to the monitor above/below instead of moving
-- it inside the layout: `monitor` is what makes window.move cross screens, and a
-- bare u/d has nowhere to go anyway once a workspace is a single row of windows.
hl.bind(mainMod .. " + SHIFT + K", hl.dsp.window.move({ monitor = "u", follow = true }))
hl.bind(mainMod .. " + SHIFT + J", hl.dsp.window.move({ monitor = "d", follow = true }))
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "l" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "r" }))
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.move({ monitor = "u", follow = true }))
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.move({ monitor = "d", follow = true }))
hl.bind(mainMod .. " + CTRL + H", hl.dsp.workspace.move({ monitor = "-1" }))  -- next monitor
hl.bind(mainMod .. " + CTRL + L", hl.dsp.workspace.move({ monitor = "+1" }))  -- previous monitor
hl.bind(mainMod .. " + CTRL + left",  hl.dsp.workspace.move({ monitor = "-1" }))  -- next monitor
hl.bind(mainMod .. " + CTRL + right", hl.dsp.workspace.move({ monitor = "+1" }))  -- previous monitor
-- Vertical twin of the two above. +1/-1 walks the monitor list, which has no
-- vertical sense, so these name a direction instead: u/d pick whatever monitor
-- sits above/below the current one, and do nothing when there is none. The three
-- physical screens are all on the y=0 row (see the monitor lines at the top), so
-- today J is really "push this workspace onto HEADLESS-3", the virtual screen
-- wayvnc and sunshine stream, which sits below them -- and K brings it back.
hl.bind(mainMod .. " + CTRL + K", hl.dsp.workspace.move({ monitor = "u" }))
hl.bind(mainMod .. " + CTRL + J", hl.dsp.workspace.move({ monitor = "d" }))
hl.bind(mainMod .. " + CTRL + up",   hl.dsp.workspace.move({ monitor = "u" }))
hl.bind(mainMod .. " + CTRL + down", hl.dsp.workspace.move({ monitor = "d" }))
hl.bind(mainMod .. " + ALT + L", hl.dsp.focus({ workspace = "m+1" }))
hl.bind(mainMod .. " + ALT + H", hl.dsp.focus({ workspace = "m-1" }))

-- hl.bind("CTRL + ALT + 6", hl.dsp.exec_cmd("for i in {1..20}; do wtype -k Return; sleep 0.2; wtype -k Return; done; notify-send 1;"))

hl.workspace_rule({ workspace = "1", monitor = "DVI-D-1", default = true })
hl.workspace_rule({ workspace = "2", monitor = "DVI-D-1" })
hl.workspace_rule({ workspace = "3", monitor = "HDMI-A-1" })
hl.workspace_rule({ workspace = "4", monitor = "HDMI-A-1" })
hl.workspace_rule({ workspace = "5", monitor = "DP-1" })
hl.workspace_rule({ workspace = "6", monitor = "DP-1" })

hl.workspace_rule({ workspace = "10", monitor = "HDMI-A-1" })


-- Monitor setup
hl.bind("CTRL + ALT + bracketleft", hl.dsp.exec_cmd("~/.config/hypr/scripts/toggleLeftMonitor.sh"))
hl.bind("CTRL + ALT + bracketright", hl.dsp.exec_cmd("~/.config/hypr/scripts/toggleRightMonitor.sh"))
-- A virtual fourth screen below HDMI-A-1, served over VNC so a tablet can be
-- it. The script comes from nixos/wayvnc.nix (system-side, so it needs a
-- rebuild rather than just an hms) -- geometry and port live there too.
hl.bind("CTRL + ALT + backslash", hl.dsp.exec_cmd("wayvnc-toggle"))
-- The same idea streamed as video instead of VNC tiles, for when the tablet is
-- showing something that moves. There is nothing to switch on: the Moonlight
-- host listens from login and builds its own screen when a client connects.
--
-- So this is an off switch with no on: it drops whatever session is connected
-- and takes the screen with it. Worth having because a Moonlight client that
-- closes without quitting the app leaves the session -- and the screen -- up
-- on this side. From nixos/sunshine.nix; client side is Moonlight.
hl.bind("CTRL + SHIFT + backslash", hl.dsp.exec_cmd("sunshine-kick"))
-- hl.bind(powerMod .. " + z", hl.dsp.exec_cmd("/sbin/shutdown now"))
-- hl.bind(powerMod .. " + v", hl.dsp.exec_cmd("~/.config/i3/lockScreen.sh && systemctl suspend"))
-- hl.bind(powerMod .. " + w", hl.dsp.exec_cmd("/sbin/reboot"))
-- hl.bind(powerMod .. " + m", hl.dsp.exec_cmd("~/.config/i3/lockScreen.sh && systemctl hibernate"))
hl.bind("CTRL + ALT + SEMICOLON", hl.dsp.exec_cmd("shutdown now"))
hl.bind("CTRL + ALT + Q", hl.dsp.exec_cmd("~/.config/hypr/scripts/lock.sh & sleep 1 && systemctl suspend"))
hl.bind("CTRL + ALT + J", hl.dsp.exec_cmd("reboot"))
hl.bind("CTRL + ALT + K", hl.dsp.exec_cmd("~/.config/hypr/scripts/lock.sh & sleep 1 && systemctl hibernate"))

-- special workspaces
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("terminal"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:terminal" }))
hl.workspace_rule({
    workspace         = "special:terminal",
    gaps_out          = 0,
    gaps_in           = 0,
    no_shadow         = true,
    decorate          = true,
})
hl.on("workspace.created", function(ws)
    if ws.addressable_name == "special:terminal" and ws.is_empty then
        hl.exec_cmd(terminal, { workspace = ws.addressable_name .. " silent" })
    end
end)
hl.bind(mainMod .. " + N", hl.dsp.workspace.toggle_special("background"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.window.move({ workspace = "special:background" }))
hl.bind(mainMod .. " + T", hl.dsp.workspace.toggle_special("background2"))
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.window.move({ workspace = "special:background2" }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e+1" }))

hl.bind("CTRL + SHIFT + ALT + RETURN", hl.dsp.exec_cmd([[echo "click left" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + backslash", hl.dsp.exec_cmd([[echo "click right" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + N", hl.dsp.exec_cmd([[echo "mousemove 150 0" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + H", hl.dsp.exec_cmd([[echo "mousemove -150 0" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + C", hl.dsp.exec_cmd([[echo "mousemove 0 -150" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + T", hl.dsp.exec_cmd([[echo "mousemove 0 150" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + right", hl.dsp.exec_cmd([[echo "mousemove 25 0" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + left", hl.dsp.exec_cmd([[echo "mousemove -25 0" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + up", hl.dsp.exec_cmd([[echo "mousemove 0 -25" | dotool]]))
hl.bind("CTRL + SHIFT + ALT + down", hl.dsp.exec_cmd([[echo "mousemove 0 25" | dotool]]))

hl.bind("CTRL + SHIFT + ALT + 1", hl.dsp.exec_cmd("~/.scripts/dvorak.sh"))
hl.bind("CTRL + SHIFT + ALT + 2", hl.dsp.exec_cmd("~/.scripts/rime.sh"))
hl.bind("CTRL + SHIFT + ALT + 3", hl.dsp.exec_cmd("~/.scripts/qwerty.sh"))


-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/ for more
-- See https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/ for workspace rules

-- Example windowrule
-- hl.window_rule({ match = { class = "^(kitty)$", title = "^(kitty)$" }, float = true })

-- Ignore maximize requests from apps. You'll probably like this.
-- hl.window_rule({ match = { class = ".*" }, suppress_event = "maximize" })
hl.config({
    xwayland = {
        enabled             = true,
        force_zero_scaling  = true,
    },
})
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("CLUTTER_BACKEND", "wayland")
-- Fix some dragging issues with XWayland
-- hl.window_rule({ match = { class = "^(ibus-ui-gtk3)$" }, float = true })
-- hl.window_rule({ match = { class = "^(ibus-ui-gtk3)$" }, stay_focused = true })
-- hl.window_rule({ match = { class = "^(ibus-ui-gtk3)$" }, border_size = 0 })
-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.config({
    binds = {
        drag_threshold = 10,
    },
})
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
