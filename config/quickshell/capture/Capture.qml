import "../components"
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    id: controller
    property string token: ""
    property string state: "idle"
    property bool active: state === "opening" || state === "ready"
    property int mapped: 0
    property var snapshot: ({screens:[],windows:[]})
    property var owner: null
    property int mode: 0
    property string desk: Quickshell.env("HOME") + "/.local/bin/desk"
    function open(id,data) {
        if (active) return "busy"
        if (Number(id) <= Date.now()) return "expired"
        token = id
        snapshot = data
        owner = null
        mode = 0
        state = "opening"
        expiry.restart()
        return "opening"
    }
    function cancel(fallback=false) {
        if (!active) return
        expiry.stop()
        state = "cancelled"
        if (!fallback && snapshot.session) Quickshell.execDetached([desk,"discard",snapshot.session])
        snapshot = {screens:[],windows:[]}
    }
    function mappedChangedBy(delta) {
        mapped += delta
        if (mapped === snapshot.screens.length && state === "opening") {
            expiry.stop()
            Qt.callLater(() => { if (state==="opening" && mapped===snapshot.screens.length) state="ready" })
        }
    }
    Timer {
        id: expiry
        interval: Math.max(1,Number(controller.token)-Date.now())
        onTriggered: if (controller.state === "opening") controller.state = "failed"
    }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: overlay
            required property var modelData
            screen: modelData
            readonly property var frame: controller.snapshot.screens.find(m=>m.name===modelData.name)
            readonly property bool ready: backingWindowVisible && photo.status===Image.Ready
            onReadyChanged: controller.mappedChangedBy(ready?1:-1)
            visible: controller.active && !!frame && photo.status===Image.Ready
            onVisibleChanged: if (visible) {
                tools.clearBox()
                if (!controller.owner || modelData.name===controller.snapshot.focused) controller.owner=tools
                tools.forceActiveFocus()
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            anchors { top:true; bottom:true; left:true; right:true }
            Image {
                id: photo
                anchors.fill: parent
                cache: false
                asynchronous: true
                source: controller.active && overlay.frame ? overlay.frame.image : ""
            }
            Selection {
                id: tools
                anchors.fill: parent
                session: controller
                display: overlay.frame || {x:0,y:0}
            }
        }
    }
}
