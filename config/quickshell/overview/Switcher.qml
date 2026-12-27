import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../components"

PopupFrame {
    id: panel
    persistent: true
    instantOpen: true
    centered: true
    panelOpacity: .95
    property var windows: []
    property int current: 0
    property int selected: -1
    property int pending: 0
    property bool released: false
    property bool active: false
    property int generation: 0
    readonly property int tileWidth: Math.min(244, Math.floor((width*.85-28)/5))
    cardWidth: Math.min(5,windows.length)*tileWidth+28
    cardHeight: Math.round(tileWidth*.60)+84

    function step(delta) {
        if (!active) {
            generation++
            active = true
            released = false
            pending = delta
            selected = -1
            windows = []

            watchdog.restart()
            if (cached) acceptSnapshot(cached)
            else load()
            return
        }
        if (!windows.length) pending += delta
        else selected = (selected + delta + windows.length) % windows.length
    }
    function load() {
        if (reader.running) return
        reader.generation = generation
        reader.running = true
    }
    function acceptSnapshot(data) {
        if (!active) return
        current = data.current
        windows = data.windows
        if (!windows.length) { cancel(); return }
        const at = windows.findIndex(w => w.id === data.active)
        const start = at >= 0 ? at : pending > 0 ? -1 : 0
        selected = ((start + pending) % windows.length + windows.length) % windows.length
        if (released) commit()
        else reveal()
    }
    function reveal() {
        if (!active || !windows.length || shown) return
        toggle()
        Qt.callLater(() => strip.forceActiveFocus())
    }
    function commit() {
        if (!active) return
        released = true
        const window = windows[selected]
        if (!window) return
        cancel()
        // Release the layer surface before handing focus to the selected client.
        mapped = false
        Quickshell.execDetached([desk,"focus",window.id,String(current)])
    }
    function cancel() {
        active = false
        invalidate()

        watchdog.stop()
        if (shown) dismiss()
    }
    onShownChanged: if (!shown && active) cancel()
    property var cached: null
    Timer { id: warm; interval: 75; running: true; onTriggered: if (!panel.active) panel.load() }
    function invalidate() {
        cached=null
        if (!active) { generation++; warm.restart() }
    }
    Timer { id: watchdog; interval: 30000; onTriggered: panel.cancel() }
    Process {
        id: reader
        property int generation
        command: [panel.desk, "switch-data"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (reader.generation !== panel.generation) {
                    if (panel.active) Qt.callLater(panel.load)
                    else warm.restart()
                    return
                }
                if (!text.trim()) { if (panel.active) panel.cancel() }
                else {
                    const data=JSON.parse(text)
                    if (panel.active) panel.acceptSnapshot(data)
                    else panel.cached=data
                }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["activewindowv2","closewindow","openwindow","movewindowv2","changefloatingmode","fullscreen","workspacev2","focusedmon","windowtitlev2"].includes(event.name)) panel.invalidate()
            if (!panel.active) return
            if (event.name === "workspacev2") panel.cancel()
            if (event.name !== "closewindow") return
            const i = panel.windows.findIndex(w => w.id === "0x"+event.data)
            if (i < 0) return
            if (i === panel.selected) { panel.cancel(); return }
            if (i < panel.selected) panel.selected--
            panel.windows = panel.windows.filter((w,j) => j !== i)
        }
    }
    ListView {
        id: strip
        parent: panel.body
        anchors.fill: parent
        anchors.margins: 14
        orientation: ListView.Horizontal
        clip: true
        interactive: false
        model: panel.windows
        currentIndex: panel.selected
        highlightMoveDuration: 110
        highlightRangeMode: ListView.ApplyRange
        preferredHighlightBegin: 2*panel.tileWidth
        preferredHighlightEnd: 3*panel.tileWidth
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Alt && !event.isAutoRepeat) panel.commit()
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) panel.cancel()
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) panel.commit()
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) panel.step(-1)
            else if (event.key === Qt.Key_Right) panel.step(1)
            else if (event.key === Qt.Key_Tab) panel.step((event.modifiers & Qt.ShiftModifier) ? -1 : 1)
            else return
            event.accepted = true
        }
        delegate: Item {
            id: card
            required property var modelData
            required property int index
            width: panel.tileWidth
            height: strip.height
            readonly property bool chosen: panel.selected === index
            Rectangle {
                anchors.fill: parent
                anchors.margins: 6
                radius: 9
                color: card.chosen ? Qt.alpha(panel.theme.accent,.15) : hit.containsMouse ? panel.theme.hover : "transparent"
                border.color: card.chosen ? panel.theme.accent : "transparent"
                scale: card.chosen ? 1.03 : 1
                Behavior on scale { NumberAnimation { duration: 115 } }
                WindowPreview {
                    width: parent.width - 10
                    height: parent.height - 42
                    x: 5; y: 5
                    paletteData: panel.theme
                    client: card.modelData
                }
                UiText {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    width: parent.width-16
                    x: 8
                    horizontalAlignment: Text.AlignHCenter
                    font.weight: Font.DemiBold
                    color: card.chosen ? panel.theme.accent : panel.theme.ink
                    text: card.modelData.title || card.modelData.app
                }
            }
            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { panel.selected = card.index; panel.commit() }
            }
        }
    }
}
