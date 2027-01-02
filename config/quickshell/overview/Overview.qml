import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../components"

PanelWindow {
    id: panel
    signal clipboardRequested()
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: shown || fadeOut.running
    property bool shown: false
    property string desk: Quickshell.env("HOME") + "/.local/bin/desk"
    property var snapshot: ({
            current: 1,
            workspaces: [],
            windows: [],
            monitors: [],
            nextId: 10
        })
    property int selected: 0
    readonly property var stageItem: stage
    readonly property bool busy: moving.running
    readonly property int columns: grid.columns
    readonly property var clients: snapshot.windows.filter(c => c.ws===selected)
    readonly property var spaces: snapshot.workspaces.concat([snapshot.nextId])
    readonly property string wallpaper: snapshot.wallpaper || ""
    property var caption: null
    property var pressedClient: null
    property var dragging: null
    property point pointer
    property int destination: 0
    property int generation: 0
    property string message: ""
    property real scroll: 0

    function iconFor(client) {
        return Quickshell.iconPath(client.app, true) || Quickshell.iconPath(client.app.toLowerCase(), true)
    }
    function geometry(client,w,h) {
        const m = snapshot.monitors.find(m=>m.id===client.monitor)
        const rotated = m && m.transform%2
        const mw = m ? (rotated ? m.height : m.width)/(m.scale||1) : stage.width
        const mh = m ? (rotated ? m.width : m.height)/(m.scale||1) : stage.height
        const scale = Math.min(w/Math.max(1,mw),h/Math.max(1,mh))
        const width = Math.max(6,Math.round(client.size[0]*scale))
        const height = Math.max(6,Math.round(client.size[1]*scale))
        const x = (w-mw*scale)/2 + (client.at[0]-(m ? m.x : 0))*scale
        const y = (h-mh*scale)/2 + (client.at[1]-(m ? m.y : 0))*scale
        return Qt.rect(Math.round(x),Math.round(y),width,height)
    }
    function toggle() {
        if (shown) { enter(selected); return }
        screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
        generation++
        fadeOut.stop()
        message = ""
        selected = scroll = 0
        snapshot = {current:0,workspaces:[],windows:[],monitors:[],nextId:1}
        shown = true
        stage.forceActiveFocus()
        refresh()
    }
    function cancelDrag() {
        pressedClient = dragging = null
        destination = 0
    }
    function closeView() {
        if (!shown) return
        shown = false
        hover.stop()
        update.stop()
        caption = null
        cancelDrag()
        stage.meta = false
        fadeOut.start()
    }
    function enter(n) {
        if (!shown || busy || pressedClient || dragging) return
        if (n) Quickshell.execDetached([desk,"workspace",String(n)])
        closeView()
    }
    function focusClient(client) {
        if (!shown || busy) return
        Quickshell.execDetached([desk,"focus",client.id])
        closeView()
    }
    function choose(n) {
        if (!shown || busy || pressedClient || dragging || !spaces.includes(n)) return
        hover.stop()
        caption = null
        selected = n
    }
    function step(delta) {
        if (!selected) return
        choose(spaces[Math.max(0,Math.min(spaces.length-1,spaces.indexOf(selected)+delta))])
    }
    function navigate(dx,dy) {
        const i=spaces.indexOf(selected), count=snapshot.workspaces.length
        if (i<0) return
        if (i===count) {
            if (dy<0 || dx<0) choose(spaces[count-1])
        } else if (dy) {
            const row=Math.floor(i/columns), next=row+dy
            if (next<0) return
            if (next*columns>=count) { choose(snapshot.nextId); return }
            // The last row is centered. Pick the nearest tile, even if the row is short.
            const from=Math.min(columns,count-row*columns)
            const to=Math.min(columns,count-next*columns)
            const col=Math.round(i%columns+(to-from)/2)
            choose(spaces[next*columns+Math.max(0,Math.min(to-1,col))])
        } else if (i%columns+dx>=0 && i%columns+dx<columns && i+dx<count) step(dx)
    }
    function pointAtWorkspace(n) {
        if (!shown || !selected || opening.running || busy || pressedClient || dragging) return
        if (hover.running && hover.number===n) return
        hover.number=n
        hover.restart()
    }
    function leaveWorkspace(n) {
        if (hover.number===n) hover.stop()
    }
    function refresh() {
        if (!shown) return
        if (reader.running || pressedClient || dragging || busy) update.restart()
        else {
            reader.generation=generation
            reader.running=true
        }
    }
    function acceptSnapshot(data) {
        const first = !selected
        hover.stop()
        caption = null
        snapshot=data
        if (first || !spaces.includes(selected)) selected=data.current
        if (first) grid.zoomFrom(data.current)
    }
    function targetAt(i) {
        return i===thumbs.count ? add : thumbs.itemAt(i)
    }
    function dragTo(client,pos) {
        hover.stop()
        dragging=client
        pointer=pos
        destination=0
        for (let i=0; i<=thumbs.count; ++i) {
            const item=targetAt(i)
            if (item && item.contains(item.mapFromItem(stage,pos.x,pos.y))) {
                destination=spaces[i]
                break
            }
        }
    }
    function drop() {
        if (dragging && destination && (destination!==dragging.ws || dragging.hidden)) {
            moving.target=destination
            moving.generation=generation
            moving.command=[desk,"move-to",dragging.id,String(destination)]
            moving.running=true
        }
        cancelDrag()
    }
    function moved(code) {
        if (moving.generation!==generation || !shown) return
        if (!code) selected=moving.target
        message=code ? "Could not move window" : ""
        update.restart()
    }
    Timer {
        id: fadeOut
        interval: 150
        onTriggered: panel.snapshot={current:0,workspaces:[],windows:[],monitors:[],nextId:1}
    }
    Timer { id: update; interval: 85; onTriggered: panel.refresh() }
    Timer {
        id: hover
        interval: 90
        property int number
        onTriggered: if (panel.shown && !panel.pressedClient && !panel.dragging && !panel.busy)
            panel.selected=number
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (panel.shown && ["openwindow","closewindow","movewindowv2","destroyworkspacev2",
                    "createworkspacev2","monitoradded","monitorremoved","workspacev2","fullscreen",
                    "changefloatingmode"].includes(event.name))
                update.restart()
        }
    }
    Process {
        id: reader
        property int generation
        command: [panel.desk,"overview-data"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!panel.shown || reader.generation!==panel.generation) return
                if (panel.pressedClient || panel.dragging || panel.busy) { update.restart(); return }
                try { panel.acceptSnapshot(JSON.parse(text)) }
                catch (error) { panel.message="Overview unavailable" }
            }
        }
    }
    Process {
        id: moving
        property int generation
        property int target
        onExited: (code,status) => panel.moved(code)
    }

    Rectangle {
        id: stage
        anchors.fill: parent
        color: "#000000"
        opacity: panel.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        property bool meta: false
        function superKey(k) { return k===Qt.Key_Meta || k===Qt.Key_Super_L || k===Qt.Key_Super_R }
        Keys.onPressed: event => {
            if (event.isAutoRepeat && superKey(event.key)) return
            meta=superKey(event.key)
            const k=event.key
            if (k===Qt.Key_S && (event.modifiers & Qt.MetaModifier) && (event.modifiers & Qt.ShiftModifier)) {
                if (!event.isAutoRepeat) Quickshell.execDetached([panel.desk,"capture"])
            } else if (k===Qt.Key_V && (event.modifiers & Qt.MetaModifier)) {
                if (!event.isAutoRepeat) panel.clipboardRequested()
            } else if (k===Qt.Key_Escape) {
                if (panel.pressedClient || panel.dragging) panel.cancelDrag()
                else panel.closeView()
            } else if (k===Qt.Key_Return || k===Qt.Key_Enter) panel.enter(panel.selected)
            else if (k===Qt.Key_Left) panel.navigate(-1,0)
            else if (k===Qt.Key_Right) panel.navigate(1,0)
            else if (k===Qt.Key_Up) panel.navigate(0,-1)
            else if (k===Qt.Key_Down) panel.navigate(0,1)
            else if (k>=Qt.Key_0 && k<=Qt.Key_9 && !event.modifiers) panel.enter(k-Qt.Key_0 || 10)
            else return
            event.accepted=true
        }
        Keys.onReleased: event => {
            if (meta && !event.isAutoRepeat && superKey(event.key)) panel.enter(panel.selected)
        }
        MouseArea {
            anchors.fill: parent
            onClicked: panel.closeView()
            onWheel: wheel => {
                const pixels=wheel.pixelDelta.y || wheel.pixelDelta.x
                panel.scroll+=pixels ? pixels/65 : (wheel.angleDelta.y || wheel.angleDelta.x)/120
                if (Math.abs(panel.scroll)>=1) {
                    panel.step(panel.scroll>0 ? -1 : 1)
                    panel.scroll=0
                }
                resetWheel.restart()
            }
            Timer { id: resetWheel; interval: 180; onTriggered: panel.scroll=0 }
        }
        Item {
            id: grid
            readonly property int count: panel.snapshot.workspaces.length
            readonly property int columns: Math.max(1,Math.ceil(Math.sqrt(count)))
            readonly property int rows: Math.max(1,Math.ceil(count/columns))
            readonly property int gap: Math.round(Math.min(24,stage.height*.022))
            readonly property real aspect: Math.max(.5,Math.min(2.2,stage.width/Math.max(stage.height,1)))
            readonly property real cellW: Math.max(1,Math.floor(Math.min((stage.width*.92-gap*(columns-1))/columns,
                ((stage.height-100-gap*(rows-1))/rows-33)*aspect)))
            readonly property real cellH: Math.round(cellW/aspect)+33
            width: columns*(cellW+gap)-gap
            height: rows*(cellH+gap)-gap
            anchors.centerIn: parent
            property real progress: 1
            property point offset
            property real initialScale: 1
            function zoomFrom(number) {
                const tile=thumbs.itemAt(panel.snapshot.workspaces.indexOf(number))
                if (!tile || tile.width<=0) return
                initialScale=stage.width/tile.width
                offset=Qt.point(width/2-tile.x-tile.width/2,height/2-tile.y-tile.height/2)
                opening.restart()
            }
            scale: 1+(initialScale-1)*(1-progress)
            anchors.horizontalCenterOffset: offset.x*initialScale*(1-progress)
            anchors.verticalCenterOffset: offset.y*initialScale*(1-progress)-22*progress
            NumberAnimation {
                id: opening; target: grid; property: "progress"
                from: 0; to: 1; duration: 280; easing.type: Easing.OutCubic
            }
            Repeater {
                id: thumbs
                model: panel.snapshot.workspaces
                ExpoTile {
                    required property int index
                    required property int modelData
                    expo: panel
                    number: modelData
                    width: grid.cellW; height: grid.cellH
                    readonly property int line: Math.floor(index/grid.columns)
                    readonly property int inLine: Math.min(grid.columns,grid.count-line*grid.columns)
                    x: (index%grid.columns + (grid.columns-inLine)/2)*(width+grid.gap)
                    y: line*(height+grid.gap)
                }
            }
        }
        Rectangle {
            id: add
            visible: !!panel.selected
            anchors.horizontalCenter: parent.horizontalCenter
            y: grid.y+grid.height+16
            width: 88; height: 36; radius: 10
            readonly property bool landing: !!panel.dragging && panel.destination===panel.snapshot.nextId
            readonly property bool selected: panel.selected===panel.snapshot.nextId
            color: landing ? ThemeReader.theme.green : selected ? ThemeReader.theme.accent : ThemeReader.theme.surface
            border.color: landing ? ThemeReader.theme.green : selected ? ThemeReader.theme.accent : ThemeReader.theme.line
            UiText {
                anchors.centerIn: parent
                text: "+   "+String(panel.snapshot.nextId).padStart(2,"0")
                font.bold: true
                color: add.selected || add.landing ? ThemeReader.theme.base : ThemeReader.theme.ink
            }
            MouseArea {
                anchors.fill:parent; hoverEnabled:true; cursorShape:Qt.PointingHandCursor
                onEntered: panel.pointAtWorkspace(panel.snapshot.nextId)
                onExited: panel.leaveWorkspace(panel.snapshot.nextId)
                onClicked: panel.enter(panel.snapshot.nextId)
            }
        }
        UiText {
            anchors.verticalCenter: add.verticalCenter
            anchors.left: add.right; anchors.leftMargin: 16
            width: Math.max(0,stage.width-x-25)
            text: panel.message || (panel.caption && !panel.dragging ? panel.caption.title : "")
            color: panel.message ? ThemeReader.theme.red : ThemeReader.theme.ink
        }
        Loader {
            active: !!panel.dragging
            x: panel.pointer.x-width/2
            y: panel.pointer.y-height/2
            sourceComponent: WindowPreview {
                paletteData: ThemeReader.theme
                client: panel.dragging || {id:"",app:""}
                width: 175; height: 108; hovered: true
            }
        }
    }
}
