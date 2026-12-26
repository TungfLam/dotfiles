import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../overview"
import "../components"
import "Layout.js" as Layout

PanelWindow {
    id: panel
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    color: "transparent"
    visible: active && !!source && !released
    property string desk: Quickshell.env("HOME") + "/.local/bin/desk"
    property bool active: false
    property bool released: false
    property int generation: 0
    property point start
    property point pointer
    property var monitor: ({x:0,y:0})
    property var tiles: []
    property var boxes: []
    property var source: null
    property string target: ""
    property string side: ""
    property var plan: null
    function begin(x,y) {
        cancel()
        active = true
        released = false
        generation++
        start = pointer = Qt.point(x,y)
        load()
        timeout.restart()
    }
    function load() {
        if (!active || reader.running) return
        reader.generation = generation
        reader.running = true
    }
    function acceptSnapshot(data) {
        if (!active) return
        const clients = data.windows.filter(w=>w.ws === data.current && !w.hidden && !w.fullscreen && !w.floating)
        const window = clients.find(w=>Layout.contains(Layout.box(w),start.x,start.y))
        if (!window) { cancel(); return }
        const display = data.monitors.find(m=>m.id===window.monitor)
        if (!display) { cancel(); return }
        monitor = display
        screen = Quickshell.screens.find(s=>s.name===monitor.name) || screen
        tiles = clients.filter(w=>w.monitor===window.monitor)
        boxes = tiles.map(w=>Object.assign({id:w.id},Layout.box(w)))
        source = window
        updatePoint(pointer.x,pointer.y)
        if (released) finish()
    }
    function updatePoint(x,y) {
        if (!active) return
        pointer = Qt.point(x,y)
        if (!source) return
        const box = boxes.find(b=>b.id !== source.id && Layout.contains(b,x,y))
        if (!box) { target = side = ""; plan = null; return }
        const next = Layout.zone(box,x,y,box.id === target ? side : "")
        if (target === box.id && side === next) return
        target = box.id
        side = next
        plan = Layout.plan(boxes,source.id,target,side)
    }
    function finish() {
        if (!active) return
        released = true
        if (!source) return
        if (target && plan) Quickshell.execDetached([desk,"drop",source.id,target,plan.zone])
        cancel()
    }
    function cancel() {
        active = false
        target = side = ""
        source = plan = null
        tiles = boxes = []
        timeout.stop()
    }
    Timer { id: timeout; interval: 62000; onTriggered: panel.cancel() }
    Process {
        id: reader
        property int generation
        command: [panel.desk,"overview-data"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!panel.active) return
                if (reader.generation !== panel.generation) Qt.callLater(panel.load)
                else if (!text.trim()) panel.cancel()
                else panel.acceptSnapshot(JSON.parse(text))
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(ThemeReader.theme.base,.83)
        Repeater {
            model: panel.tiles
            WindowPreview {
                required property var modelData
                readonly property var box: panel.plan ? panel.plan.boxes[modelData.id] : Layout.box(modelData)
                x: box.x - panel.monitor.x
                y: box.y - panel.monitor.y
                width: box.w
                height: box.h
                client: modelData
                paletteData: ThemeReader.theme
                hovered: !!panel.source && panel.source.id === modelData.id
                opacity: hovered && !panel.target ? .42 : 1
                border.width: hovered ? 3 : 1
                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
                Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
                Behavior on width { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
                Behavior on height { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
            }
        }
        Rectangle {
            x: panel.pointer.x - panel.monitor.x + 16
            y: panel.pointer.y - panel.monitor.y + 16
            width: 42; height: 38; radius: 8
            color: ThemeReader.theme.accent
            UiText {
                anchors.centerIn: parent
                icon: true
                text: panel.plan ? ({left:"",right:"",top:"",bottom:"",swap:""})[panel.plan.zone] : ""
                color: ThemeReader.theme.base
            }
        }
    }
}
