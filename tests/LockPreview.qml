import QtQuick

// Geometry fixture. The actual secure surface is always owned by Hyprlock.
Item {
    id: scene
    required property string imagePath
    required property string clockText
    required property color accent
    property int clockSize: Math.floor(Math.min((width-80)/21,(height/2-100)/9))
    property int clockOffset: Math.round(height/4+10)
    Image { anchors.fill:parent; source:scene.imagePath; fillMode: Image.PreserveAspectCrop }
    Rectangle { anchors.fill:parent; color:"#8c000000" }
    Text {
        id:digits
        anchors.centerIn:parent;anchors.verticalCenterOffset:-scene.clockOffset
        color:scene.accent;font.family:"JetBrainsMono Nerd Font";font.bold:true
        font.pointSize:scene.clockSize;text:scene.clockText
    }
    Rectangle {
        id:field
        anchors.centerIn:parent
        width:340;height:54;radius:10;color:"#171821";border.color:scene.accent;border.width:2
    }
    function fits() {
        return digits.x>=0 && digits.y>=0 && digits.y+digits.height<field.y && field.y+field.height/2===height/2 && field.y+field.height<=height
    }
}
