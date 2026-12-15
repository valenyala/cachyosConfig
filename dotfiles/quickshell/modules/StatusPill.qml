// The two virtual-screen indicators (wayvnc, sunshine). Identical in every way
// except which status they read and which toggle they run, so they are one
// component -- eww had them as two near-identical widgets.
//
// Each is visible only while its screen is up, which is what an empty `text`
// from the status command means.

import QtQuick
import Quickshell
import qs.config
import qs.services

Pill {
    id: root

    required property ZonePalette zone
    required property color accent      // the Catppuccin fallback colour
    required property string toggle     // the command a click runs

    visible: root.text !== ""
    fg: root.zone.valid ? root.zone.fg : root.accent
    color: root.zone.valid ? root.zone.pill : Appearance.tint(root.accent)

    TapHandler {
        onTapped: Quickshell.execDetached([root.toggle])
    }
}
