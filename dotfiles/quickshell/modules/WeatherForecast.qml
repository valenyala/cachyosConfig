pragma ComponentBehavior: Bound

// The weather, for the panel to the left of the calendar in the clock's drawer.
//
// The conditions now over a five-day forecast, all of it from
// ../services/Weather.qml. The colours and the heading are MonthCalendar's, so
// the two panels read as one drawer.

import QtQuick
import qs.config
import qs.services

Item {
    id: root

    required property ZonePalette zone

    readonly property color fg: root.zone.valid ? root.zone.fg : Appearance.text
    readonly property color accent: root.zone.valid ? root.zone.fg : Appearance.blue
    readonly property color muted: root.zone.valid ? root.zone.dim : Appearance.subtext0

    readonly property int smallSize: Appearance.fontSize - 2

    // Fixed, so the drawer does not change width when a fetch lands while it is
    // open.
    implicitWidth: 212
    implicitHeight: content.implicitHeight

    component Label: Text {
        color: root.fg
        font.family: Appearance.fontFamily
        font.pixelSize: Appearance.fontSize
        renderType: Text.NativeRendering
    }

    Label {
        anchors.centerIn: parent
        visible: Weather.current === null
        text: "Weather unavailable"
        color: root.muted
    }

    Column {
        id: content

        anchors.fill: parent
        visible: Weather.current !== null
        spacing: 4

        // ------------------------------------------------------------ place
        // With the time of the reading once that is no longer recent.
        Item {
            width: parent.width
            implicitHeight: heading.implicitHeight + 4

            Label {
                id: heading
                anchors.centerIn: parent
                text: Weather.stale ? `${Weather.place} · ${Qt.formatDateTime(Weather.fetchedAt, "ddd HH:mm")}` : Weather.place
                color: root.accent
                font.bold: true
            }
        }

        // -------------------------------------------------------------- now
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Weather.current?.icon ?? ""
                color: root.accent
                font.pixelSize: 40
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter

                Label {
                    text: `${Weather.current?.temp ?? 0}°`
                    font.pixelSize: 24
                    font.bold: true
                }

                Label {
                    text: Weather.current?.text ?? ""
                    color: root.muted
                    font.pixelSize: root.smallSize
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Repeater {
                model: [`Feels ${Weather.current?.feels ?? 0}°`, `󰖎 ${Weather.current?.humidity ?? 0}%`, `󰖝 ${Weather.current?.wind ?? 0} km/h`]

                delegate: Label {
                    required property string modelData

                    text: modelData
                    color: root.muted
                    font.pixelSize: root.smallSize
                }
            }
        }

        // ------------------------------------------------------------- days
        Column {
            width: parent.width
            topPadding: 6

            Repeater {
                model: Weather.days

                delegate: Item {
                    id: day

                    required property var modelData

                    readonly property bool isToday: modelData.date.toDateString() === Weather.now.toDateString()

                    width: root.implicitWidth
                    implicitHeight: 28

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 4
                        text: Qt.locale().standaloneDayName(day.modelData.date.getDay(), Locale.ShortFormat)
                        color: root.accent
                        font.bold: day.isToday
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 46
                        text: day.modelData.icon
                        font.pixelSize: 18
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                        anchors.rightMargin: 86
                        visible: day.modelData.rain !== null
                        text: `󰖌 ${day.modelData.rain}%`
                        color: root.muted
                        font.pixelSize: root.smallSize
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                        anchors.rightMargin: 42
                        text: `${day.modelData.min}°`
                        color: root.muted
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        text: `${day.modelData.max}°`
                        font.bold: day.isToday
                    }
                }
            }
        }
    }
}
