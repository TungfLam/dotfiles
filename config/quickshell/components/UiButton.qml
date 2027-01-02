import QtQuick

Rectangle {
    id: button
    required property var tones
    property string glyph
    property string label: ""
    property color tint: tones.ink
    property bool selected: false
    signal chosen
    width: 36
    height: 36
    radius: 8
    color: selected ? Qt.alpha(tint, 0.16) : hit.containsMouse ? tones.hover : tones.surface
    Behavior on color {
        enabled: ThemeReader.progress >= 1
        ColorAnimation {
            duration: 120
        }
    }
    UiText {
        anchors.centerIn: parent
        icon: !button.label
        text: button.label || button.glyph
        color: button.tint
        font.pixelSize: icon ? 16 : 13
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.chosen()
    }
}
