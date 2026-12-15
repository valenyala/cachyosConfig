// Input-method / language badge. Click toggles rime <-> dvorak (swich.sh, the
// same script bound to SUPER+space); the label follows the active engine.
//
// The generated palette has no per-language hue to give this -- every pill in a
// zone shares one accent -- so only the two states that carry meaning survive
// into it: Chinese takes `alert` (the one colour wallcolors.awk keeps
// recognisable on its own terms) and a dead ibus takes the de-emphasised
// `dim`/`faint` pair. English and "some other engine" are just a normal pill.

import QtQuick
import Quickshell
import qs.config
import qs.services

Pill {
    id: root

    required property ZonePalette zone

    readonly property bool zh: Ibus.engineClass === "zh"
    readonly property bool off: Ibus.engineClass === "off"

    text: `󰌌 ${Ibus.label}`
    bold: true
    tooltip: Ibus.tooltip

    fg: {
        if (root.zone.valid)
            return root.off ? root.zone.dim : (root.zh ? root.zone.alert : root.zone.fg);
        switch (Ibus.engineClass) {
        case "en":
            return Appearance.green;
        case "zh":
            return Appearance.red;
        case "off":
            return Appearance.overlay0;
        default:
            return Appearance.yellow;
        }
    }

    color: {
        if (root.zone.valid)
            return root.off ? root.zone.faint : root.zone.pill;
        switch (Ibus.engineClass) {
        case "en":
            return Appearance.tint(Appearance.green);
        case "zh":
            return Appearance.tint(Appearance.red);
        case "off":
            return Appearance.tint(Appearance.overlay0);
        default:
            return Appearance.tint(Appearance.yellow);
        }
    }

    TapHandler {
        onTapped: Quickshell.execDetached(["bash", `${Quickshell.env("HOME")}/.scripts/swich.sh`])
    }
}
