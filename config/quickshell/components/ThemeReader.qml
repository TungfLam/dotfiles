pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var next: ({
            base: "#1e2029",
            ink: "#e4e6f0",
            accent: "#cba6f7",
            surface: "#242730",
            muted: "#b2b6c8",
            hover: "#323543",
            line: "#404354",
            blue: "#8eb5cd",
            pink: "#f9b1c5",
            green: "#a6e3a1",
            gold: "#f0cf7a",
            red: "#f38ba8"
        })
    property var previous: null
    property real progress: 1
    readonly property var theme: {
        if (progress === 1 || !previous) return next
        const result = {}
        for (const key in next)
            result[key] = Qt.tint(previous[key] || next[key], Qt.alpha(next[key], progress))
        return result
    }
    function change(colors) {
        if (!colors || !colors.base || !colors.ink) return
        const start = theme
        transition.stop()
        previous = start
        next = colors
        transition.restart()
    }
    NumberAnimation {
        id: transition
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: 800
        easing.type: Easing.InOutQuad
    }
    FileView {
        path: Quickshell.env("HOME") + "/.cache/hybrid/theme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.change(JSON.parse(text())) }
            catch (error) { console.warn("Invalid desktop palette", error) }
        }
    }
}
