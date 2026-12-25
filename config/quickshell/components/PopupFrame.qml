import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root
    property int cardWidth: 400
    property int cardHeight: 540
    property bool centered: false
    property alias body: frame
    property string desk: Quickshell.env("HOME") + "/.local/bin/desk"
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
    property bool shown: false
    function refreshPalette() {
        paletteReader.running = true;
    }
    property bool persistent: false
    property bool mapped: !persistent
    property string expanded: ""
    visible: mapped
    function dismiss() {
        expanded = "";
        shown = false;
        exitTimer.start();
    }
    function restoreFocus() {
        keyboard.forceActiveFocus();
    }
    function toggle() {
        if (shown) {
            dismiss();
            return;
        }
        exitTimer.stop();
        mapped = true;
        shown = true;
        restoreFocus();
        refreshPalette();
    }
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "transparent"
    Component.onCompleted: if (!persistent)
        shown = true
    Timer {
        id: exitTimer
        interval: 155
        onTriggered: {
            if (root.persistent)
                root.mapped = false;
            else
                Qt.quit();
        }
    }
    Process {
        id: paletteReader
        command: [root.desk, "palette"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    root.theme = JSON.parse(text);
            }
        }
    }
    MouseArea {
        id: keyboard
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (root.expanded)
                root.expanded = "";
            else
                root.dismiss();
        }
        Keys.onPressed: event => {
            if (root.persistent && event.key === Qt.Key_A && (event.modifiers & Qt.MetaModifier)) {
                event.accepted = true;
                if (!event.isAutoRepeat)
                    root.dismiss();
            }
        }
        onClicked: root.dismiss()
    }
    Rectangle {
        id: frame
        width: Math.min(root.width - 28, root.cardWidth)
        height: Math.min(root.height - 76, root.cardHeight)
        x: root.centered ? (root.width - width) / 2 : root.width - width - 14
        y: (root.centered ? (root.height - height) / 2 : 54) + (root.shown ? 0 : -10)
        opacity: root.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 145
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: 155
                easing.type: Easing.OutCubic
            }
        }
        radius: 20
        color: root.theme.base
        border.color: root.theme.line
        MouseArea {
            anchors.fill: parent
        }
    }
}
