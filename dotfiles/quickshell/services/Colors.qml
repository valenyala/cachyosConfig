pragma Singleton

// The generated, wallpaper-derived palette: one entry per monitor per bar zone.
//
// scripts/wallcolors.sh writes ../colors.json whenever hyprpaper's wallpapers
// change; this watches that file and hands the parsed table out to the bars.
// It is the same arrangement eww had (wallcolors.sh wrote colors.scss, eww's
// daemon noticed the file change and restyled) with JSON in place of a
// stylesheet, because there is no cascade here to import something into.
//
// Nothing here fails loudly: a missing or half-written colors.json just leaves
// `data` empty, every ZonePalette stays `valid: false`, and the bar wears the
// checked-in Catppuccin palette from config/Appearance.qml.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // { "<connector>": { "l"|"c"|"r": { fg, dim, on, alert, base, alpha } } }
    property var data: ({})

    // The palette for one zone of one monitor, or null when there is not one yet.
    // Callers bind a ZonePalette to this and leave it invalid on null.
    function zone(monitor: string, zoneName: string): var {
        const mon = root.data[monitor];
        return mon ? (mon[zoneName] ?? null) : null;
    }

    FileView {
        id: file

        path: Quickshell.shellPath("colors.json")
        watchChanges: true
        printErrors: false

        onFileChanged: this.reload()
        onLoadFailed: root.data = ({})

        onLoaded: {
            try {
                root.data = JSON.parse(this.text());
            } catch (e) {
                // A read that landed mid-write. wallcolors.sh writes to a temp
                // file and renames, so this should not happen -- but a bad parse
                // must not take the bar's colours down with it, and the reload
                // below will pick the file up again shortly.
                console.warn("Colors: colors.json did not parse:", e);
            }
        }
    }

    // Belt and braces for the atomic write. wallcolors.sh replaces colors.json
    // with a rename, and a file watcher pointed at a path can lose its watch when
    // the inode under it is swapped. A slow re-read costs nothing and bounds how
    // long the bar can sit on a stale palette if that happens.
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: file.reload()
    }
}
