pragma ComponentBehavior: Bound

//@ pragma UseQApplication

// The screensaver: the lock's rotating wallpapers, without the lock.
//
// Started by ~/.config/hypr/scripts/screensaver.sh, which hypridle.conf calls
// at 5 minutes idle and SUPER+P (hyprland.lua) calls on demand. The lock comes
// at 20 (lock.sh, SUPER+SHIFT+P) and dpms off at 40, so this is the first of
// the three things an idle machine does, and the only one that is purely
// cosmetic -- the screen is still unlocked underneath it.
//
// A third process, for the same reason the lock is a second one (see the note
// at the top of lock.qml): it exists only while the screen is idle, and a crash
// or reload here must not take the bar down with it. It shares the config
// directory, so `qs.services` and `qs.config` are the same singletons the bar
// and the lock use, in this process's own copy -- which is what lets it draw
// the wallpapers with ../quickshell/modules/WallpaperRotator.qml unchanged.
//
// ---------------------------------------------------------------------------
// What dismisses it
// ---------------------------------------------------------------------------
// A key, a click, or the mouse moving more than a few pixels -- handled here,
// in this process, by quitting it.
//
// hypridle's `on-resume` for the 5-minute listener also kills it, and that is
// kept as a backstop rather than as the mechanism, because it only covers half
// the ways this gets started. `on-resume` fires when hypridle's idle *ends*,
// which presupposes that it began: press SUPER+P (hyprland.lua) on a machine
// in use and hypridle is not idle at all, so no resume event is ever coming and
// nothing outside this process would take the screensaver down. Whoever puts it
// up has to be able to take it down.
//
// The pointer slack, and `lastX`/`lastY` starting at -1, are LockSurface.qml's
// -- see the longer note there. Same reason: a window mapping underneath a
// cursor nobody has touched still gets one position event out of the
// compositor, and treating that as input would make the screensaver flash up
// and vanish every single time.
//
// Keyboard focus is Exclusive, so the keystroke that dismisses this lands here
// and stops, rather than in whatever terminal was underneath. The MouseArea
// takes all buttons for the same reason -- a click that dismissed the
// screensaver and *also* landed on whatever it was covering would be a way to
// press a button you could not see.
//
// HEADLESS outputs are skipped, the same filter shell.qml uses: those are the
// wayvnc and sunshine virtual screens, and covering a stream someone is
// watching with a screensaver would be actively wrong. The lock does cover them
// -- it has to, a locked session that left a screen streaming the desktop would
// be no lock -- but this one is cosmetic and has no such duty.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules

ShellRoot {
    Variants {
        model: Quickshell.screens.filter(screen => !screen.name.startsWith("HEADLESS"))

        delegate: PanelWindow {
            id: win

            required property var modelData

            screen: win.modelData
            color: "black"

            // Over everything, including fullscreen windows. Overlay is the
            // same layer the lock's surfaces land on, so when lock.sh runs at
            // 20 minutes its surfaces draw on top of this -- and lock.sh kills
            // this process anyway, so nothing is left decoding 4K images behind
            // a screen nobody can see.
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-screensaver"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            // All four edges, so the window is the whole output -- and
            // `ExclusionMode.Ignore`, which is what actually makes that true.
            // Anchoring to four edges is not enough on its own: layer-shell
            // sizes a surface to the *usable* area, which is the output minus
            // every other surface's exclusive zone, and the bar reserves one
            // (Bar.qml anchors to three edges with an implicitHeight, so
            // quickshell gives it an automatic zone). A screensaver that
            // respected that came up with a bar-height strip along the top of
            // every monitor with the bar still showing through it.
            //
            // Ignore rather than `exclusiveZone: 0`: zero says "I reserve
            // nothing", which was already true and was never the problem. It is
            // other people's zones that had to stop applying.
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore

            // Faster than the lock's five minutes. The lock is looked at in
            // passing on the way back to the machine; this is what is on the
            // screen for the fifteen minutes before it.
            WallpaperRotator {
                anchors.fill: parent
                output: win.screen
                rotateEvery: 90000
            }

            // ------------------------------------------------------- dismiss
            // Half a second before any of this counts, and SUPER+P is the whole
            // reason for it. Hyprland fires a bind on the key *press*, so the
            // screensaver maps while SUPER and P are still physically held --
            // and it holds keyboard focus by then, so the key repeat, and any
            // stray release handling, would arrive here and dismiss it before
            // the first wallpaper had finished decoding. The idle path does not
            // need the delay and is not harmed by it: nobody is touching the
            // machine at the five-minute mark by definition.
            property bool armed: false

            Timer {
                interval: 500
                running: true
                onTriggered: win.armed = true
            }

            // On every window rather than only the focused one: the pointer is
            // wherever it was left, which is rarely the output the compositor
            // handed keyboard focus to.
            Item {
                anchors.fill: parent
                focus: true

                Keys.onPressed: event => {
                    event.accepted = true;
                    if (win.armed)
                        Qt.quit();
                }
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true

                // -1 is "not seen yet", which is what makes the first position
                // event free -- see the note at the top of this file.
                property real lastX: -1
                property real lastY: -1

                onPressed: if (win.armed)
                    Qt.quit()

                onPositionChanged: ev => {
                    const dx = pointer.lastX < 0 ? 0 : ev.x - pointer.lastX;
                    const dy = pointer.lastY < 0 ? 0 : ev.y - pointer.lastY;
                    pointer.lastX = ev.x;
                    pointer.lastY = ev.y;

                    // A few pixels of slack on top of that, so a knocked desk
                    // or a twitchy sensor is not "someone is here" either.
                    if (win.armed && dx * dx + dy * dy > 16)
                        Qt.quit();
                }
            }
        }
    }
}
