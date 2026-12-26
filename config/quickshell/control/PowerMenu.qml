import QtQuick
import Quickshell
import "../components"

PopupFrame {
    id: menu
    persistent: true
    centered: true
    panelOpacity: .88
    cardWidth: 452
    cardHeight: 108
    readonly property var actions: [
        ["Lock", "", "blue"], ["Suspend", "", "accent"], ["Log out", "󰍃", "green"],
        ["Restart", "", "gold"], ["Power off", "", "red"]
    ]
    property int selected: 0
    property int armed: -1
    function open(shutdown) {
        selected = shutdown ? 4 : 0
        armed = -1
        if (!shown) toggle()
        Qt.callLater(() => keys.forceActiveFocus())
    }
    function choose(index) {
        if (!shown || index < 0 || index >= actions.length) return
        selected = index
        if (index >= 2 && armed !== index) {
            armed = index
            reset.restart()
            return
        }
        dismiss()
        Quickshell.execDetached([desk, "power-action", actions[index][0]])
    }
    onSelectedChanged: armed = -1
    onShownChanged: if (!shown) armed = -1
    Timer { id: reset; interval: 4000; onTriggered: menu.armed = -1 }
    Row {
        id: keys
        parent: menu.body
        anchors.centerIn: parent
        spacing: 10
        Keys.onLeftPressed: menu.selected = (menu.selected + 4) % 5
        Keys.onRightPressed: menu.selected = (menu.selected + 1) % 5
        Keys.onEscapePressed: menu.dismiss()
        Keys.onPressed: event => {
            if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
                event.accepted = true
                if (!event.isAutoRepeat) menu.choose(menu.selected)
            }
        }
        Repeater {
            model: menu.actions
            Rectangle {
                id: tile
                required property int index
                required property var modelData
                readonly property color tint: menu.theme[modelData[2]]
                readonly property bool confirm: menu.armed === index
                width: Math.min(76, (menu.body.width - 60) / 5)
                height: 76
                radius: 9
                border.color: menu.selected === index ? tint : "transparent"
                color: menu.theme.surface
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 8
                    color: tile.tint
                    opacity: tile.confirm ? 1 : hit.containsMouse ? .21 : menu.selected === tile.index ? .13 : 0
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.InOutQuad } }
                }
                UiText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 10
                    icon: true
                    font.pixelSize: 27
                    color: tile.confirm ? menu.theme.base : tile.tint
                    text: tile.confirm ? "" : tile.modelData[1]
                }
                UiText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 52
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: tile.confirm ? menu.theme.base : menu.theme.ink
                    text: tile.confirm ? "Confirm" : tile.modelData[0]
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: menu.choose(tile.index)
                }
            }
        }
    }
}
