// Everything the bar needs to draw *outside* the bar: the three hover drawers,
// the tooltips, and the tray items' menus.
//
// They are here rather than in the bar window for two reasons, and the second is
// the one that matters. The first is height: the bar is a 34px strip, and eww hit
// the same wall -- a downward revealer inside it would be clipped, which is why
// each eww drawer was its own window. The second is the layer. The bar sits on
// `bottom` on purpose (see Bar.qml), and on Wayland a popup parented to a layer
// surface is stacked with that surface -- so a drawer, tooltip or tray menu hung
// off the bar would be painted under every window on screen. eww's drawers said
// `stacking "overlay"` for exactly this; so does this window.
//
// One overlay window per bar, always mapped, painting nothing until something
// opens. Its input region is the open drawer's rectangle and nothing else, so
// while it is idle -- which is nearly always -- clicks land on whatever is
// underneath as if it were not there. That is what `mask` below is for; without
// it this would swallow every click in the top third of the screen.
//
// Positioning is the one place this is simpler than eww rather than equivalent.
// Each eww drawer window carried a hand-measured offset from the right edge of
// the screen (290px, 76px, 4px), with a comment on each explaining which pills it
// was counting on not to change width -- and the calendar's admitted it stopped
// lining up as soon as a tray app was running. Here each drawer's right edge is
// aligned to its handle pill's right edge, read off the live layout, so it
// follows the pill instead of predicting it.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    required property var bar
    required property ZonePalette zone

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:bar-overlay"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        top: true
        left: true
        right: true
    }

    // Tall enough for the calendar, the tallest of the three. Nothing is reserved:
    // this window is outside the exclusive zone, so the height only bounds where a
    // drawer may be drawn.
    implicitHeight: Appearance.barHeight + 340
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    // Input goes to the open drawer and nowhere else. An empty region -- which is
    // what an unsized holder gives -- means the whole window is click-through.
    mask: Region {
        item: drawerHolder
    }

    function showTrayMenu(menu: var): void {
        trayMenu.menu = menu;
        trayMenu.open();
    }

    // ------------------------------------------------------------- drawers
    Item {
        id: drawerHolder

        readonly property Item current: {
            switch (root.bar.openDrawer) {
            case "hw":
                return hwDrawer;
            case "cal":
                return calDrawer;
            case "pwr":
                return pwrDrawer;
            default:
                return null;
            }
        }

        y: Appearance.barHeight
        // The drawer plus its own padding, which each child expresses as its x/y
        // inset (4px for the stacked pills, 4px/3px for the calendar panel --
        // eww.scss's `.hwdrawer`, `.pwrdrawer` and `.caldrawer` paddings).
        width: current ? current.x * 2 + current.implicitWidth : 0
        height: current ? current.y * 2 + current.implicitHeight : 0
        // Right edge under the handle's right edge, then clamped onto the screen
        // -- a wide drawer hung off a pill near the left edge would otherwise run
        // off it.
        x: Math.max(0, Math.min(root.width - width, root.bar.drawerRight - width))

        // Keeps the drawer open while the cursor is on it, which is the whole
        // point of the close grace in Bar.qml: the gap between the pill and the
        // drawer is hover-lost territory.
        HoverHandler {
            id: drawerHover
            onHoveredChanged: root.bar.setDrawerHover(root.bar.openDrawer, this.hovered, null)
        }

        // eww: `.hwdrawer`/`.pwrdrawer { padding: 4px }`, `.caldrawer { padding: 4px 3px }`,
        // all three transparent -- the pills (or the calendar panel) inside carry
        // the background.
        HardwareDrawer {
            id: hwDrawer
            x: 4
            y: 4
            visible: drawerHolder.current === hwDrawer
            bar: root.bar
            zone: root.zone
        }

        PowerDrawer {
            id: pwrDrawer
            x: 4
            y: 4
            visible: drawerHolder.current === pwrDrawer
            bar: root.bar
            zone: root.zone
        }

        // The clock's drawer is two panels. The calendar is the right-hand one, so
        // it stays under the clock and the weather extends the drawer leftwards.
        Row {
            id: calDrawer

            x: 3
            y: 4
            visible: drawerHolder.current === calDrawer
            spacing: 6

            DrawerPanel {
                zone: root.zone
                implicitWidth: weather.implicitWidth + 12
                implicitHeight: calendarPanel.implicitHeight

                WeatherForecast {
                    id: weather
                    anchors.fill: parent
                    anchors.margins: 6
                    zone: root.zone
                }
            }

            DrawerPanel {
                id: calendarPanel
                zone: root.zone
                implicitWidth: calendar.implicitWidth + 12
                implicitHeight: calendar.implicitHeight + 12

                MonthCalendar {
                    id: calendar
                    anchors.centerIn: parent
                    zone: root.zone
                }
            }
        }
    }

    // ------------------------------------------------------------ tooltips
    // Deliberately outside the input mask: a tooltip that ate clicks would make
    // the pill under it unclickable the moment it appeared. It also keeps the
    // checked-in colours whatever the wallpaper is doing, which is what eww's
    // `tooltip {}` rule did -- wallcolors.sh never generated one.
    Rectangle {
        id: tooltip

        readonly property real preferred: root.bar.tooltipCenter - width / 2

        visible: root.bar.tooltipText !== ""
        x: Math.max(4, Math.min(root.width - width - 4, preferred))
        y: Appearance.barHeight + 4

        implicitWidth: tooltipLabel.implicitWidth + 20
        implicitHeight: tooltipLabel.implicitHeight + 12

        radius: 8
        color: Appearance.mantle
        border.width: 1
        border.color: Appearance.surface0

        Text {
            id: tooltipLabel
            anchors.centerIn: parent
            text: root.bar.tooltipText
            color: Appearance.text
            font.family: Appearance.fontFamily
            font.pixelSize: Appearance.fontSize
            horizontalAlignment: Text.AlignHCenter
            renderType: Text.NativeRendering
        }
    }

    // ----------------------------------------------------------- tray menu
    Item {
        id: trayMenuAnchor
        x: root.bar.trayMenuX
        y: Appearance.barHeight
        width: 1
        height: 1
    }

    QsMenuAnchor {
        id: trayMenu
        anchor.item: trayMenuAnchor
        anchor.gravity: Edges.Bottom
    }
}
