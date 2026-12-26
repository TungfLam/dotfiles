import QtQuick

// Geometry fixture. The actual secure surface is always owned by Hyprlock.
Item {
    id: scene
    required property string imagePath
    required property string clockPath
    required property color accent
    property int clockSize: 5*Math.floor(Math.min(width*.52/25.5,(height/2-100)/5))
    property int clockOffset: Math.round(height/4+10)
    Image { anchors.fill:parent; source:scene.imagePath; fillMode: Image.PreserveAspectCrop }
    Rectangle { anchors.fill:parent; color:"#8c000000" }
    Image {
        id:digits
        anchors.centerIn:parent;anchors.verticalCenterOffset:-scene.clockOffset
        source:scene.clockPath; height:scene.clockSize; width:height*sourceSize.width/Math.max(1,sourceSize.height)
    }
    Rectangle {
        id:field
        anchors.centerIn:parent
        width:340;height:52;radius:8;color:"#6b171821";border.color:Qt.alpha(scene.accent,.3);border.width:1
    }
    function fits() {
        return digits.x>=0 && digits.y>=0 && digits.y+digits.height<field.y && field.y+field.height/2===height/2 && field.y+field.height<=height
    }
}
