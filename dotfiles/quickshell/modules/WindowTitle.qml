// The focused window's title, with the close button welded onto its right. The
// focus is global, so all bars show the same title -- the same trade Waybar's
// separate-outputs made in the other direction, kept from the eww port.
//
// The two are one shape with a seam down the middle: eww did that with
// `border-radius: 10px 0 0 10px` / `0 10px 10px 0` and zeroed facing margins, and
// so does this.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services

Row {
    id: root

    required property var bar
    required property ZonePalette zone

    readonly property string title: Hyprland.activeToplevel?.title ?? ""
    readonly property bool empty: root.title === ""

    spacing: 0

    // ---------------------------------------------------------------- title
    Rectangle {
        id: titlePill

        // Left half of the pair: square on the right edge.
        topLeftRadius: Appearance.pillRadius
        bottomLeftRadius: Appearance.pillRadius
        topRightRadius: 0
        bottomRightRadius: 0

        implicitWidth: titleLabel.width + Appearance.pillHPadding * 2
        implicitHeight: Appearance.pillHeight

        color: {
            if (root.empty)
                return "transparent";
            return root.zone.valid ? root.zone.center : Qt.rgba(Appearance.surface0.r, Appearance.surface0.g, Appearance.surface0.b, 0.7);
        }

        Text {
            id: titleLabel

            anchors.centerIn: parent
            text: root.empty ? "Desktop" : root.title
            font.family: Appearance.fontFamily
            font.pixelSize: Appearance.fontSize
            renderType: Text.NativeRendering
            elide: Text.ElideRight

            // eww's `:limit-width 30`, in the only unit elision understands. The
            // face is monospace, so 30 characters is 30 advance widths of any
            // glyph -- measured rather than guessed, since the Latin and CJK
            // halves of the stack differ.
            width: Math.min(implicitWidth, Appearance.titleLimitChars * metrics.advanceWidth)

            color: {
                if (root.zone.valid)
                    return root.empty ? root.zone.dim : root.zone.fg;
                return root.empty ? Appearance.overlay0 : Appearance.subtext1;
            }

            TextMetrics {
                id: metrics
                font: titleLabel.font
                text: "0"
            }
        }

        HoverHandler {
            id: titleHover
            onHoveredChanged: root.bar.setTooltip(titlePill, this.hovered ? root.title : "")
        }
    }

    // ---------------------------------------------------------------- close
    Rectangle {
        id: killPill

        topLeftRadius: 0
        bottomLeftRadius: 0
        topRightRadius: Appearance.pillRadius
        bottomRightRadius: Appearance.pillRadius

        // eww gave this one `padding: 4px 10px` rather than the pill's 12.
        implicitWidth: killLabel.implicitWidth + 20
        implicitHeight: Appearance.pillHeight

        readonly property color accent: root.zone.valid ? root.zone.alert : Appearance.red
        readonly property color inverted: root.zone.valid ? root.zone.on : Appearance.crust

        color: {
            if (killHover.hovered)
                return accent;
            return root.zone.valid ? root.zone.center : Qt.rgba(Appearance.surface0.r, Appearance.surface0.g, Appearance.surface0.b, 0.7);
        }

        Text {
            id: killLabel
            anchors.centerIn: parent
            text: "󰅖"
            color: killHover.hovered ? killPill.inverted : killPill.accent
            font.family: Appearance.fontFamily
            font.pixelSize: Appearance.fontSize
            renderType: Text.NativeRendering
        }

        HoverHandler {
            id: killHover
            onHoveredChanged: root.bar.setTooltip(killPill, this.hovered ? "Left click: close window\nRight click: force kill (SIGKILL)" : "")
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton
            // Lua, not `killactive`: since 0.55 Hyprland evaluates whatever it is
            // handed as `return hl.dispatch(<this>)`, so a legacy dispatcher name is
            // read as a bare Lua identifier and the request dies with "expected a
            // dispatcher" in quickshell's log -- silently, since the button has
            // nothing to report it with. Same reason dpms-set.sh goes through
            // `hyprctl eval`.
            onTapped: Hyprland.dispatch("hl.dsp.window.close()")
        }

        TapHandler {
            acceptedButtons: Qt.RightButton
            // The escape hatch for a window that ignores `close`. eww shelled out
            // to `hyprctl activewindow | awk | xargs kill -9`; the pid is already
            // in the toplevel's IPC object here, so only the kill is a process.
            onTapped: {
                const pid = Hyprland.activeToplevel?.lastIpcObject.pid ?? 0;
                if (pid > 0)
                    Quickshell.execDetached(["kill", "-9", String(pid)]);
            }
        }
    }
}
