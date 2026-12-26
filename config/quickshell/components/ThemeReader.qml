import QtQuick
import Quickshell
import Quickshell.Io

Process {
    id: root
    command: [Quickshell.env("HOME") + "/.local/bin/desk", "palette"]
    running: true
    property var theme: ({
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
    stdout: StdioCollector {
        onStreamFinished: {
            if (text.trim())
                root.theme = JSON.parse(text);
        }
    }
}
