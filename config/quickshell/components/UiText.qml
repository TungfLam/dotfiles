import QtQuick

Text {
    Behavior on color { ColorAnimation { duration: 400 } }
    property bool icon: false
    font.family: icon ? "JetBrainsMono Nerd Font" : "Inter"
    font.pixelSize: icon ? 17 : 14
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
