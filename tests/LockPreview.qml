import QtQuick

// Preview the native widgets using the reference geometry in hyprlock.conf.
Item {
    id:scene
    required property string imagePath
    required property var offsets
    readonly property real unit:Math.min(height/768,width/560)
    Image { anchors.fill:parent; source:scene.imagePath; fillMode: Image.PreserveAspectCrop }
    component Label:Text {
        required property int slot
        anchors.centerIn:parent
        anchors.verticalCenterOffset:-scene.offsets[slot]*scene.unit
        color:"#e2e4ef"; font.family:"JetBrainsMono Nerd Font"; font.pixelSize:14*scene.unit
    }
    Label { id:clock; slot:0; text:"5:47"; font.weight:Font.ExtraBold; style:Text.Outline; styleColor:color; font.pixelSize:112*scene.unit; color:"#969aac" }
    Label { id:date; slot:1; text:"Wed  <font color='pink'>◦</font>  11  <font color='aquamarine'>◦</font>  Feb  <font color='lightblue'>◦</font>  2026" }
    Rectangle {
        id:face; anchors.centerIn:parent; anchors.verticalCenterOffset:-scene.offsets[2]*scene.unit
        width:84*scene.unit; height:width; radius:width/2; color:"#80777c95"
    }
    Label { slot:3; text:"C"; font.family:"Inter"; font.bold:true; font.pixelSize:34*scene.unit }
    Label { id:account; slot:4; text:"core" }
    Rectangle {
        id:field; anchors.centerIn:parent; anchors.verticalCenterOffset:-scene.offsets[5]*scene.unit
        width:154*scene.unit;height:28*scene.unit;radius:height/2;color:"#659399b2"
    }
    function fits() {
        return clock.x>=0 && clock.y>=0 && clock.y+clock.height/2<date.y &&
            date.y+date.height<face.y && face.y+face.height<account.y &&
            account.y+account.height<field.y && field.y+field.height<height
    }
}
