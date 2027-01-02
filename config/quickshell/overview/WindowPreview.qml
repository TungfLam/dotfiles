import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"

Rectangle {
    id: tile
    required property var paletteData
    required property var client
    property bool miniature: false
    property bool hovered: false
    readonly property var surface: ToplevelManager.toplevels.values.find(t => {
        const address = t.HyprlandToplevel.address;
        return address && address.toLowerCase().replace(/^0x/, "") === client.id.toLowerCase().replace(/^0x/, "");
    }) || null
    readonly property string iconPath: Quickshell.iconPath(client.app, true) || Quickshell.iconPath(client.app.toLowerCase(), true)
    color: tile.paletteData.surface
    radius: miniature ? 4 : 9
    border.color: hovered ? tile.paletteData.accent : client.hidden ? tile.paletteData.muted : tile.paletteData.line
    border.width: hovered ? 2 : 1
    Behavior on border.color {
        enabled: ThemeReader.progress >= 1
        ColorAnimation {
            duration: 110
        }
    }
    ScreencopyView {
        id: preview
        anchors.fill: parent
        anchors.margins: tile.miniature ? 2 : 6
        captureSource: tile.surface || null
        live: false
        opacity: tile.client.hidden ? .52 : 1
    }
    Image {
        id: logo
        anchors.horizontalCenter: parent.horizontalCenter
        y: preview.hasContent ? parent.height - height * .65 : (parent.height - height) / 2
        width: Math.min(parent.width * .55, parent.height * .55, preview.hasContent ? 38 : 56)
        height: width
        source: tile.iconPath
        visible: status === Image.Ready && (!preview.hasContent || (!tile.miniature && !tile.hovered))
    }
    UiText {
        visible: !preview.hasContent && !logo.visible && tile.height>=20
        width: parent.width * .8
        anchors.centerIn: parent
        text: tile.client.app || "Window"
        horizontalAlignment: Text.AlignHCenter
        color: tile.paletteData.ink
        font.pixelSize: tile.miniature ? 12 : 18
    }
    Rectangle {
        visible: tile.client.hidden && !tile.miniature
        x: 12
        y: 12
        width: 32
        height: 32
        radius: 8
        color: Qt.alpha(tile.paletteData.base,.94)
        UiText {
            anchors.centerIn: parent
            icon: true
            text: ""
            color: tile.paletteData.gold
        }
    }
}
