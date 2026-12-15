pragma ComponentBehavior: Bound

//@ pragma UseQApplication

// The bar, as one process.
//
// This is a port of the old eww bar (removed from the repo; see git history).
//
// The whole of eww's scripts/launch.sh is what this file replaces, and it is
// worth saying what went with it. eww is a daemon with a CLI, and any `eww`
// invocation that cannot reach the daemon forks *itself* into a replacement --
// unlinking the socket and binding the same path again, without telling the old
// one. The old daemon kept running, Hyprland kept its layer surfaces mapped, and
// every monitor ended up with two bars stacked on each other; nothing in the CLI
// could see it, because connections went to whichever inode the path pointed at
// now. launch.sh carried an `ss`-based watchdog, a lock file and a "kill them all
// and redraw" recovery for that, drawer.sh repeated the guard on every hover, and
// the monitor-hotplug loop existed because eww does not draw on monitors that
// appear later.
//
// None of that has an analogue here. There is one process, `Variants` follows
// Quickshell.screens, and a monitor that appears at runtime gets a bar because
// the model changed.
//
// HEADLESS outputs are skipped: those are the wayvnc and sunshine virtual screens
// (nixos/wayvnc.nix, nixos/sunshine.nix), and there is no reason to draw a bar on
// a stream.

import Quickshell
import qs.modules

ShellRoot {
    Variants {
        model: Quickshell.screens.filter(screen => !screen.name.startsWith("HEADLESS"))

        delegate: Bar {
            required property var modelData

            screen: modelData
        }
    }
}
