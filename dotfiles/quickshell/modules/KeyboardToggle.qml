// Puts an on-screen keyboard on *this* monitor. Lives in BottomDock, ahead of
// CopyKey and CutKey.
//
// Every monitor's dock carries one, and each one names its own monitor, so the
// keyboard follows the screen whose button was clicked -- see programs/desktop/keyboard.nix
// for how a wvkbd surface that cannot ask for an output ends up on the right one.
//
// Only one keyboard exists at a time. Clicking the lit button closes it;
// clicking another monitor's button moves it there. The lit pill is the
// inverted treatment the rest of the bar uses for "on": the zone's text colour
// as the fill, and the colour that palette reserves for text drawn on top of it.
//
// The glyph is the outline keyboard, not the solid one LanguageBadge wears --
// those two sit on the same bar and mean different things (that one is the
// active input engine, this one is a keyboard on the glass).

import QtQuick
import Quickshell
import qs.config
import qs.services

Pill {
    id: root

    required property string monitor
    required property ZonePalette zone

    readonly property bool up: Keyboard.output === root.monitor

    text: "󰥻"
    tooltip: root.up ? "On-screen keyboard -- click to close" : `On-screen keyboard on ${root.monitor}`

    fg: {
        if (root.zone.valid)
            return root.up ? root.zone.on : root.zone.fg;
        return root.up ? Appearance.crust : Appearance.teal;
    }

    color: {
        if (root.zone.valid)
            return root.up ? root.zone.fg : root.zone.pill;
        return root.up ? Appearance.teal : Appearance.tint(Appearance.teal);
    }

    TapHandler {
        onTapped: Quickshell.execDetached(["vkbd-toggle", root.monitor])
    }
}
