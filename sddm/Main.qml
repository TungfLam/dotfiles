import QtQuick
import QtQuick.Controls.Basic

Pane {
    id: root
    padding: 0
    font.family: "Inter"
    width: 1366; height: 768; background: Rectangle { color: "black" }
    property string hex: config.stringValue("Accent")
    property color accent: /^[0-9a-fA-F]{6}$/.test(hex) ? "#"+hex : "#cba6f7"
    property string meanHex: config.stringValue("Mean")
    property color mean: /^[0-9a-fA-F]{6}$/.test(meanHex) ? "#"+meanHex : accent
    property bool failed: error.length>0
    Timer { id: recover; interval:1600; onTriggered:root.error="" }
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
    property real unit: Math.max(1,Math.floor(Math.min(width*.52/25.5,(height/2-100)/5)))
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
                height:root.unit*5
                Repeater {
                    model:15
                    Rectangle {
                        required property int index
                        x:Math.round((digit.width-3*root.unit)/2+index%3*root.unit)
                        y:Math.round(Math.floor(index/3)*height)
                        width:Math.ceil(root.unit); height:Math.ceil(root.unit)
                        color:root.accent
                        visible:!!(Number(digit.mask[Math.floor(index/3)]) & (4>>(index%3)))
                    }
                }
            }
        }
    }
    component Panel: Rectangle {
        radius: 8
        color: Qt.tint("#8710151e", Qt.alpha(root.mean,parent.hovered ? .34 : .17))
        border.color: Qt.alpha(root.accent,parent.activeFocus ? .55 : .22)
        Behavior on color { ColorAnimation { duration:140 } }
    }
    component Action: Button {
        id: button
        width:42; height:42
        background:Panel {}
        ToolTip.visible:hovered
        ToolTip.delay:400
        ToolTip.text:text
        contentItem:Canvas {
            onPaint:{
                const ctx=getContext("2d")
                ctx.reset()
                ctx.translate(width/2,height/2)
                ctx.strokeStyle="#f3f3fa"
                ctx.lineWidth=1.8
                ctx.lineCap="round"
                ctx.beginPath()
                if (button.text==="Restart") {
                    ctx.arc(0,0,8,-1.12,4.1)
                    ctx.moveTo(-5,-10);ctx.lineTo(-5,-5);ctx.lineTo(0,-5)
                } else {
                    ctx.arc(0,0,8,-.85,Math.PI+.85)
                    ctx.moveTo(0,-10);ctx.lineTo(0,-1)
                }
                ctx.stroke()
            }
        }
    }
    component Picker: ComboBox {
        height:42
        palette.buttonText:"#f2f2fc"
        background:Panel {}
        indicator: Text {
            x:parent.width-24
            anchors.verticalCenter: parent.verticalCenter
            color:"#f2f2fc";text:"⌄";font.pixelSize:16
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
            recover.restart()
            password.forceActiveFocus()
        }
    }
    TextField {
        id:password
        anchors.centerIn:parent
        width:340;height:52;focus:true;enabled:!root.busy
        horizontalAlignment:TextInput.AlignHCenter
        echoMode:TextInput.Password
        color:root.accent;font.pixelSize:22
        background:Rectangle {color:"#6b171821";radius:8;border.width:1
            border.color:root.failed?"#ed8890":Qt.alpha(root.accent,password.activeFocus?.42:.30)
            Behavior on border.color { ColorAnimation { duration:160 } }}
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
