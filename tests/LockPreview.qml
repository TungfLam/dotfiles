import QtQuick

// Geometry fixture. The actual secure surface is always owned by Hyprlock.
Item {
    id: scene
    required property string imagePath
    required property string clockText
    required property int clockSize
    required property int clockOffset
    required property int dateOffset
    required property int passwordOffset
    Image { anchors.fill:parent; source:scene.imagePath; fillMode: Image.PreserveAspectCrop }
    Rectangle { anchors.fill:parent; color:"#8c000000" }
    Text {
        id:digits
        anchors.centerIn:parent;anchors.verticalCenterOffset:-scene.clockOffset
        color:"#cba6f7";font.family:"JetBrainsMono Nerd Font";font.bold:true
        font.pointSize:scene.clockSize;text:scene.clockText
    }
    Text {
        id:day
        anchors.centerIn:parent;anchors.verticalCenterOffset:-scene.dateOffset
        color:"#cdd6f4";font.pointSize:19;text:"12-26-2026"
    }
    Rectangle {
        id:field
        anchors.centerIn:parent;anchors.verticalCenterOffset:-scene.passwordOffset
        width:320;height:56;radius:28;color:"#313244";border.color:"#cba6f7";border.width:3
    }
    function fits() {
        return digits.x>=0 && digits.y>=0 && digits.y+digits.height<day.y &&
               day.y+day.height<field.y && field.y+field.height<=height
    }
}
