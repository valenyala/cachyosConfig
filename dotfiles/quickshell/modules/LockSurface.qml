pragma ComponentBehavior: Bound

// One monitor's lock screen: a wallpaper that crossfades to a new one every
// so often, and -- on LockContext.inputMonitor, once there has been a key or a
// mouse movement -- the clock and password field.
//
// The wallpaper and its crossfade are WallpaperRotator.qml, shared with the
// screensaver (../screensaver.qml); the note on why the rotation is a Timer and
// two Images rather than a script is at the top of that file.

import QtQuick
import QtQuick.Window
import Quickshell.Wayland
import qs.config

WlSessionLockSurface {
    id: surface

    required property LockContext ctx

    // `?.` because a surface can be completed before the compositor has told
    // quickshell which output it belongs to. Without it the binding throws on
    // that first pass and `monitor` is left empty anyway -- and an empty name
    // matches no inputMonitor, which is the right answer until the compositor
    // says otherwise.
    readonly property string monitor: surface.screen?.name ?? ""
    readonly property bool holdsInput: surface.monitor === surface.ctx.inputMonitor

    // Carried over verbatim from ../../hypr/hyprlock.conf's input-field, so the
    // field looks like the one that was there before.
    readonly property color outerColor: Qt.rgba(0.20, 0.80, 1.00, 0.80)   // rgba(51, 204, 255, 0.80)
    readonly property color innerColor: Qt.rgba(0.06, 0.06, 0.12, 0.85)   // rgba(15, 15, 30, 0.85)
    readonly property color fontColor: Qt.rgba(0.86, 0.86, 0.86, 0.90)    // rgba(220, 220, 220, 0.90)
    readonly property color checkColor: Qt.rgba(0.80, 0.53, 0.13, 1.00)   // rgba(204, 136, 34, 1.0)
    readonly property color failColor: Qt.rgba(0.80, 0.13, 0.13, 1.00)    // rgba(204, 34, 34, 1.0)

    // Black under everything: a monitor whose pool is empty, or whose first
    // image has not decoded yet, shows this rather than whatever the compositor
    // had in that buffer.
    color: "black"

    // ------------------------------------------------------------ wallpapers
    // Far slower than the screensaver's rotation and far faster than the
    // desktop's 30 minutes (../../hypr/randomizeWallpapers.sh ROTATE_EVERY=1800).
    // A wallpaper you are looking past while working wants to sit still; a
    // locked screen is the one time the picture is the only thing on the
    // monitor. `screen` rather than `monitor`, because the rotator wants the
    // output live -- see its comment.
    WallpaperRotator {
        anchors.fill: parent
        output: surface.screen
        rotateEvery: 300000
    }

    // --------------------------------------------------------------- keyboard
    // On every surface, not just the one drawing the field -- see the note at
    // the top of LockContext.qml. `event.accepted` unconditionally, so a
    // keystroke cannot leak past the lock to anything else in this process.
    //
    // `focus: true` on its own does not stay true for the whole life of the
    // lock. Qt delivers a key press to the active focus item of the window the
    // compositor has pointed the seat at, and both halves of that move around
    // underneath us: Hyprland's focus follows the mouse under the session lock
    // as it does everywhere else, so the seat travels between these surfaces,
    // and a window that was inactive while that happened can come back active
    // with nothing focused inside it. The surface goes on drawing the clock and
    // the field and quietly stops being typeable -- which, on a screen whose
    // whole job is to take a password, reads as a dead keyboard, and left the
    // mouse as the only way to get the field working again.
    //
    // So take the focus back rather than assume it, at both of the moments that
    // can lose it: this item losing active focus, and the window being
    // activated. Qt.callLater on the first because the item is in the middle of
    // a focus change when that fires, and setting focus from inside that change
    // is how the result gets dropped.
    Item {
        id: keyboard

        anchors.fill: parent
        focus: true

        function grab(): void {
            if (!keyboard.activeFocus)
                keyboard.forceActiveFocus();
        }

        onActiveFocusChanged: if (!keyboard.activeFocus)
            Qt.callLater(keyboard.grab)

        Keys.onPressed: event => {
            surface.ctx.key(event);
            event.accepted = true;
        }

        // `Window.window` rather than something on the surface: quickshell's
        // WlSessionLockSurface exposes no activation of its own, and the
        // attached property is the very QQuickWindow the compositor activates.
        Connections {
            target: keyboard.Window.window

            function onActiveChanged(): void {
                keyboard.grab();
            }
        }
    }

    // ---------------------------------------------------------------- pointer
    // The other way to say "someone is here", on every monitor rather than only
    // the one holding the field: the mouse is wherever it was left, which is
    // rarely the monitor the field is drawn on.
    //
    // `Qt.NoButton` so this is a motion sensor and nothing else -- it never
    // takes a click, and so cannot take focus off the Item above that is
    // collecting the keystrokes.
    MouseArea {
        id: pointer

        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true

        // Where the pointer was last seen. -1 is "not seen yet", and that is
        // what makes the first event free: a lock surface mapping underneath a
        // cursor that nobody has touched still gets one position event out of
        // the compositor, and taking that for input would light the field up on
        // every single lock -- which is the whole thing this is meant to avoid.
        property real lastX: -1
        property real lastY: -1

        onPositionChanged: ev => {
            const dx = pointer.lastX < 0 ? 0 : ev.x - pointer.lastX;
            const dy = pointer.lastY < 0 ? 0 : ev.y - pointer.lastY;
            pointer.lastX = ev.x;
            pointer.lastY = ev.y;

            // A few pixels of slack on top of that, so a knocked desk or a
            // twitchy sensor is not "someone is here" either.
            if (dx * dx + dy * dy > 16) {
                surface.ctx.poke();

                // The pointer landing here is the compositor about to hand this
                // surface the seat, so make sure there is something inside it
                // ready to receive the keystrokes that follow.
                keyboard.grab();
            }
        }
    }

    // ------------------------------------------------------------------ clock
    // Only on the input monitor, and only once there has been some input --
    // see LockContext.revealed. `visible` stays bound to the monitor test
    // rather than to both, because a Column with `visible: false` never
    // animates its way back in; the fade needs the item to exist and be drawn
    // at zero.
    Column {
        anchors.centerIn: parent
        spacing: 28
        visible: surface.holdsInput
        opacity: surface.ctx.revealed ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 300
                easing.type: Easing.InOutQuad
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            // Text.Outline instead of a dimming layer over the whole wallpaper.
            // The point of rotating these pictures is to look at them, and a
            // flat black wash over all three monitors to make two lines of text
            // legible is a poor trade -- the outline does the same job for the
            // pixels that actually need it.
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(clock.date, "HH:mm")
                color: "white"
                style: Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.65)
                font.family: Appearance.fontFamily
                font.pixelSize: 84
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(clock.date, "dddd d MMMM")
                color: "white"
                style: Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.65)
                font.family: Appearance.fontFamily
                font.pixelSize: 20
            }
        }

        // ------------------------------------------------------- input field
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 280
            height: 52
            radius: 8
            color: surface.innerColor
            border.width: 2
            border.color: surface.ctx.failed ? surface.failColor : (surface.ctx.busy ? surface.checkColor : surface.outerColor)

            Behavior on border.color {
                ColorAnimation {
                    duration: 150
                }
            }

            // `fade_on_empty` in hyprlock: the placeholder, then the dots.
            Text {
                anchors.centerIn: parent
                text: "<i>password</i>"
                textFormat: Text.RichText
                color: surface.fontColor
                font.family: Appearance.fontFamily
                font.pixelSize: Appearance.fontSize
                opacity: surface.ctx.buffer.length === 0 ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: 150
                    }
                }
            }

            Row {
                anchors.centerIn: parent
                spacing: 8
                visible: !surface.ctx.showPassword

                // Capped rather than scrolled. The dots are a length indicator,
                // not the password, and a field that grows a scrollbar past
                // fourteen characters says more about the password than it
                // should.
                Repeater {
                    model: Math.min(surface.ctx.buffer.length, 14)

                    Rectangle {
                        width: 10
                        height: 10
                        radius: 5
                        color: surface.fontColor
                    }
                }
            }

            // The buffer as itself, which is what the field shows by default --
            // see LockContext.showPassword. It is what tells a mistyped
            // password from the wrong one, which on a machine with more than
            // one password to confuse is most of the rejections.
            //
            // Elided from the left rather than wrapped or scrolled: what you
            // are checking is nearly always the end of what you just typed, and
            // the field keeps the one height it has. The width stays clear of
            // the eye in the corner, and is symmetric about the centre so the
            // text sits where the dots it replaces did.
            Text {
                anchors.centerIn: parent
                visible: surface.ctx.showPassword
                width: parent.width - 88
                // Spaces drawn as ␣: a stray one is otherwise invisible in
                // centred text, and the field then shows the right password
                // while PAM gets a different one. Display only; the buffer
                // keeps the real spaces.
                text: surface.ctx.buffer.replace(/ /g, "␣")
                color: surface.fontColor
                elide: Text.ElideLeft
                horizontalAlignment: Text.AlignHCenter
                font.family: Appearance.fontFamily
                font.pixelSize: Appearance.fontSize
            }

            // The mouse's half of the toggle; Ctrl+R is the keyboard's, in
            // LockContext.key. Drawn whether or not anything has been typed, so
            // it is a visible offer rather than something you have to find.
            Item {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 24
                height: 24

                Text {
                    anchors.centerIn: parent
                    text: surface.ctx.showPassword ? "󰈉" : "󰈈"
                    color: surface.fontColor
                    opacity: eye.containsMouse ? 1 : 0.6
                    font.family: Appearance.fontFamily
                    font.pixelSize: 18

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 150
                        }
                    }
                }

                // This one does take a button, unlike the motion sensor it sits
                // over, so it is also the one place a click can land during the
                // lock -- grab the keys back after it, because a seat that has
                // just been pointed here is a seat that was somewhere else.
                MouseArea {
                    id: eye

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    // The Column above fades rather than hides -- see the note
                    // on its `visible` -- so while the field is down this is
                    // still here at zero opacity. Without this, a click on what
                    // looks like bare wallpaper would flip the field's state
                    // before anyone could see which state it was in.
                    enabled: surface.ctx.revealed
                    onClicked: {
                        surface.ctx.toggleReveal();
                        keyboard.grab();
                    }
                }
            }
        }

        // hyprlock's `fail_text = <i>$FAIL ($ATTEMPTS)</i>`, with PAM's own
        // message where it has one.
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: `${surface.ctx.error} (${surface.ctx.attempts})`
            color: surface.failColor
            style: Text.Outline
            styleColor: Qt.rgba(0, 0, 0, 0.65)
            font.family: Appearance.fontFamily
            font.pixelSize: Appearance.fontSize
            font.italic: true
            opacity: surface.ctx.failed ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                }
            }
        }
    }

    // One timer for the clock, and only on the monitor that draws it -- and
    // only while it is actually up. `triggeredOnStart` is what makes stopping
    // it safe: the clock is re-read the moment the field is revealed, so it
    // never fades in showing the minute it was hidden at.
    QtObject {
        id: clock

        property date date: new Date()
    }

    Timer {
        interval: 1000
        running: surface.holdsInput && surface.ctx.revealed
        repeat: true
        triggeredOnStart: true
        onTriggered: clock.date = new Date()
    }
}
