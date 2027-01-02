import QtQuick

Rectangle {
    id: tile
    required property var tones
    required property string label
    required property string iconText
    required property string detail
    required property color tone
    property bool checked: false
    property bool expanded: false
    property bool hasMenu: false
    signal toggle
    signal expand
    height: 60
    radius: 8
    color: checked ? Qt.alpha(tone, body.containsMouse || arrow.containsMouse ? .40 : .32) : body.containsMouse ? tones.hover : tones.surface
    border.color: checked || expanded ? Qt.alpha(tone, .55) : "transparent"
    scale: body.pressed ? 0.98 : 1
    Behavior on color {
        enabled: ThemeReader.progress >= 1
        ColorAnimation {
            duration: 120
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: 90
        }
    }
    UiText {
        x: 13
        height: parent.height
        icon: true
        text: tile.iconText
        color: tile.tone
    }
    UiText {
        x: 41
        y: 12
        width: body.width - 42
        text: tile.label
        color: tile.tones.ink
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }
    UiText {
        x: 41
        y: 32
        width: body.width - 42
        text: tile.detail
        color: tile.tones.ink
        font.pixelSize: 12
    }
    MouseArea {
        id: body
        anchors.fill: parent
        anchors.rightMargin: tile.hasMenu ? 34 : 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.toggle()
    }
    Rectangle {
        visible: tile.hasMenu
        width: 32
        height: 36
        radius: 10
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        color: arrow.containsMouse ? Qt.alpha(tile.tone, .12) : "transparent"
        UiText {
            anchors.centerIn: parent
            text: ""
            icon: true
            color: tile.tone
            rotation: tile.expanded ? 180 : 0
            Behavior on rotation {
                NumberAnimation {
                    duration: 150
                }
            }
        }
        MouseArea {
            id: arrow
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.expand()
        }
    }
}
