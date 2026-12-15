pragma Singleton

// The wayvnc and sunshine virtual screens, polled through the exact same two
// status commands Waybar and then eww called. Each prints one JSON object whose
// "text" is empty when that screen is down, which is what hides the pill.
//
// These are the only two modules that still poll a helper on a timer purely
// because the helper has no event source to listen to -- nixos/wayvnc.nix and
// nixos/sunshine.nix expose status, not a signal.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string vncText: ""
    property string vncTooltip: ""
    property string sunshineText: ""
    property string sunshineTooltip: ""

    Process {
        id: vncProc
        command: ["wayvnc-status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    root.vncText = d.text ?? "";
                    root.vncTooltip = d.tooltip ?? "";
                } catch (e) {
                    root.vncText = "";
                }
            }
        }
    }

    Process {
        id: sunshineProc
        command: ["sunshine-status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    root.sunshineText = d.text ?? "";
                    root.sunshineTooltip = d.tooltip ?? "";
                } catch (e) {
                    root.sunshineText = "";
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            vncProc.running = true;
            sunshineProc.running = true;
        }
    }
}
