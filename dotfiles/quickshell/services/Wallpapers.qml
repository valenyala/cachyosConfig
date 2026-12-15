pragma Singleton

// The two wallpaper pools, and picking from them.
//
// Same split the desktop uses (../../hypr/randomizeWallpapers.sh, and the
// hyprlock lock.sh this replaced): the left and centre monitors draw from the
// top level of ~/Wallpapers, the right one (DP-1) from ~/Wallpapers/Games.
// `showDirs: false` is what keeps the Games directory itself out of the first
// pool, the same job `-maxdepth 1 -type f` did in the shell version.
//
// A FolderListModel rather than a `find | shuf` process: the listing is the
// only thing the shell scripts were doing here, Qt already has a directory
// model, and it stays live -- a wallpaper dropped into the directory while the
// screen is locked joins the rotation without the lock being restarted.
//
// Nothing here fails loudly. An unreadable or empty directory just leaves the
// pool empty, `pick` returns "", and that monitor stays on the surface's black
// background rather than taking the lock down with it.

import Quickshell
import Qt.labs.folderlistmodel

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")

    // Both pools, as arrays of file:// URLs. Rebuilt from scratch whenever
    // either model changes -- the models load asynchronously and not
    // necessarily in the same order, so `changed` can fire more than once.
    property var main: []
    property var games: []

    readonly property var filters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]

    function poolFor(monitor: string): var {
        return monitor === "DP-1" ? root.games : root.main;
    }

    // A wallpaper for `monitor` that is not the one it is already showing.
    // Returns "" when the pool is empty; returns the only entry when there is
    // just one, `avoid` or not.
    // `string` rather than `url` on both sides: a `url` reaches JS as a URL
    // object, so `===` against it is identity and `avoid` would never match
    // anything in the pool -- the loop below would accept the first candidate
    // it drew, current wallpaper included. See the note in
    // ../modules/LockSurface.qml, where the same typing was doing worse.
    function pick(monitor: string, avoid: string): string {
        const pool = root.poolFor(monitor);
        if (pool.length === 0)
            return "";
        if (pool.length === 1)
            return pool[0];

        let next = avoid;
        while (next === avoid)
            next = pool[Math.floor(Math.random() * pool.length)];
        return next;
    }

    // Both pools from scratch on either model's change. Nothing is notified:
    // a surface with no wallpaper yet keeps asking `pick` until it gets one
    // (../modules/LockSurface.qml's `first` timer), which does not care when
    // the listing finished, and one that has an image is waiting out its own
    // rotation anyway.
    function collect() {
        root.main = root.listOf(mainDir);
        root.games = root.listOf(gamesDir);
    }

    // fileUrl, not filePath: these names are full of non-ASCII (7月.png,
    // 2015_11月.png) and spaces, and an Image source wants a URL, not a string
    // that still has to be escaped into one. Stringified on the way out so the
    // pool holds comparable values -- `pick` and its callers do all their work
    // with `===`, and Image.source is happy to take the string back.
    function listOf(model): var {
        const out = [];
        for (let i = 0; i < model.count; i++)
            out.push(model.get(i, "fileUrl").toString());
        return out;
    }

    FolderListModel {
        id: mainDir
        folder: `file://${root.home}/Wallpapers`
        nameFilters: root.filters
        caseSensitive: false
        showDirs: false
        onCountChanged: root.collect()
    }

    FolderListModel {
        id: gamesDir
        folder: `file://${root.home}/Wallpapers/Games`
        nameFilters: root.filters
        caseSensitive: false
        showDirs: false
        onCountChanged: root.collect()
    }
}
