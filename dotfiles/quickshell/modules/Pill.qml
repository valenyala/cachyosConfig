// The shared module pill -- eww.scss's `@mixin pill`, plus the two things every
// pill on this bar wants: a tooltip, and (for the three drawer handles) the hover
// that opens a drawer.
//
// Both of those are published *up* to the Bar scope rather than drawn here. The
// bar is a 34px strip on the bottom layer: a tooltip or a drawer drawn inside it
// would be clipped by its height and painted under every window. They are drawn
// in the overlay window Bar puts alongside the bar instead (see DrawerLayer.qml),
// and all a pill does is say which item the cursor is on.

import QtQuick
import qs.config

Rectangle {
    id: root

    // The Bar scope this pill lives on. Left null for a pill that wants neither a
    // tooltip nor a drawer (nothing here, currently, but it keeps Pill usable on
    // its own).
    property var bar: null

    property string text: ""
    property string tooltip: ""
    // Non-empty makes this pill a drawer handle: hovering it opens that drawer,
    // positioned under this pill. See Bar.qml's drawer state machine.
    property string drawerId: ""

    property color fg: Appearance.text
    property int hPadding: Appearance.pillHPadding
    property int fontSize: Appearance.fontSize
    property bool bold: false

    readonly property bool hovered: hoverHandler.hovered

    color: "transparent"
    radius: Appearance.pillRadius
    implicitWidth: label.implicitWidth + root.hPadding * 2
    implicitHeight: Appearance.pillHeight

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.fg
        font.family: Appearance.fontFamily
        font.pixelSize: root.fontSize
        font.bold: root.bold
        renderType: Text.NativeRendering
    }

    HoverHandler {
        id: hoverHandler
    }

    onHoveredChanged: {
        if (!root.bar)
            return;
        if (root.drawerId !== "")
            root.bar.setDrawerHover(root.drawerId, root.hovered, root);
        if (root.tooltip !== "")
            root.bar.setTooltip(root, root.hovered ? root.tooltip : "");
    }

    // A tooltip is anchored to the pill, and the pill moves: every clock tick
    // resizes the clock and shifts everything to its right. Re-publishing on a
    // width change catches the pill's own resize; Bar re-reads the anchor
    // position on a ticker for the rest.
    onWidthChanged: {
        if (root.bar && root.hovered && root.tooltip !== "")
            root.bar.setTooltip(root, root.tooltip);
    }
}
