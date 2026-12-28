// The background of a drawer that is a panel rather than a stack of pills: the
// calendar and the weather beside it.

import QtQuick
import qs.config
import qs.services

Rectangle {
    id: root

    required property ZonePalette zone

    radius: Appearance.pillRadius
    color: root.zone.valid ? root.zone.panel : Appearance.base
    border.width: 1
    border.color: root.zone.valid ? root.zone.pill : Appearance.tint(Appearance.blue)
}
