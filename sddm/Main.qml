import QtQuick
import QtQuick.Controls.Basic

Pane {
    id: root
    padding: 0
    font.family: "Inter"
    width: 1366; height: 768; background: Rectangle { color: "#222532" }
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
    readonly property real unit: Math.min(height/768, width/560)
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property int small: Math.max(13, Math.round(14*unit))
    property date now: new Date()
    readonly property string account: users.editText.trim()
    readonly property string face: users.currentText===account && users.currentValue ? String(users.currentValue) : ""
    Timer { interval:1000; repeat:true; running:true; onTriggered:root.now=new Date() }
    Image {
        anchors.fill:parent; fillMode:Image.PreserveAspectCrop
        source:"file:///var/lib/hybrid-sddm/background.jpg"
    }
    Text {
        id: clock
        anchors.centerIn:parent; anchors.verticalCenterOffset:-168*root.unit
        font.family:root.mono; font.weight:Font.ExtraBold; style:Text.Outline; styleColor:color; font.pixelSize:112*root.unit
        color:"#969aac"
        text:root.now.getHours()+":"+Qt.formatTime(root.now,"mm")
    }
    Row {
        anchors.centerIn:parent; anchors.verticalCenterOffset:-100*root.unit
        spacing:root.small
        Repeater {
            model:["ddd","","dd","","MMM","","yyyy"]
            Text {
                required property string modelData
                required property int index
                font.family:root.mono; font.pixelSize:root.small
                text:modelData ? Qt.locale("C").toString(root.now,modelData) : "◦"
                color:modelData ? "#e2e4ef" : ["pink","aquamarine","lightblue"][(index-1)/2]
            }
        }
    }
    Rectangle {
        anchors.centerIn:parent; anchors.verticalCenterOffset:198*root.unit
        width:84*root.unit; height:width; radius:width/2; color:"#80777c95"
        Text {
            anchors.centerIn:parent; color:"#f1efff"; font.bold:true
            font.pixelSize:34*root.unit; text:root.account.slice(0,1).toUpperCase()
            visible:!portrait.ready
        }
        Canvas {
            id: portrait
            anchors.centerIn:parent; width:74*root.unit; height:width
            property string url:root.face.startsWith("/") ? "file://"+root.face : root.face
            property bool ready:false
            onUrlChanged:{
                ready=false
                if (url) loadImage(url)
                requestPaint()
            }
            onImageLoaded:requestPaint()
            onPaint:{
                const ctx=getContext("2d")
                ctx.reset()
                ready=!!url && isImageLoaded(url)
                if (!ready) return
                ctx.beginPath()
                ctx.arc(width/2,height/2,width/2,0,Math.PI*2)
                ctx.clip()
                ctx.drawImage(url,0,0,width,height)
            }
        }
    }
    Text {
        anchors.centerIn:parent; anchors.verticalCenterOffset:260*root.unit
        text:root.account; textFormat:Text.PlainText
        color:"#e2e4ef"; font.family:root.mono; font.pixelSize:root.small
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
        if (busy || !account || sessions.currentIndex<0) return
        busy=true
        error=""
        sddm.login(account,password.text,sessions.currentIndex)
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
        anchors.centerIn:parent; anchors.verticalCenterOffset:316*root.unit
        width:154*root.unit; height:28*root.unit; padding:0
        focus:true; enabled:!root.busy
        horizontalAlignment:TextInput.AlignHCenter
        verticalAlignment:TextInput.AlignVCenter
        echoMode:TextInput.Password
        color:"#f1efff"; font.pixelSize:root.small
        background:Rectangle {
            color:root.failed?"#75c56d83":"#659399b2"; radius:height/2
            Behavior on color { ColorAnimation { duration:150 } }
        }
        onAccepted:root.submit()
        KeyNavigation.tab:options
        Component.onCompleted:forceActiveFocus()
    }
    Text {
        anchors.horizontalCenter:parent.horizontalCenter
        y:password.y+password.height+6
        color:"#ffb3c1"; text:root.error; font.pixelSize:root.small
    }
    Button {
        id:options
        anchors.bottom:parent.bottom; anchors.right:parent.right; anchors.margins:18
        width:42; height:38; text:"•••"
        Accessible.name:"Login options"
        background:Panel {}
        KeyNavigation.tab:password
        Keys.onReturnPressed:clicked()
        onClicked:settings.open()
    }
    Popup {
        id:settings
        x:options.x+options.width-width; y:options.y-height-8
        padding:14; focus:true; modal:true
        background:Rectangle { radius:12; color:"#f2222532"; border.color:"#405f6475" }
        onOpened:users.forceActiveFocus()
        onClosed:password.forceActiveFocus()
        contentItem:Column {
            spacing:10
            Picker {
                id:users; model:userModel; textRole:"name"; valueRole:"icon"; editable:true
                currentIndex:userModel.lastIndex>=0?userModel.lastIndex:(count?0:-1)
                width:240; Accessible.name:"Account"
                onEditTextChanged:if (password) password.clear()
                onAccepted:settings.close()
            }
            Picker {
                id:sessions; model:sessionModel; textRole:"name"; width:240
                currentIndex:sessionModel.lastIndex>=0?sessionModel.lastIndex:0
                Accessible.name:"Session"
                onActivated:settings.close()
            }
            Row {
                spacing:10
                Action {text:"Restart";visible:sddm.canReboot;onClicked:sddm.reboot()}
                Action {text:"Power off";visible:sddm.canPowerOff;onClicked:sddm.powerOff()}
                Button {text:"Done";height:42;width:120;background:Panel {} onClicked:settings.close()}
            }
        }
    }
}
