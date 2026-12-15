pragma ComponentBehavior: Bound

// One output's wallpaper, crossfading to a new one every so often.
//
// Split out of LockSurface.qml, which is where all of this was written and
// where the comments below were earned. It moved here when the screensaver
// (../screensaver.qml) needed the same behaviour: the lock draws it inside a
// WlSessionLockSurface and the screensaver inside a layer-shell window, and
// this is an Item, so neither cares.
//
// ---------------------------------------------------------------------------
// Why the rotation lives here and not in a script
// ---------------------------------------------------------------------------
// The hyprlock arrangement the lock replaces could not rotate at all. hyprlock
// reads its backgrounds once at startup, so scripts/lock.sh picked three images
// and wrote them into hyprlock-bg.conf just before launching it, and changing
// them afterwards meant killing hyprlock and starting it again -- which is why
// hyprlock.conf's comment says the file is "regenerated every minute (hyprlock
// restart cycle)". Every wallpaper change was a lock teardown and a relock.
//
// Here it is a Timer and two Images. The surface is never destroyed, the old
// and new wallpapers are cross-faded over a second, and on the lock the
// password already typed into the field survives the change because nothing
// about the lock restarts.
//
// Two Images, both with `cache: false`, so the memory is bounded: each rotator
// holds at most the picture it is showing and the one fading in, and setting
// `source` frees the one being replaced. No `sourceSize` -- these are 4K-ish
// wallpapers shown full-screen on 4K-ish outputs, so there is nothing to
// downscale to, and asking for a size that does not match the image's aspect
// would only make a PreserveAspectCrop upsample one axis again.

import QtQuick
import qs.services

Item {
    id: rotator

    // The ShellScreen this is drawing on, read live rather than copied into a
    // string once: a window can be constructed before the compositor has told
    // quickshell which output it belongs to, and an empty name is worse than a
    // late one -- Wallpapers.poolFor("") hands back the main pool, so DP-1
    // would take an image from the wrong directory.
    property var output: null

    // Milliseconds between wallpapers, and how long the crossfade takes.
    property int rotateEvery: 300000
    property int fadeMs: 1200

    // Whether anything is up yet, for callers that want to hold something back
    // until there is a picture behind it.
    readonly property bool ready: rotator.current !== ""

    // `string`, not `url`, and that is the whole ballgame. A `url` property
    // reaches JS as a URL object rather than a string, so `current === ""` is
    // false on a freshly constructed rotator that has never been given a
    // wallpaper -- it prints as empty and compares as not-empty. Every "do I
    // have a picture yet?" test in this file used to be written against `url`
    // properties, which is why the first wallpaper never appeared: the guards
    // meant to say "nothing up yet, go and pick one" all silently said the
    // opposite. Image.source takes a string perfectly well.
    property bool showingA: true
    property string current: ""
    property Image pending: null

    // What `pending` was asked to load. `current` is set from this rather than
    // read back off the Image, because an Image normalises the URL it was given
    // -- these filenames are full of non-ASCII, and a percent-encoded round trip
    // would stop `pick`'s "not the one already up" test from ever matching.
    property string pendingUrl: ""

    function rotate(): void {
        const mon = rotator.output ? rotator.output.name : "";
        if (mon === "")
            return;

        const next = Wallpapers.pick(mon, rotator.current);
        if (next === "" || next === rotator.current)
            return;

        // Into the hidden image, and only swapped once it has decoded -- a
        // crossfade to an Image still at Loading is a fade to black.
        const back = rotator.showingA ? imgB : imgA;
        rotator.pending = back;
        rotator.pendingUrl = next;
        back.source = next;
    }

    function reveal(img: Image): void {
        if (img !== rotator.pending)
            return;

        // `current` before `pending`, and the bootstrap timer stopped before
        // either: every one of these is something the `first` handler below
        // tests, and clearing `pending` first would leave a window where it
        // sees "no picture, nothing loading" and starts a second rotation over
        // the top of the one being revealed.
        first.running = false;
        rotator.current = rotator.pendingUrl;
        rotator.pending = null;
        rotator.showingA = img === imgA;
    }

    // A picture that will not decode -- truncated, or deleted between the
    // listing and the load. Only clears `pending`: if this output still has
    // nothing up, the `first` timer below is watching for exactly that and
    // asks again shortly, and if it does have a wallpaper then the screen is
    // not black and the next rotation is soon enough.
    function dropped(img: Image): void {
        if (img !== rotator.pending)
            return;

        rotator.pending = null;
    }

    Image {
        id: imgA
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        opacity: rotator.showingA ? 1 : 0
        onStatusChanged: {
            if (imgA.status === Image.Ready)
                rotator.reveal(imgA);
            else if (imgA.status === Image.Error)
                rotator.dropped(imgA);
        }

        Behavior on opacity {
            NumberAnimation {
                duration: rotator.fadeMs
                easing.type: Easing.InOutQuad
            }
        }
    }

    Image {
        id: imgB
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        opacity: rotator.showingA ? 0 : 1
        onStatusChanged: {
            if (imgB.status === Image.Ready)
                rotator.reveal(imgB);
            else if (imgB.status === Image.Error)
                rotator.dropped(imgB);
        }

        Behavior on opacity {
            NumberAnimation {
                duration: rotator.fadeMs
                easing.type: Easing.InOutQuad
            }
        }
    }

    Timer {
        interval: rotator.rotateEvery
        running: true
        repeat: true
        onTriggered: rotator.rotate()
    }

    // Getting the *first* wallpaper up, which is a different problem from
    // rotating: when the window is completed there is nothing to pick from
    // yet. The FolderListModels behind Wallpapers are still listing the two
    // directories, so both pools are empty, and `output` is still null --
    // which is why this cannot simply run once from Component.onCompleted.
    //
    // So it polls: ask every 400ms until a picture is actually up, then stop
    // (from reveal(), and the guard below is the backstop). It replaced a
    // single Wallpapers.poolsChanged handler, which had to be attached before
    // the directory listing finished to be of any use and could not be relied
    // on to win that race.
    Timer {
        id: first

        interval: 400
        repeat: true
        triggeredOnStart: true
        running: true
        onTriggered: {
            if (rotator.current !== "" || rotator.pending !== null)
                return;

            rotator.rotate();
        }
    }
}
