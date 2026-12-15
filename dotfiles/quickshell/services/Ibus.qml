pragma Singleton

// The active ibus engine as a language badge (中 / EN).
//
// Event-driven, not polled: scripts/ibus.sh blocks on a FIFO that
// ../../../scripts/{dvorak,rime}.sh signal after they switch, and prints one JSON
// object per switch. The FIFO is `qs-ibus.fifo`.

import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string label: "--"
    property string engineClass: "off"   // "en" | "zh" | "off" | "other"
    property string tooltip: ""

    Process {
        command: ["bash", Quickshell.shellPath("scripts/ibus.sh")]
        running: true

        // One JSON object per line, for as long as the shell lives -- eww's
        // `deflisten`, which is just a long-running process read line by line.
        stdout: SplitParser {
            onRead: line => {
                try {
                    const d = JSON.parse(line);
                    root.label = d.label;
                    root.engineClass = d.class;
                    root.tooltip = d.tip ?? "";
                } catch (e) {}
            }
        }
    }
}
