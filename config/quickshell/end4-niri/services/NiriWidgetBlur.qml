pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

/**
 * Niri has no per-widget blur radius (ext-background-effect exposes only the
 * blurRegion). The "Blur widgets" slider therefore drives niri's global blur,
 * by writing ~/.config/niri-end4/cfg/end4-widget-blur.kdl and reloading niri.
 * config.kdl includes that file last, so it overrides all earlier blur nodes.
 */
Singleton {
    id: root

    readonly property string kdlPath: `${Directories.config}/niri-end4/cfg/end4-widget-blur.kdl`
    readonly property string header: "// Managed by the end4-niri shell (Widgets > Blur widgets).\n"

    function passesFor(value) {
        if (value < 12) return 1
        if (value < 30) return 2
        if (value < 50) return 3
        return 4
    }

    function offsetFor(value) {
        return Math.max(1, Math.round((0.5 + value / 64 * 7) * 10) / 10)
    }

    function writeKdl(value) {
        let kdl = root.header
        kdl += "blur {\n"
        kdl += `    passes ${root.passesFor(value)}\n`
        kdl += `    offset ${root.offsetFor(value)}\n`
        kdl += "    noise 0.02\n"
        kdl += "    saturation 1.5\n"
        kdl += "}\n"
        kdlFile.setText(kdl)
    }

    property real pendingValue: 32

    function schedule(value) {
        root.pendingValue = value
        debounce.restart()
    }

    function applyNow(value) {
        root.pendingValue = value
        debounce.stop()
        root.writeKdl(value)
        reloadProc.running = true
    }

    Timer {
        id: debounce
        interval: 350
        onTriggered: {
            root.writeKdl(root.pendingValue)
            reloadProc.running = true
        }
    }

    FileView {
        id: kdlFile
        path: root.kdlPath
    }

    Process {
        id: reloadProc
        command: ["niri", "msg", "action", "load-config-file"]
    }
}
