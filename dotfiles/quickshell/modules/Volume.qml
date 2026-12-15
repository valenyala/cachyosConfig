// Speaker volume. Scroll to change it, middle click to mute, left click for the
// mixer -- the three bindings eww's volume.sh carried, now going straight to
// PipeWire (see services/Audio.qml) instead of shelling out to wpctl.

import QtQuick
import qs.config
import qs.services

Pill {
    id: root

    required property ZonePalette zone

    text: `${Audio.icon} ${Audio.percent}%`
    tooltip: `Volume: ${Audio.percent}%`

    fg: {
        if (root.zone.valid)
            return Audio.muted ? root.zone.dim : root.zone.fg;
        return Audio.muted ? Appearance.overlay0 : Appearance.green;
    }

    color: {
        if (root.zone.valid)
            return Audio.muted ? root.zone.faint : root.zone.pill;
        return Audio.muted ? Appearance.tint(Appearance.overlay0) : Appearance.tint(Appearance.green);
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: Audio.openMixer()
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: Audio.toggleMute()
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => Audio.step(event.angleDelta.y > 0)
    }
}
