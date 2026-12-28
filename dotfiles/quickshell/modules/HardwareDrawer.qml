// The hardware drawer's contents: GPU, RAM and the network link, stacked under
// the CPU pill that is their handle.
//
// It wears the *right zone's* palette on purpose, unchanged from eww: the drawer
// hangs off a zone-r pill and should agree with it. Sampling the wallpaper under
// the drawer separately would be wrong anyway -- it is not in the exclusive zone,
// so what is actually behind it is usually a window, and the hardware drawer
// visibly disagreed with the CPU pill it grew out of when that was tried.

import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

ColumnLayout {
    id: root

    required property var bar
    required property ZonePalette zone

    spacing: 2

    Pill {
        Layout.fillWidth: true
        bar: root.bar
        text: `󰢮 ${SysInfo.gpu}%`
        fg: root.zone.valid ? root.zone.fg : Appearance.peach
        color: root.zone.valid ? root.zone.panel : Appearance.solid(Appearance.peach)
    }

    Pill {
        Layout.fillWidth: true
        bar: root.bar
        text: `󰍛 ${SysInfo.mem}G`
        fg: root.zone.valid ? root.zone.fg : Appearance.lavender
        color: root.zone.valid ? root.zone.panel : Appearance.solid(Appearance.lavender)
    }

    Pill {
        Layout.fillWidth: true
        bar: root.bar
        text: SysInfo.netIcon

        fg: {
            if (root.zone.valid)
                return SysInfo.netConnected ? root.zone.fg : root.zone.alert;
            return SysInfo.netConnected ? Appearance.teal : Appearance.red;
        }

        color: {
            if (root.zone.valid)
                return root.zone.panel;
            return Appearance.solid(SysInfo.netConnected ? Appearance.teal : Appearance.red);
        }
    }
}
