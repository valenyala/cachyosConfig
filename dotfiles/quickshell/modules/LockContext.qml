// The lock's shared state: the typed password, the PAM conversation, and which
// monitor is holding the input field.
//
// It is one object for the whole lock rather than one per surface because the
// keyboard is not per-surface. Under ext-session-lock the compositor gives
// keyboard focus to exactly one lock surface -- whichever monitor was focused
// when the lock came up -- and Qt delivers key events only to that surface's
// window. hyprlock never had to care: it is one GL client drawing every output
// and reading the seat itself, so its single input-field on HDMI-A-1 collected
// keystrokes no matter where the pointer was. Here, every surface installs a
// key handler that forwards into this object, and only one of them draws the
// field. Type on the left monitor, the dots appear on the centre one.
//
// PAM runs against /etc/pam.d/quickshell-lock (nixos/desktop.nix). It is a
// separate service rather than "login" or "su" so that what unlocks this screen
// is stated in one place and cannot be widened by something else's stack.

import QtQuick
import Quickshell
import Quickshell.Services.Pam

QtObject {
    id: root

    // What has been typed. Never logged, never written anywhere -- it goes to
    // PamContext.respond and is cleared the moment the attempt completes.
    property string buffer: ""

    property bool busy: false      // an attempt is in flight
    property bool failed: false    // the last attempt was rejected
    property int attempts: 0
    property string error: ""      // what to show under the field on failure

    signal unlocked

    // Whether the clock and the field are on screen at all.
    //
    // They start off. A locked screen spends nearly all of its time with nobody
    // in front of it, and for that whole stretch the only thing worth drawing
    // is the wallpaper -- the same reason the rotation here is 5 minutes and
    // not the desktop's 30. Any key or any pointer movement calls poke(), which
    // brings them up and starts the countdown below; after idleMs of neither,
    // they fade back out.
    //
    // Shared rather than per-surface for the same reason `buffer` is: the
    // compositor gives keyboard focus to one surface and the field is drawn on
    // another, so "was there input?" cannot be a question any single surface
    // can answer. Moving the mouse on the left monitor lights up the centre one.
    property bool revealed: false

    // Whether the field draws the password as itself rather than as dots.
    //
    // On by default, and put back on whenever the field fades out again below.
    // This is a desk in a room the owner is the only one typing in, and the
    // thing the dots actually cost here is telling a mistyped password from the
    // wrong one; hiding it is the exception you ask for -- someone reading over
    // your shoulder -- rather than the state the lock sits in. Ctrl+R toggles
    // it from the keyboard and the eye at the right of the field toggles it
    // from the mouse -- both, because the pointer is usually sitting on a
    // different monitor from the one drawing the field.
    property bool showPassword: true

    // How long the field stays up with nothing happening. Long enough to think
    // about which password this machine wants, short enough that a walk-past
    // does not leave it lit.
    readonly property int idleMs: 8000

    function poke(): void {
        root.revealed = true;
        idle.restart();
    }

    function toggleReveal(): void {
        root.showPassword = !root.showPassword;

        // A poke as well, so asking to see the password also buys a fresh
        // idleMs: reading back what you typed is the one moment the countdown
        // should not be running out underneath you.
        root.poke();
    }

    readonly property Timer idleTimer: Timer {
        id: idle

        interval: root.idleMs
        onTriggered: {
            // A half-typed password or an attempt still with PAM keeps it up:
            // hiding the field mid-attempt would look like the keystrokes went
            // nowhere, and the buffer outlives the fade either way.
            if (root.busy || root.buffer.length > 0) {
                idle.restart();
            } else {
                root.revealed = false;

                // Back to the default along with it: a "hide it" was for the
                // person who was standing there, and they are gone by the time
                // the field has idled its way back out.
                root.showPassword = true;
            }
        }
    }

    // The monitor the clock and password field are drawn on.
    //
    // HDMI-A-1 when it is there, which is where hyprlock.conf put the field and
    // where this desk's keyboard is pointed. It is a fallback rather than a
    // constant because that monitor is not always up: CTRL+ALT+[ and ] toggle
    // the outer two, SUPER+A blanks all three, and a lock that draws its only
    // input field on a monitor that is not present is a lock with no visible
    // way in. HEADLESS outputs -- the wayvnc and sunshine virtual screens -- are
    // considered last for the same reason the bar skips them: nobody is sitting
    // in front of one.
    readonly property string inputMonitor: {
        const names = Quickshell.screens.map(s => s.name);
        if (names.includes("HDMI-A-1"))
            return "HDMI-A-1";

        const real = names.filter(n => !n.startsWith("HEADLESS"));
        if (real.length > 0)
            return real[0];

        return names.length > 0 ? names[0] : "";
    }

    // One key, from whichever surface has focus.
    function key(event): void {
        if (root.busy)
            return;

        // Whether the field was already up before this key. A space or an
        // Enter at a hidden field is the "wake the screen" key, not the start
        // of a password: a space went into the buffer as an invisible leading
        // character (centred text, nothing to see) and every attempt after it
        // was rejected with the right password showing in the field.
        const wasRevealed = root.revealed;

        // Before anything else, and for every key rather than only printable
        // ones: the first thing typed at a hidden field both raises it and goes
        // into the buffer, so typing the password blind from a black-and-
        // wallpaper screen works exactly as it would if the field were up.
        root.poke();

        if (!wasRevealed && root.buffer.length === 0
                && (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter))
            return;

        // Any keystroke after a rejection clears the failure text, so the field
        // is not still saying "wrong password" over the next attempt's dots.
        root.failed = false;

        switch (event.key) {
        case Qt.Key_Return:
        case Qt.Key_Enter:
            // An empty submit is never the password, only a failed attempt
            // that bumps the counter.
            if (root.buffer.length > 0)
                root.submit();
            return;
        case Qt.Key_Backspace:
            root.buffer = (event.modifiers & Qt.ControlModifier) ? "" : root.buffer.slice(0, -1);
            return;
        case Qt.Key_Escape:
            root.buffer = "";
            return;
        case Qt.Key_R:
            if (event.modifiers & Qt.ControlModifier) {
                root.toggleReveal();
                return;
            }
            break;
        case Qt.Key_U:
            if (event.modifiers & Qt.ControlModifier) {
                root.buffer = "";
                return;
            }
            break;
        }

        // Printable characters only. `event.text` is empty for modifiers and
        // arrows, and control characters (Ctrl+<letter> arrives as \x01..\x1a)
        // have no business in the buffer.
        // DEL (0x7f, the Delete key) is a control character too, and an
        // invisible one in the field.
        if (event.text.length > 0 && event.text.charCodeAt(0) >= 0x20 && event.text.charCodeAt(0) !== 0x7f)
            root.buffer += event.text;
    }

    function submit(): void {
        if (root.busy)
            return;

        root.busy = true;
        root.error = "";

        // start() opens the conversation; the password goes out from the
        // pamMessage handler below, when PAM actually asks for it.
        if (!pam.start()) {
            root.busy = false;
            root.failed = true;
            root.error = "pam start failed";
            root.buffer = "";
        }
    }

    readonly property PamContext pamCtx: PamContext {
        id: pam

        config: "quickshell-lock"

        // PAM asks, we answer. `responseRequired` distinguishes the password
        // prompt from the informational messages a stack can also emit
        // (expiry warnings and the like), which want no response at all.
        onPamMessage: {
            if (pam.responseRequired)
                pam.respond(root.buffer);
        }

        onCompleted: result => {
            root.busy = false;
            root.buffer = "";

            if (result === PamResult.Success) {
                root.unlocked();
                return;
            }

            root.attempts++;
            root.failed = true;
            root.error = pam.messageIsError && pam.message !== "" ? pam.message : PamResult.toString(result);

            // Restart the countdown from the rejection rather than from the
            // last keystroke, so the failure text gets its full idleMs on
            // screen even when PAM took a while to say no.
            root.poke();
        }

        onError: err => {
            root.busy = false;
            root.buffer = "";
            root.attempts++;
            root.failed = true;
            root.error = PamError.toString(err);
            root.poke();
        }
    }
}
