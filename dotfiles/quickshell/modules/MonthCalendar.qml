pragma ComponentBehavior: Bound

// A month view for the clock's drawer.
//
// eww got this from GTK, which draws its own grid and takes only colours from
// CSS -- which is why eww.scss had to spell out every calendar state by hand.
// There is no equivalent widget here, so the grid is drawn directly. That costs
// forty lines and buys exact control over the states the palette actually has
// names for, which is the same set eww.scss was styling: today, the day-name
// row, the month heading, and the spill days from the neighbouring months.
//
// Weeks start where the locale says they do, and the month/year heading and day
// names come from the locale too, so this follows the same setting `date` did in
// the clock pill.
//
// Each cell carries a second line: the Chinese lunisolar day from
// ../services/Lunar.qml. The locale has nothing to say about that one -- see the
// comment there -- so it comes from a table rather than from `date`.

import QtQuick
import qs.config
import qs.services

Column {
    id: root

    required property ZonePalette zone

    // 0 is the current month.
    property int monthOffset: 0
    property date today: new Date()

    // The drawer is only hidden between hovers, not re-created, so both of these
    // are reset each time it opens. Otherwise "today" would stay the day the bar
    // was started, and the month would stay wherever it was last paged to.
    onVisibleChanged: if (root.visible) {
        root.today = new Date();
        root.monthOffset = 0;
    }

    readonly property date shown: new Date(root.today.getFullYear(), root.today.getMonth() + root.monthOffset, 1)
    readonly property int firstDayOfWeek: Qt.locale().firstDayOfWeek

    readonly property color fg: root.zone.valid ? root.zone.fg : Appearance.text
    readonly property color dim: root.zone.valid ? root.zone.dim : Appearance.overlay0
    readonly property color accent: root.zone.valid ? root.zone.fg : Appearance.blue
    readonly property color inverted: root.zone.valid ? root.zone.on : Appearance.crust
    readonly property color muted: root.zone.valid ? root.zone.dim : Appearance.subtext0

    // Tall enough for two lines: the Gregorian number over the lunar day.
    readonly property int cellWidth: 34
    readonly property int cellHeight: 34
    readonly property int lunarSize: Appearance.fontSize - 4

    spacing: 4

    function sameDay(a: date, b: date): bool {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }

    // ------------------------------------------------------- month / year
    Item {
        implicitWidth: root.cellWidth * 7
        implicitHeight: heading.implicitHeight + 4

        Text {
            id: prev
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "‹"
            color: root.muted
            font.family: Appearance.fontFamily
            font.pixelSize: Appearance.fontSize
            renderType: Text.NativeRendering

            TapHandler {
                onTapped: root.monthOffset -= 1
            }
        }

        Text {
            id: heading
            anchors.centerIn: parent
            text: root.shown.toLocaleDateString(Qt.locale(), "MMMM yyyy")
            color: root.accent
            font.family: Appearance.fontFamily
            font.pixelSize: Appearance.fontSize
            font.bold: true
            renderType: Text.NativeRendering
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "›"
            color: root.muted
            font.family: Appearance.fontFamily
            font.pixelSize: Appearance.fontSize
            renderType: Text.NativeRendering

            TapHandler {
                onTapped: root.monthOffset += 1
            }
        }
    }

    // ----------------------------------------------------------- day names
    Row {
        Repeater {
            model: 7

            delegate: Text {
                required property int index

                width: root.cellWidth
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale().standaloneDayName((root.firstDayOfWeek + index) % 7, Locale.ShortFormat)
                color: root.accent
                font.family: Appearance.fontFamily
                font.pixelSize: Appearance.fontSize - 2
                font.bold: true
                renderType: Text.NativeRendering
            }
        }
    }

    // ---------------------------------------------------------------- days
    Grid {
        columns: 7

        Repeater {
            // Six rows always, so the drawer does not change height between a
            // month that needs five and one that needs six.
            model: 42

            delegate: Item {
                id: cell

                required property int index

                // The grid starts on the first day-of-week on or before the 1st,
                // which is what pulls in the spill days from the month before.
                readonly property date day: {
                    const first = root.shown;
                    const lead = (first.getDay() - root.firstDayOfWeek + 7) % 7;
                    return new Date(first.getFullYear(), first.getMonth(), 1 - lead + index);
                }
                readonly property bool thisMonth: day.getMonth() === root.shown.getMonth()
                readonly property bool isToday: root.sameDay(day, root.today)
                readonly property color ink: {
                    if (isToday)
                        return root.inverted;
                    return thisMonth ? root.fg : root.dim;
                }

                implicitWidth: root.cellWidth
                implicitHeight: root.cellHeight

                Rectangle {
                    anchors.centerIn: parent
                    width: root.cellWidth - 4
                    height: root.cellHeight - 2
                    radius: 6
                    color: cell.isToday ? root.accent : "transparent"
                }

                Column {
                    anchors.centerIn: parent
                    spacing: -1

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.day.getDate()
                        color: cell.ink
                        font.family: Appearance.fontFamily
                        font.pixelSize: Appearance.fontSize
                        font.bold: cell.isToday
                        renderType: Text.NativeRendering
                    }

                    // The lunar day, as a dimmer echo of the number above it --
                    // one colour for both lines means the spill days and today's
                    // pill each stay legible without a second set of states.
                    // Empty outside Lunar's table, and then this draws nothing.
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Lunar.dayName(cell.day)
                        color: cell.ink
                        opacity: 0.65
                        font.family: Appearance.fontFamily
                        font.pixelSize: root.lunarSize
                        renderType: Text.NativeRendering
                    }
                }
            }
        }
    }
}
