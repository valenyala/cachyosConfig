pragma Singleton

// Where the on-screen keyboard is, if it is anywhere.
//
// programs/desktop/keyboard.nix's vkbd-toggle writes the connector name of the
// monitor it put wvkbd on into $XDG_RUNTIME_DIR/vkbd.output, and the session
// wrapper around wvkbd removes that file when the keyboard goes away -- so this
// is one string, and its emptiness is "no keyboard up".
//
// Watched rather than polled with a helper, unlike VirtualScreens: there is a
// real file to notice a change in here, so there is no reason to spawn anything
// on a timer. The timer below is only the same belt-and-braces reload that
// Colors.qml keeps, for two reasons: a watch cannot be established on a file
// that does not exist yet (nothing has created it before the keyboard's first
// use in a session), and a file that is replaced rather than edited can drop the
// watch on the inode underneath it.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // The connector the keyboard is up on -- "DP-1", "sunshine", ... -- or "".
    property string output: ""

    FileView {
        id: file

        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/vkbd.output`
        watchChanges: true
        printErrors: false

        onFileChanged: this.reload()
        // Absent is the ordinary state, not an error: the keyboard is down.
        onLoadFailed: root.output = ""
        onLoaded: root.output = this.text().trim()
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: file.reload()
    }
}
