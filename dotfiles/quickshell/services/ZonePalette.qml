// One bar zone's wallpaper-derived colours, as the widgets in that zone consume
// them.
//
// `source` is one entry out of services/Colors.qml -- the six values
// scripts/wallcolors.awk derives per zone. Everything else the old stylesheet
// spelled out was an alpha of the pill's base colour, so those are computed here
// instead of being generated; see the `block()` function this replaces in
// the old eww bar's wallcolors.sh.
//
// `valid` is false until a palette actually lands for this monitor and zone -- on
// a fresh boot, on a monitor hyprpaper has no wallpaper for, or when wallcolors.sh
// is not running at all. Every widget falls back to its own Catppuccin colour from
// config/Appearance.qml while it is, which is exactly what the checked-in half of
// eww.scss did.

import QtQuick

QtObject {
    id: root

    // { fg, dim, on, alert, base, alpha }, or null.
    property var source: null

    readonly property bool valid: root.source !== null && root.source !== undefined

    readonly property color fg: root.valid ? root.source.fg : "#cdd6f4"        // primary text on a pill
    readonly property color dim: root.valid ? root.source.dim : "#a6adc8"      // de-emphasised text
    readonly property color on: root.valid ? root.source.on : "#11111b"        // text *on top of* fg, i.e. an inverted hover
    readonly property color alert: root.valid ? root.source.alert : "#f38ba8"  // kill button, disconnected network, Chinese badge
    readonly property color base: root.valid ? root.source.base : "#313244"    // the pill fill, before opacity
    readonly property real alphaValue: root.valid ? root.source.alpha : 0.60

    // The pill as drawn: a translucent tint, never an opaque block. wallcolors.awk
    // picks `fg` for contrast against *this* composite, not against `base`.
    readonly property color pill: Qt.rgba(base.r, base.g, base.b, alphaValue)
    // De-emphasised states (volume muted, ibus off) sit further back.
    readonly property color faint: Qt.rgba(base.r, base.g, base.b, 0.22)
    // The centre zone's title/close pair, and the workspaces strip. Both sit over
    // something busier than a flat wallpaper crop -- the focused window's own
    // content in one case, the workspace buttons in the other -- where `faint`
    // reads poorly and the full pill opacity does not.
    readonly property color center: Qt.rgba(base.r, base.g, base.b, 0.60)
    // Everything that drops out of the bar on hover. Opaque, because what is
    // behind a drawer is usually a window full of text rather than wallpaper.
    readonly property color panel: root.base
}
