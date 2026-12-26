import QtQuick
import QtQuick.Controls.Basic

Pane {
    id: root
    padding: 0
    font.family: "Inter"
    width: 1366; height: 768; background: Rectangle { color: "black" }
    property string hex: config.stringValue("Accent")
    property color accent: /^[0-9a-fA-F]{6}$/.test(hex) ? "#"+hex : "#cba6f7"
    palette.button: "#171821"
    palette.base: "#171821"
    palette.window: "#171821"
    palette.buttonText: accent
    palette.windowText: accent
    palette.text: "#f2f2fc"
    palette.highlight: accent
    palette.highlightedText: "#171821"

    property bool busy: false
    property string error: ""
    property string timeText: Qt.formatTime(new Date(),"hh:mm:ss")
    readonly property var digits: ["75557","11111","71747","71717","55711","74717","74757","71111","75757","75717","02020"]
    property real unit: Math.min((width-80)/26,(height/2-100)/11)
    Image {
        anchors.fill:parent;fillMode:Image.PreserveAspectCrop
        source:"file:///var/lib/hybrid-sddm/background.jpg"; opacity:0.45
    }
    Timer {interval:1000;repeat:true;running:true;onTriggered:root.timeText=Qt.formatTime(new Date(),"hh:mm:ss")}
    Row {
        anchors.horizontalCenter:parent.horizontalCenter
        y:root.height/4-height/2-10
        spacing:root.unit*.5
        Repeater {
            model:8
            Item {
                id:digit
                required property int index
                property string mask:root.digits[root.timeText[index]===":"?10:Number(root.timeText[index])]
                width:root.unit*(root.timeText[index]===":"?2:3)
                height:root.unit*11
                Repeater {
                    model:15
                    Rectangle {
                        required property int index
                        x:Math.round((digit.width-3*root.unit)/2+index%3*root.unit)
                        y:Math.round(Math.floor(index/3)*height)
                        width:Math.ceil(root.unit); height:Math.ceil(root.unit*2.2)
                        color:root.accent
                        visible:!!(Number(digit.mask[Math.floor(index/3)]) & (4>>(index%3)))
                    }
                }
            }
        }
    }
    component Action: Button {
        height: 36
        horizontalPadding: 16
        background: Rectangle {
            radius: 7
            color: parent.hovered ? "#343543" : "#e6171821"
            border.color: Qt.alpha(root.accent, parent.activeFocus ? 1 : .36)
        }
    }
    component Picker: ComboBox {
        height: 36
        background: Rectangle {
            radius: 7
            color: "#e6171821"
            border.color: Qt.alpha(root.accent, parent.activeFocus ? 1 : .36)
        }
    }
    function submit() {
        if (busy || !users.editText || sessions.currentIndex<0) return
        busy=true
        error=""
        sddm.login(users.editText,password.text,sessions.currentIndex)
        password.clear()
    }
    Connections {
        target:sddm
        function onLoginFailed() {
            root.busy=false
            root.error="Sign-in failed"
            password.forceActiveFocus()
        }
    }
    TextField {
        id:password
        anchors.centerIn:parent
        width:340;height:54;focus:true;enabled:!root.busy
        horizontalAlignment:TextInput.AlignHCenter
        echoMode:TextInput.Password
        color:root.accent;font.pixelSize:22
        background:Rectangle {color:"#ec171821";radius:10;border.width:2;border.color:root.accent}
        onAccepted:root.submit()
        Component.onCompleted:forceActiveFocus()
    }
    Text {
        anchors.horizontalCenter:parent.horizontalCenter;y:password.y+66
        color:"white";text:root.error;font.pixelSize:16
    }
    Row {
        anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.margins:24;spacing:10
        Picker {
            id:users;model:userModel;textRole:"name";editable:true
            currentIndex:userModel.lastIndex>=0?userModel.lastIndex:(count?0:-1)
            width:180
            onActivated:password.forceActiveFocus()
            onAccepted:password.forceActiveFocus()
        }
        Picker {
            id:sessions;model:sessionModel;textRole:"name";width:200
            currentIndex:sessionModel.lastIndex>=0?sessionModel.lastIndex:0
            onActivated:password.forceActiveFocus()
        }
    }
    Row {
        anchors.bottom:parent.bottom;anchors.right:parent.right;anchors.margins:24;spacing:10
        Action {text:"Restart";visible:sddm.canReboot;onClicked:sddm.reboot()}
        Action {text:"Power off";visible:sddm.canPowerOff;onClicked:sddm.powerOff()}
    }
}
