pragma ComponentBehavior: Bound

//@ pragma UseQApplication

// The lock screen, as a second quickshell instance.
//
// Started by ~/.config/hypr/scripts/lock.sh, which is what hypridle.conf's
// idle/before_sleep hooks and SUPER+SHIFT+P all call. Not part of shell.qml:
// the bar is one long-lived process for the whole session, the lock is a
// process that exists only while the screen is locked, and putting them
// together would mean any reload or crash in the bar took the lock's surfaces
// down with it -- which, under ext-session-lock, does not unlock the session.
// It leaves the compositor locked with nothing drawing on it, and the only way
// back is Hyprland's `misc:allow_session_lock_restore` (the `hyprR` alias in
// programs/shell/zsh.nix).
//
// It does share the config *directory* with the bar -- `qs -p` names this file,
// and the config root is still ~/.config/quickshell -- so `qs.config` and
// `qs.services` here are the same singletons the bar uses, in this process's
// own copy. That is deliberate for config/Appearance.qml (one font stack, one
// set of fallback colours) and the reason services/Wallpapers.qml sits next to
// the bar's services rather than under a lock-only directory.
//
// Note that every screen gets a surface, including the HEADLESS wayvnc and
// sunshine outputs that shell.qml filters out. That is not a choice: the
// session-lock protocol requires a surface on every output, and a locked
// session that left a virtual screen streaming its desktop would be no lock at
// all. WlSessionLock handles the whole set itself, hotplug included.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules

ShellRoot {
    id: root

    // No hot reload. A reload builds a second WlSessionLock while the first still
    // holds the session: at best that locks again, at worst it is a protocol
    // error that kills this process and leaves the compositor locked with
    // nothing drawing on it. Editing the bar must not be able to do that.
    settings.watchFiles: false

    LockContext {
        id: lockCtx

        onUnlocked: lock.locked = false
    }

    WlSessionLock {
        id: lock

        locked: true

        // Unlocking is not "stop drawing". The compositor only lets go of the
        // session when the client sends unlock_and_destroy, and quickshell does
        // that when the WlSessionLock is torn down -- so quit on the way out of
        // the lock, and give the Wayland connection a moment to flush it first.
        // Quitting the instant the password is accepted races that message and
        // leaves the session locked with no client.
        //
        // On `secure` and not `locked`, because quickshell 0.3.2 never emits
        // lockedChanged for an unlock: it releases the lock, then emits only if
        // it is still locked. Waiting for that left this process running after
        // every unlock, and lock.sh's `-n` then refused every lock after it.
        onSecureChanged: if (!lock.secure) quit.start()

        surface: LockSurface {
            ctx: lockCtx
        }
    }

    Timer {
        id: quit

        interval: 200
        onTriggered: Qt.quit()
    }
}
