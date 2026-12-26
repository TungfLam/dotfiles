import QtQuick
import QtQuick.Controls
import Quickshell
import "../components"

Item {
    id: root
    required property var session
    required property var display
    readonly property var theme: ThemeReader.theme
    property rect box: Qt.rect(0,0,0,0)
    property bool fixed: false
    readonly property bool valid: box.width>=2 && box.height>=2
    readonly property bool mine: session.owner===root
    function clearBox() { fixed=false; box=Qt.rect(0,0,0,0) }
    function activate() {
        if (!mine) {
            if (session.owner) session.owner.clearBox()
            session.owner=root
        }
    }
    function mode(index) {
        activate()
        session.mode=index
        clearBox()
        if (index===2) { box=Qt.rect(0,0,width,height); fixed=true }
    }
    function windowAt(x,y) {
        const a=x+display.x,b=y+display.y
        const w=session.snapshot.windows.find(r=>a>=r[0] && b>=r[1] && a<r[0]+r[2] && b<r[1]+r[3])
        if (!w) { clearBox(); return }
        bounds(w[0]-display.x,w[1]-display.y,w[0]+w[2]-display.x,w[1]+w[3]-display.y)
    }
    function bounds(a,b,c,d) {
        const x=v=>Math.round(Math.max(0,Math.min(width,v)))
        const y=v=>Math.round(Math.max(0,Math.min(height,v)))
        box=Qt.rect(Math.min(x(a),x(c)),Math.min(y(b),y(d)),Math.abs(x(a)-x(c)),Math.abs(y(b)-y(d)))
    }
    function finish(record) {
        if (!valid || !mine || session.state!=="ready") return
        const geometry=(display.x+box.x)+","+(display.y+box.y)+" "+box.width+"x"+box.height
        const args=[session.desk,record?"record":"frozen",geometry,session.snapshot.session]
        session.cancel(!record)
        if (!record) session.state="saving"
        Quickshell.execDetached(args)
    }
    Keys.onPressed: event=>{
        const owner=session.owner || root
        if (event.key===Qt.Key_Escape) session.cancel()
        else if (event.key>=Qt.Key_1 && event.key<=Qt.Key_3) owner.mode(event.key-Qt.Key_1)
        else if (event.key===Qt.Key_Return || event.key===Qt.Key_Enter) owner.finish(false)
        else if (event.key===Qt.Key_R) owner.finish(true)
        else return
        event.accepted=true
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        property point start
        property rect original
        property string operation: ""
        function hit(x,y) {
            if (!root.fixed || !root.valid) return ""
            const b=root.box, dx=x-b.x,dy=y-b.y
            if (dx < -9 || dy < -9 || dx>b.width+9 || dy>b.height+9) return ""
            const h=Math.abs(dx)<9?"l":Math.abs(dx-b.width)<9?"r":""
            const v=Math.abs(dy)<9?"t":Math.abs(dy-b.height)<9?"b":""
            return (h+v) || "move"
        }
        cursorShape: {
            const op=pressed?operation:hit(mouseX,mouseY)
            if (op==="move") return Qt.SizeAllCursor
            if (op.length===2) return op==="lt" || op==="rb"?Qt.SizeFDiagCursor:Qt.SizeBDiagCursor
            if (op==="l" || op==="r") return Qt.SizeHorCursor
            if (op==="t" || op==="b") return Qt.SizeVerCursor
            return Qt.CrossCursor
        }
        onPressed: mouse=>{
            root.activate()
            start=Qt.point(mouse.x,mouse.y)
            original=root.box
            operation=hit(mouse.x,mouse.y)
            if (operation) return
            if (session.mode===2) root.mode(2)
            else if (session.mode===1) { root.windowAt(mouse.x,mouse.y); root.fixed=root.valid }
            else { root.clearBox(); operation="draw" }
        }
        onPositionChanged: mouse=>{
            if (!pressed) {
                if (session.mode===1 && (!session.owner || !session.owner.fixed)) {
                    root.activate()
                    root.windowAt(mouse.x,mouse.y)
                }
                return
            }
            const b=original,x=mouse.x,y=mouse.y,op=operation
            if (!op) return
            if (op==="draw") root.bounds(start.x,start.y,x,y)
            else if (op==="move") {
                const a=Math.max(0,Math.min(width-b.width,b.x+x-start.x))
                const c=Math.max(0,Math.min(height-b.height,b.y+y-start.y))
                root.box=Qt.rect(Math.round(a),Math.round(c),b.width,b.height)
            } else root.bounds(op.includes("l")?x:b.x,op.includes("t")?y:b.y,
                               op.includes("r")?x:b.x+b.width,op.includes("b")?y:b.y+b.height)
        }
        onReleased: { root.fixed=root.valid; operation="" }
    }
    // Four non-overlapping strips in the output's local coordinates.
    component Shade: Rectangle { color: "#80000000" }
    Shade { width: root.width; height: root.box.y }
    Shade { y: root.box.y; width: root.box.x; height: root.box.height }
    Shade {
        x: root.box.x + root.box.width; y: root.box.y
        width: root.width - x; height: root.box.height
    }
    Shade { y: root.box.y + root.box.height; width: root.width; height: root.height - y }
    Rectangle {
        id: borderBox
        visible: root.valid
        x:root.box.x; y:root.box.y; width:root.box.width; height:root.box.height
        color:"transparent"; border.width:2; border.color:root.theme.accent
        Repeater {
            model:4
            Rectangle {
                required property int index
                x: Math.max(0,Math.min(root.width-width,root.box.x+(index%2)*root.box.width-width/2))-root.box.x
                y: Math.max(0,Math.min(root.height-height,root.box.y+Math.floor(index/2)*root.box.height-height/2))-root.box.y
                width:10; height:10; radius:3; color:root.theme.ink; border.color:root.theme.base
            }
        }
        Rectangle {
            width: label.implicitWidth+20; height:26; radius:6; color:root.theme.base
            x:Math.max(0,Math.min(root.width-width,root.box.x+(parent.width-width)/2))-root.box.x
            y:root.box.y+parent.height<root.height-128?parent.height+9:root.box.y>40?-35:12
            UiText { id:label; anchors.centerIn:parent; color:root.theme.ink; text:root.box.width+" × "+root.box.height }
        }
    }
    Rectangle {
        visible:!area.pressed
        anchors.horizontalCenter:parent.horizontalCenter
        anchors.bottom:parent.bottom
        anchors.bottomMargin:22
        width:buttons.width+20; height:64; radius:10
        color:Qt.alpha(root.theme.base,.96); border.color:root.theme.line
        Row {
            id: buttons
            anchors.centerIn:parent
            spacing:7
            Repeater {
                model:[["󰩭","Area · 1"],["","Window · 2"],["","Screen · 3"],["","Capture · Enter"],["","Record · R"],["","Cancel · Esc"]]
                Row {
                    id: action
                    required property int index
                    required property var modelData
                    spacing: 7
                    Rectangle {
                        visible: action.index===3 || action.index===5
                        anchors.verticalCenter:parent.verticalCenter
                        width:1; height:24; color:root.theme.line
                    }
                    Rectangle {
                        width:44; height:44; radius:7
                        readonly property bool chosen:action.index===session.mode
                        enabled:action.index<3 || action.index===5 || (root.mine && root.valid && root.fixed)
                        opacity:enabled?1:.42
                        color:chosen?root.theme.accent:button.containsMouse?root.theme.hover:root.theme.surface
                        ToolTip.visible:button.containsMouse
                        ToolTip.delay:450
                        ToolTip.text:action.modelData[1]
                        UiText {
                            anchors.centerIn:parent; icon:true; font.pixelSize:21
                            color:parent.chosen?root.theme.base:action.index===4 || (action.index===5 && button.containsMouse)?root.theme.red:root.theme.ink
                            text:action.modelData[0]
                        }
                        MouseArea {
                            id:button
                            anchors.fill:parent; hoverEnabled:true; cursorShape:Qt.PointingHandCursor
                            onClicked:action.index===5?session.cancel():action.index<3?root.mode(action.index):root.finish(action.index===4)
                        }
                    }
                }
            }
        }
    }
}
