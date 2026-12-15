pragma Singleton

// The default *sink* (speaker) volume -- what the XF86AudioRaiseVolume/LowerVolume
// keys and "volume" mean here. Mic mute stays on XF86AudioMicMute in hyprland.lua.
//
// This is the one data source that stops being a script. eww polled volume.sh
// every 500ms because there is no pactl on this box (wireplumber/wpctl only) and
// wpctl has no subscribe mode, so a poll was the only way to follow the volume
// keys. Quickshell talks to PipeWire directly, so the number now changes when the
// volume does, twice a second is no longer the resolution of the readout, and
// there is no `wpctl` fork every half second for the life of the session.
//
// The set path still goes through PipeWire rather than wpctl for the same reason.
// The 1.5 ceiling matches the `-l 1.5` volume.sh raised with.

import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool ready: sink?.ready ?? false
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property int percent: Math.round(volume * 100)

    readonly property string icon: {
        if (muted || percent === 0)
            return "󰝟";
        if (percent < 34)
            return "󰕿";
        if (percent < 67)
            return "󰖀";
        return "󰕾";
    }

    // Without a tracker the node is listed but its audio properties are never
    // bound, so `volume` and `muted` would sit at their defaults forever.
    property var tracker: PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    function step(up: bool): void {
        if (!root.sink?.audio)
            return;
        const v = root.sink.audio.volume + (up ? 0.05 : -0.05);
        root.sink.audio.volume = Math.max(0, Math.min(1.5, v));
    }

    function toggleMute(): void {
        if (root.sink?.audio)
            root.sink.audio.muted = !root.sink.audio.muted;
    }

    // Raise the mixer rather than launch a second copy: pavucontrol does not
    // single-instance itself, so a bare `pavucontrol` on every click of the pill
    // piles up windows.
    readonly property string mixerClass: "org.pulseaudio.pavucontrol"

    function openMixer(): void {
        const open = Hyprland.toplevels.values.some(t => t.lastIpcObject?.class === root.mixerClass);
        if (open)
            // Lua dispatcher, for the reason spelled out in WindowTitle.qml.
            Hyprland.dispatch(`hl.dsp.focus({ window = "class:${root.mixerClass}" })`);
        else
            Quickshell.execDetached(["pavucontrol"]);
    }
}
