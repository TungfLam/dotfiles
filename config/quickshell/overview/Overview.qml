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
            nextId: 5
        })
    property int selected: 0
    property var spaces: snapshot.workspaces.concat([snapshot.nextId])
    property var clients: snapshot.windows.filter(c => c.ws === selected)
    property var dragging: null
    property point pointer
    property int destination: 0
    property int lastDrop: 0
    property string message: ""

    function toggle() {
        if (shown) {
            enter(selected);
            return;
        }
        fadeOut.stop();
        hover.stop();
        message = "";
        selected = lastDrop = 0;
        shown = true;
        stage.forceActiveFocus();
        refresh();
    }
    function closeView() {
        fadeOut.start();
        shown = false;
        hover.stop();
        dragging = null;
        stage.meta = false;
    }
    function enter(n) {
        if (!shown || moving.running || dragging)
            return;
        if (n)
            Quickshell.execDetached([desk, "workspace", String(n)]);
        closeView();
    }
    function step(delta) {
        if (dragging || moving.running || !selected)
            return;
        hover.stop();
        selected = spaces[Math.max(0, Math.min(spaces.length - 1, spaces.indexOf(selected) + delta))];
    }
    function refresh() {
        if (!shown)
            return;
        if (reader.running || dragging || moving.running)
            update.restart();
        else
            reader.running = true;
    }
    function acceptSnapshot(data) {
        // The source can disappear from Hyprland when its last client moves.
        if (selected > 0 && !data.workspaces.includes(selected) && selected !== data.nextId)
            data.workspaces = data.workspaces.concat([selected]).sort((a,b) => a-b);
        snapshot = data;
        if (!spaces.includes(selected))
            selected = data.current;
    }
    function dragTo(client, pos) {
        hover.stop();
        dragging = client;
        pointer = pos;
        destination = 0;
        for (let i = 0; i < thumbs.count; i++) {
            const item = thumbs.itemAt(i);
            const p = item.mapFromItem(stage, pos.x, pos.y);
            if (item.contains(p)) {
                destination = item.modelData;
                break;
            }
        }
    }
    function drop() {
        if (destination && (destination !== dragging.ws || dragging.hidden)) {
            lastDrop = destination;
            moving.command = [desk, "move-to", dragging.id, String(destination)];
            moving.running = true;
        }
        hover.stop();
        dragging = null;
    }
    Timer {
        id: fadeOut
        interval: 155
        onTriggered: panel.snapshot = ({
                current: 1,
                workspaces: [],
                windows: [],
                monitors: [],
                nextId: 5
            })
    }
    Timer {
        id: update
        interval: 100
        onTriggered: panel.refresh()
    }
    Timer {
        id: hover
        interval: 105
        property int number
        onTriggered: if (panel.shown && !panel.dragging && !moving.running)
            panel.selected = number
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (panel.shown && ["openwindow", "closewindow", "movewindowv2", "destroyworkspacev2", "createworkspacev2"].includes(event.name))
                update.restart();
        }
    }
    Process {
        id: reader
        command: [panel.desk, "overview-data"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!panel.shown)
                    return;
                if (panel.dragging || moving.running) {
                    update.restart();
                    return;
                }
                if (text.trim())
                    panel.acceptSnapshot(JSON.parse(text));
                else
                    panel.message = "Overview unavailable";
            }
        }
    }
    Process {
        id: moving
        onExited: (code, status) => {
            panel.message = code === 0 ? "" : "Could not move window";
            panel.refresh();
        }
    }

    Rectangle {
        id: stage
        anchors.fill: parent
        color: Qt.alpha(ThemeReader.theme.base,.94)
        opacity: panel.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 145
            }
        }
        property bool meta: false
        function superKey(k) {
            return k === Qt.Key_Meta || k === Qt.Key_Super_L || k === Qt.Key_Super_R;
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_S && (event.modifiers & Qt.MetaModifier) && (event.modifiers & Qt.ShiftModifier)) {
                event.accepted = true;
                if (!event.isAutoRepeat) Quickshell.execDetached([panel.desk, "capture"]);
                return;
            }
            if (event.isAutoRepeat && superKey(event.key))
                return;
            meta = superKey(event.key);
            if (event.key===Qt.Key_V && (event.modifiers & Qt.MetaModifier)) {
                event.accepted=true
                if (!event.isAutoRepeat) panel.clipboardRequested()
                return
            }
            if (event.key === Qt.Key_Escape)
                panel.closeView();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                panel.enter(panel.selected);
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                panel.step(-1);
            else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down)
                panel.step(1);
        }
        Keys.onReleased: event => {
            if (meta && !event.isAutoRepeat && superKey(event.key))
                panel.enter(panel.selected);
        }
        MouseArea {
            anchors.fill: parent
            onClicked: panel.closeView()
            onWheel: wheel => panel.step((wheel.angleDelta.y || wheel.angleDelta.x) > 0 ? -1 : 1)
        }
        Row {
            id: strip
            anchors.horizontalCenter: parent.horizontalCenter
            y: stage.height * .055
            spacing: Math.min(14, stage.width * .1 / panel.spaces.length)
            property real thumbWidth: Math.min(212, stage.width * .145, stage.width * .84 / panel.spaces.length)
            Repeater {
                id: thumbs
                model: panel.spaces
                Rectangle {
                    id: ws
                    required property int modelData
                    property bool active: modelData === (panel.dragging ? panel.destination : panel.selected)
                    width: strip.thumbWidth
                    height: width * stage.height / Math.max(1, stage.width)
                    radius: 9
                    color: active ? Qt.tint(ThemeReader.theme.surface, Qt.alpha(ThemeReader.theme.accent,.25)) : ThemeReader.theme.surface
                    border.width: active ? 2 : 1
                    border.color: active ? ThemeReader.theme.accent : ThemeReader.theme.line
                    Behavior on color {
                        ColorAnimation {
                            duration: 120
                        }
                    }
                    Item {
                        anchors.fill: parent
                        anchors.margins: 6
                        clip: true
                        Repeater {
                            model: panel.snapshot.windows.filter(c => c.ws === ws.modelData)
                            WindowPreview {
                                paletteData: ThemeReader.theme
                                required property var modelData
                                client: modelData
                                miniature: true
                                property var mon: panel.snapshot.monitors.find(m => m.id === client.monitor) || {
                                    x: 0,
                                    y: 0,
                                    width: stage.width,
                                    height: stage.height,
                                    scale: 1
                                }
                                property real factor: parent.width * mon.scale / Math.max(1, mon.width)
                                x: (client.at[0] - mon.x) * factor
                                y: (client.at[1] - mon.y) * factor
                                width: Math.max(6, client.size[0] * factor)
                                height: Math.max(6, client.size[1] * factor)
                                opacity: client.hidden ? .45 : 1
                            }
                        }
                    }
                    UiText {
                        anchors.centerIn: parent
                        color: ThemeReader.theme.ink
                        font.pixelSize: 25
                        visible: ws.modelData === panel.snapshot.nextId
                        text: "+"
                    }
                    Rectangle {
                        visible: ws.modelData !== panel.snapshot.nextId
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 8
                        width: activeDot ? 25 : 7
                        height: 7
                        radius: 4
                        property bool activeDot: ws.modelData === panel.snapshot.current
                        color: ws.active ? ThemeReader.theme.accent : activeDot ? ThemeReader.theme.ink : ThemeReader.theme.line
                        Behavior on width {
                            NumberAnimation {
                                duration: 120
                            }
                        }
                    }
                    UiText {
                        visible: ws.modelData !== panel.snapshot.nextId
                        x: 9
                        y: 6
                        text: ws.modelData
                        color: ThemeReader.theme.ink
                        style: Text.Outline
                        styleColor: "#171724"
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            if (panel.dragging || panel.lastDrop === ws.modelData) return;
                            panel.lastDrop = 0;
                            hover.number = ws.modelData;
                            hover.restart();
                        }
                        onExited: {
                            if (panel.lastDrop === ws.modelData) panel.lastDrop = 0;
                            if (hover.number === ws.modelData) hover.stop();
                        }
                        onClicked: panel.enter(ws.modelData)
                    }
                }
            }
        }
        Item {
            id: grid
            property real widest: Math.max(1, ...panel.clients.map(c => Math.min(2.6, c.size[0] / Math.max(1, c.size[1]))))
            width: Math.min(stage.width * .9, columns * ((cellH - 56) * widest + 48))
            anchors.horizontalCenter: parent.horizontalCenter
            y: strip.y + strip.height + stage.height * .065
            height: stage.height * .95 - y
            property int count: panel.clients.length
            property int columns: Math.max(1, Math.ceil(Math.sqrt(count)))
            property int rows: Math.max(1, Math.ceil(count / columns))
            property real cellW: width / columns
            property real cellH: height / rows
            scale: panel.shown ? 1 : .96
            Behavior on scale {
                NumberAnimation {
                    duration: 170
                    easing.type: Easing.OutCubic
                }
            }
            Repeater {
                model: panel.clients
                Item {
                    id: slot
                    required property int index
                    required property var modelData
                    property int rowIndex: Math.floor(index / grid.columns)
                    property int inRow: Math.min(grid.columns, grid.count - rowIndex * grid.columns)
                    property real ratio: Math.max(.4, Math.min(2.6, modelData.size[0] / Math.max(1, modelData.size[1])))
                    width: grid.cellW
                    height: grid.cellH
                    x: (index % grid.columns + (grid.columns - inRow) / 2) * width
                    y: rowIndex * height
                    opacity: panel.dragging && panel.dragging.id === modelData.id ? .3 : 1
                    NumberAnimation on scale {
                        from: .955
                        to: 1
                        duration: 170
                        easing.type: Easing.OutCubic
                    }
                    WindowPreview {
                        paletteData: ThemeReader.theme
                        id: card
                        client: slot.modelData
                        anchors.centerIn: parent
                        width: Math.max(20, Math.min(slot.width - 32, (slot.height - 56) * slot.ratio))
                        height: width / slot.ratio
                        hovered: cardHover.hovered && !panel.dragging
                        HoverHandler {
                            id: cardHover
                        }
                        MouseArea {
                            id: hit
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            property point start
                            function pointAt(mouse) {
                                return mapToItem(stage, mouse.x, mouse.y);
                            }
                            onPressed: mouse => {
                                start = pointAt(mouse);
                                mouse.accepted = !moving.running;
                            }
                            onPositionChanged: mouse => {
                                if (!pressed)
                                    return;
                                const p = pointAt(mouse);
                                if (panel.dragging || Math.hypot(p.x - start.x, p.y - start.y) > 8)
                                    panel.dragTo(card.client, p);
                            }
                            onCanceled: panel.dragging = null
                            onReleased: mouse => {
                                if (panel.dragging) {
                                    panel.dragTo(card.client, pointAt(mouse));
                                    panel.drop();
                                } else if (containsMouse) {
                                    Quickshell.execDetached([panel.desk, "focus", card.client.id]);
                                    panel.closeView();
                                }
                            }
                        }
                        Rectangle {
                            width: 32
                            height: 32
                            radius: 8
                            x: parent.width - 42
                            y: 10
                            visible: card.hovered && !!card.surface
                            color: closeHit.containsMouse ? ThemeReader.theme.red : Qt.alpha(ThemeReader.theme.surface,.94)
                            UiText {
                                anchors.centerIn: parent
                                text: "×"
                                font.pixelSize: 21
                                color: "white"
                            }
                            MouseArea {
                                id: closeHit
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: card.surface.close()
                            }
                        }
                        UiText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height + 4
                            height: 24
                            width: slot.width - 24
                            horizontalAlignment: Text.AlignHCenter
                            text: card.client.title
                            opacity: card.hovered ? 1 : 0
                            color: ThemeReader.theme.ink
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 90
                                }
                            }
                        }
                    }
                }
            }
            UiText {
                anchors.centerIn: parent
                color: ThemeReader.theme.muted
                visible: !!panel.message || (!!panel.selected && !grid.count)
                text: panel.message || "Empty workspace"
            }
        }
        Loader {
            active: !!panel.dragging
            x: panel.pointer.x - width / 2
            y: panel.pointer.y - height / 2
            sourceComponent: WindowPreview {
                paletteData: ThemeReader.theme
                client: panel.dragging || {
                    id: "",
                    app: ""
                }
                width: 185
                height: 110
                hovered: true
            }
        }
    }
}
