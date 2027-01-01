pragma Singleton

// Everything the bar's look is made of that is *not* derived from the wallpaper:
// the geometry constants, the font stack, and the checked-in Catppuccin Mocha
// palette the bar wears until services/Colors.qml has a generated palette for
// the monitor a widget is on.
//
// This is the port of the static half of the old eww bar's eww.scss. The generated half
// (the per-monitor, per-zone wallpaper colours that eww.scss `@import`ed last)
// lives in services/Colors.qml instead, and every widget picks between the two
// the same way: generated when Colors has an entry for this monitor and zone,
// the values below when it does not.

import Quickshell
import QtQuick

Singleton {
    id: root

    // ---------------------------------------------------------------- fonts
    // One family, not the two eww.scss listed.
    //
    // eww named "Sarasa Gothic SC" after JetBrainsMono because GTK grows a label
    // to the *fallback* face's line metrics, and Noto Sans CJK -- which
    // fontconfig would otherwise have picked for a Chinese window title -- runs
    // taller than JetBrainsMono. The title pill grew, the bar's reserved area grew
    // with it, and tiled windows were nudged on every focus change.
    //
    // Qt does not do that: a Text keeps its primary family's metrics whatever the
    // fallback renders, measured at a flat 19px line height for Latin, CJK and
    // Nerd Font glyphs alike. So the fallback can be left to fontconfig, which on
    // this machine already answers a CJK codepoint with Sarasa ahead of Noto
    // (`fc-match -s "JetBrainsMono Nerd Font:charset=4f60"`). Naming it here is not
    // an option anyway -- the QML font value type has no `families`, only a single
    // `family`, and a comma-separated string is taken as one literal name.
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 14      // GTK's `font-size: 14px`, so pixelSize
    readonly property int wsFontSize: 20
    readonly property int trayFontSize: 15

    // ------------------------------------------------------------- geometry
    readonly property int barHeight: 34
    readonly property int pillRadius: 10
    readonly property int pillHPadding: 12
    readonly property int pillVPadding: 4

    // eww laid the pills out with `margin: 4px 3px` on each pill *plus* the
    // zone box's own `spacing`, and GTK adds the two rather than collapsing
    // them. Reproduced here as a single gap so the bar keeps its spacing:
    //   zone-r: 3 (margin) + 3 (spacing) + 3 (margin) = 9
    //   the tray's own items: 2 + 2 + 2 = 6
    readonly property int pillGap: 9
    readonly property int trayGap: 6
    readonly property int wsGap: 6
    // The bar box itself had `padding: 0 4px`.
    readonly property int barPadding: 4

    // Every pill on the bar is this tall, whatever it happens to contain.
    //
    // Each one used to size itself to its own content, and the contents are not
    // the same size, so neither were the pills: a 14px text pill came to 27px
    // (19px line + 4px padding either side), the tray's 15px icon to 23px, and
    // the workspaces -- 20px digits, a 27px line, padding on both the buttons
    // and the group -- to 35px, which is taller than the 34px bar itself. Only
    // the width should follow the content; the height is the bar's, not the
    // widget's.
    //
    // Still derived rather than a magic number: the base font's line box plus
    // the pill's vertical padding, which is what the text pills already were.
    // Math.ceil because a Text rounds its own implicitHeight up the same way
    // (JetBrainsMono at 14px measures 18.45 and lays out at 19).
    readonly property int pillHeight: Math.ceil(pillMetrics.height) + root.pillVPadding * 2

    TextMetrics {
        id: pillMetrics
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
        text: "0"
    }

    // Tray items whose StatusNotifierItem `id` is listed here are not drawn.
    // The id is the app's own, stable, lowercase name -- `ibus-ui-gtk3` --
    // not its title; `busctl --user get-property <bus> <path>
    // org.kde.StatusNotifierItem Id` reads it off a running item.
    //
    // ibus is hidden because the bar already has it: LanguageBadge draws the
    // active engine, so its tray icon is a second copy of the same state.
    readonly property var trayHidden: ["ibus-ui-gtk3"]

    // The same list, matched against a tray item's `title` instead. This exists
    // for apps that do not give themselves a stable id: older sunshine used
    // `trayid<pid>`, so it lands on a different id every launch and cannot be
    // named in trayHidden above. Matching is case-sensitive, and newer builds
    // title themselves `Sunshine`, hence both spellings.
    //
    // sunshine is hidden because the bar already has it: the StatusPill in
    // zone-r reads sunshine-status and toggles the stream, which is the only
    // thing the tray icon was being clicked for.
    readonly property var trayHiddenTitles: ["Sunshine", "sunshine"]

    // Window titles were `:limit-width 30` in eww. Elision needs a pixel width,
    // so this is 30 characters' worth of the monospace face, measured once in
    // modules/WindowTitle.qml rather than guessed at here.
    readonly property int titleLimitChars: 30

    // ------------------------------------------- Catppuccin Mocha (fallback)
    readonly property color base: "#1e1e2e"
    readonly property color mantle: "#181825"
    readonly property color crust: "#11111b"

    readonly property color text: "#cdd6f4"
    readonly property color subtext0: "#a6adc8"
    readonly property color subtext1: "#bac2de"
    readonly property color overlay0: "#6c7086"

    readonly property color surface0: "#313244"
    readonly property color surface1: "#45475a"

    readonly property color mauve: "#cba6f7"
    readonly property color lavender: "#b4befe"
    readonly property color blue: "#89b4fa"
    readonly property color teal: "#94e2d5"
    readonly property color sky: "#89dceb"
    readonly property color green: "#a6e3a1"
    readonly property color yellow: "#f9e2af"
    readonly property color peach: "#fab387"
    readonly property color red: "#f38ba8"

    // The fallback pills were all `rgba(<accent>, 0.4)` over a transparent bar.
    function tint(c: color): color {
        return Qt.rgba(c.r, c.g, c.b, 0.4);
    }

    // The same tint made opaque, for the pills in the hover drawers. Not simply
    // the accent at full strength: that is also the colour of the text on it.
    function solid(c: color): color {
        return Qt.tint(root.base, root.tint(c));
    }
}
