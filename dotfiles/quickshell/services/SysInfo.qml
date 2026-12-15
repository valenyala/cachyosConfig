pragma Singleton

// CPU / GPU / RAM and the primary network link, on the same cadence Waybar and
// then eww used: 4s for hardware, 5s for the network.
//
// The three hardware figures come back from one script rather than three, which
// is the only change from eww's defpolls. Nothing about them needed a process
// each -- they were three separate `bash ...` spawns every 4 seconds purely
// because eww's defpoll takes one command -- and cpu.sh has to sit through a
// 0.3s sampling window regardless, so the merged script is no slower.
//
// The network stays separate: a different cadence, and nmcli is slow enough that
// it has no business sharing a window with the /proc reads.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property int cpu: 0
    property real mem: 0
    property int gpu: 0

    property string netIcon: ""
    property bool netConnected: true

    Process {
        id: sysProc
        command: ["bash", Quickshell.shellPath("scripts/sysinfo.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    root.cpu = d.cpu;
                    root.mem = d.mem;
                    root.gpu = d.gpu;
                } catch (e) {
                    // Leave the last good reading up rather than blanking the pills.
                }
            }
        }
    }

    Process {
        id: netProc
        command: ["bash", Quickshell.shellPath("scripts/network.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    root.netIcon = d.icon;
                    root.netConnected = d.class !== "disconnected";
                    // network.sh also returns a `tooltip` (SSID and signal, or the
                    // connection name). Nothing reads it now that the hardware
                    // drawer has no tooltips.
                } catch (e) {}
            }
        }
    }

    // `running = true` on an already-running Process is ignored, so a poll that
    // overruns its interval is skipped rather than piling up.
    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: sysProc.running = true
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: netProc.running = true
    }
}
