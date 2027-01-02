import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../components"

PanelWindow {
    id: root
    readonly property var theme: ThemeReader.theme
    property string kind: "Volume"
    property int level: 0
    readonly property bool muted: kind === "Muted"
    readonly property bool light: kind === "Brightness"
    readonly property color accent: muted ? theme.red : light ? theme.gold : theme.pink
    function display(label, value) {
        if (!visible) {
            const monitor = Hyprland.focusedMonitor
            const output = Quickshell.screens.find(s => s.name === monitor?.name)
            if (output) screen = output
        }
        kind = label
        level = value
        hide.restart()
    }

    anchors.bottom: true
    margins.bottom: 84
    implicitWidth: 288
    implicitHeight: 66
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    visible: hide.running || card.opacity > 0
    Timer { id: hide; interval: 1250 }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: 10
        color: Qt.alpha(root.theme.base, .95)
        border.color: Qt.alpha(root.accent, .33)
        opacity: hide.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 110 } }
        Rectangle {
            x: 12; y: 13; width: 40; height: 40; radius: 8
            color: Qt.alpha(root.accent, .15)
            UiText {
                anchors.centerIn: parent
                icon: true
                font.pixelSize: 22
                color: root.accent
                text: root.light ? "󰃠" : root.muted ? "󰝟" : root.level > 60 ? "󰕾" : root.level > 0 ? "󰖀" : "󰕿"
            }
        }
        UiText {
            x: 66; y: 13
            text: root.kind
            color: root.theme.ink
            font.weight: Font.DemiBold
        }
        UiText {
            anchors.right: parent.right
            anchors.rightMargin: 16
            y: 13
            text: root.level + "%"
            font.family: "JetBrainsMono Nerd Font"
            font.bold: true
            color: root.accent
        }
        Rectangle {
            x: 66; y: 41; width: 206; height: 6; radius: 3
            color: Qt.alpha(root.theme.ink, .16)
            clip: true
            Rectangle {
                height: parent.height
                width: parent.width * Math.min(1, Math.max(0, root.level / 100))
                radius: 3
                color: root.accent
                opacity: root.muted ? .38 : 1
                Behavior on width { NumberAnimation { duration: 95; easing.type: Easing.OutQuad } }
            }
        }
    }
}
