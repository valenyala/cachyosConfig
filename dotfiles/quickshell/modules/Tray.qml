pragma ComponentBehavior: Bound

// The system tray -- a real one.
//
// This is the one module that is not a port of what eww had, because what eww
// had was a workaround for eww not having this. Eww cannot render a tray and
// snixembed could not bridge the StatusNotifier apps on this box, so the bar
// hand-drew one glyph per known app and polled `pgrep` every 3 seconds to decide
// whether to show it (scripts/tray.sh, and before that a second transparent
// tray-only Waybar stacked on top of the bar). Quickshell speaks StatusNotifier,
// so the apps register themselves, bring their own icons, and get their own
// menus -- and tray.sh, the pgrep poll and the hardcoded app list all go away.
//
// Left click activates, middle click is the secondary action, right click opens
// the app's own menu. The menu is anchored to an item in the *overlay* window
// rather than to the icon: the bar is on the bottom layer, and a popup parented
// to it would be painted under every window (the same reason the drawers live
// where they do -- see DrawerLayer.qml).

import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.config
import qs.services

Row {
    id: root

    required property var bar
    required property ZonePalette zone

    spacing: Appearance.trayGap

    // Not every registered item is worth a slot on the bar; Appearance.trayHidden
    // names the ones to drop by their StatusNotifierItem id, and
    // Appearance.trayHiddenTitles the ones whose id is not stable enough to name.
    readonly property var items: SystemTray.items.values.filter(i => !Appearance.trayHidden.includes(i.id) && !Appearance.trayHiddenTitles.includes(i.title))

    visible: root.items.length > 0

    Repeater {
        model: root.items

        delegate: Rectangle {
            id: entry

            required property SystemTrayItem modelData

            // eww: `.trayitem { font-size: 15px; padding: 4px 8px; border-radius: 10px }`.
            // The width still comes from the icon; the height is the shared pill
            // height, so a tray item is not 4px shorter than the pills either side
            // of it.
            implicitWidth: Appearance.trayFontSize + 16
            implicitHeight: Appearance.pillHeight
            radius: Appearance.pillRadius

            readonly property color accent: root.zone.valid ? root.zone.fg : Appearance.lavender

            color: {
                if (entryHover.hovered)
                    return accent;
                return root.zone.valid ? root.zone.pill : Appearance.tint(Appearance.lavender);
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: Appearance.trayFontSize
                source: entry.modelData.icon
                asynchronous: true
            }

            HoverHandler {
                id: entryHover
                onHoveredChanged: {
                    const item = entry.modelData;
                    const tip = item.tooltipTitle !== "" ? item.tooltipTitle : item.title;
                    root.bar.setTooltip(entry, this.hovered ? tip : "");
                }
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton
                // An item that only offers a menu has no activate action to run,
                // so a left click opens the menu instead of doing nothing.
                onTapped: {
                    if (entry.modelData.onlyMenu)
                        root.bar.openTrayMenu(entry, entry.modelData.menu);
                    else
                        entry.modelData.activate();
                }
            }

            TapHandler {
                acceptedButtons: Qt.MiddleButton
                onTapped: entry.modelData.secondaryActivate()
            }

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: {
                    if (entry.modelData.hasMenu)
                        root.bar.openTrayMenu(entry, entry.modelData.menu);
                }
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => entry.modelData.scroll(event.angleDelta.y, false)
            }
        }
    }
}
