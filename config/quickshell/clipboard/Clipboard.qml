import QtQuick
import "../components"
import QtQuick.Controls
import Quickshell
import Quickshell.Io

PopupFrame {
    id: popup
    persistent: true
    property bool initial: false
    property int generation: 0
    onShownChanged: {
        generation++;
        initial = shown;
        thumbs.clear();
        entries = [];
        confirmKey = "";
        message = "";
        search.clear();
        category = 0;
        if (shown) {
            Qt.callLater(() => {
                if (shown)
                    search.forceActiveFocus();
            });
            reload.restart();
        }
    }
    Timer {
        id: reload
        interval: 15
        onTriggered: {
            if (!popup.shown)
                return;
            if (reader.running || action.running) {
                restart();
                return;
            }
            reader.command = [popup.desk, "clip", popup.initial ? "open" : "list"];
            reader.generation = popup.generation;
            reader.running = true;
        }
    }
    centered: true
    cardWidth: 640
    cardHeight: Math.min(Math.floor(height * 0.65), (message ? 168 : 144) + Math.max(1, filtered.length) * 66)
    property var entries: []
    property int category: 0
    property string confirmKey: ""
    property string message: ""
    property var filtered: {
        const query = search.text.trim().toLocaleLowerCase();
        return entries.filter(e => (!category || (category === 2) === (e.kind === "image")) && (e.title + " " + e.detail).toLocaleLowerCase().includes(query));
    }
    property var thumbs: new Map()
    ListModel { id: rows }
    function reconcile() {
        const index = list.currentIndex
        const selected = index >= 0 && index < rows.count ? rows.get(index).uid : ""
        const top = list.contentY
        const ids = filtered.map(v=>v.origin || v.key)
        const wanted = new Set(ids)
        for (let i=rows.count-1;i>=0;--i)
            if (!wanted.has(rows.get(i).uid)) rows.remove(i)
        filtered.forEach((item,i)=>{
            const uid = ids[i]
            if (i >= rows.count || rows.get(i).uid !== uid) {
                let j=i+1
                while (j<rows.count && rows.get(j).uid !== uid) ++j
                if (j<rows.count) rows.move(j,i,1)
                else rows.insert(i,{uid:uid,record:item})
            }
            if (rows.get(i).record.key !== item.key) rows.setProperty(i,"record",item)
        })
        const active = initial ? filtered.findIndex(item=>item.current) : -1
        if (active>=0) {
            list.currentIndex=active
            list.positionViewAtIndex(active,ListView.Contain)
            return
        }
        const next=ids.indexOf(selected)
        list.currentIndex=next>=0?next:Math.min(Math.max(index,0),rows.count-1)
        list.contentY=Math.max(0,Math.min(top,rows.count*66-list.height))
    }
    function act(op, key) {
        if (action.running || reader.running || !key)
            return;
        if (op === "clear" && confirmKey !== "all") {
            confirmKey = "all"
            resetConfirm.restart()
            return
        }
        if (op === "delete" && key.startsWith("p") && confirmKey !== key) {
            confirmKey = key;
            message = "Delete pin and matching history? Press delete again.";
            resetConfirm.restart();
            return;
        }
        confirmKey = "";
        message = "";
        action.generation = generation;
        action.command = op==="clear" ? [desk,"clip","clear"] : [desk, "clip", op, key];
        action.running = true;
    }
    Timer {
        id: resetConfirm
        interval: 4000
        onTriggered: {
            popup.confirmKey = "";
            popup.message = "";
        }
    }
    function pick(op) {
        if (list.currentIndex >= 0 && filtered[list.currentIndex])
            act(op, filtered[list.currentIndex].key);
    }
    onFilteredChanged: if (list && rows) reconcile()
    Process {
        id: reader

        property int generation: -1
        stdout: StdioCollector {
            onStreamFinished: {
                if (!popup.shown || reader.generation !== popup.generation)
                    return;
                const response = JSON.parse(text || "{}");
                if (response.ok) {
                    popup.entries = response.result;
                    popup.initial = false;
                } else
                    popup.message = "History unavailable";
            }
        }
    }
    Process {
        id: action
        property int generation: -1
        stdout: StdioCollector {
            onStreamFinished: {
                if (action.generation !== popup.generation)
                    return;
                if (!JSON.parse(text || "{}").ok) {
                    popup.message = "Item unavailable";
                } else if (action.command[2] === "copy")
                    popup.dismiss();
                else
                    reload.restart();
            }
        }
    }
    Item {
        parent: popup.body
        anchors.fill: parent
        anchors.margins: 20
        Rectangle {
            y: 0
            width: parent.width
            height: 44
            radius: 8
            color: popup.theme.surface
            border.color: popup.theme.line
            UiText {
                x: 15
                height: parent.height
                icon: true
                text: ""
                color: popup.theme.accent
            }
            TextField {
                id: search
                x: 40
                width: parent.width - 52
                height: parent.height
                font.family: "Inter"
                font.pixelSize: 15
                color: popup.theme.ink
                placeholderTextColor: popup.theme.muted
                background: null
                placeholderText: "Search…"

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_S && (event.modifiers & Qt.MetaModifier) && (event.modifiers & Qt.ShiftModifier)) {
                        event.accepted = true;
                        if (!event.isAutoRepeat) Quickshell.execDetached([popup.desk, "capture"]);
                        return;
                    }
                    if (event.key === Qt.Key_V && (event.modifiers & Qt.MetaModifier)) {
                        if (!event.isAutoRepeat)
                            popup.dismiss();
                    } else if (event.key === Qt.Key_Escape)
                        popup.dismiss();
                    else if (event.key === Qt.Key_Up)
                        list.decrementCurrentIndex();
                    else if (event.key === Qt.Key_Down)
                        list.incrementCurrentIndex();
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        popup.pick("copy");
                    else if (event.key === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier))
                        popup.pick("delete");
                    else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_3)
                        popup.category = event.key - Qt.Key_1;
                    else
                        return;
                    event.accepted = true;
                }
            }
        }
        Row {
            y: 56
            spacing: 7
            Repeater {
                model: ["All", "Text", "Images"]
                UiButton {
                    required property int index
                    required property string modelData
                    width: 90
                    height: 32
                    tones: popup.theme
                    label: modelData
                    selected: index === popup.category
                    tint: selected ? tones.accent : tones.muted
                    onChosen: {
                        popup.category = index;
                        search.forceActiveFocus();
                    }
                }
            }
        }
        UiButton {
            anchors.right: parent.right
            y: 56
            width: popup.confirmKey==="all" ? 140 : 34
            height: 32
            tones: popup.theme
            tint: Qt.tint(tones.red,"#34ff2030")
            glyph: ""
            label: popup.confirmKey==="all" ? "Clear history?" : ""
            onChosen: popup.act("clear","all")
        }
        ListView {
            id: list
            y: 100
            width: parent.width
            height: Math.max(0, parent.height - y - (popup.message ? 24 : 0))
            clip: true
            spacing: 4
            cacheBuffer: 160
            model: rows
            move: Transition { NumberAnimation { properties:"y"; duration:180; easing.type:Easing.OutCubic } }
            displaced: Transition { NumberAnimation { properties:"y"; duration:160; easing.type:Easing.OutCubic } }
            remove: Transition { NumberAnimation { properties:"opacity,height"; to:0; duration:140 } }
            ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle {
                id: entry
                required property var record
                required property string uid
                property var modelData: record
                required property int index
                property bool chosen: ListView.isCurrentItem
                width: list.width - 8
                height: 62
                radius: 8
                color: chosen ? Qt.alpha(popup.theme.accent, 0.11) : selectHit.containsMouse ? popup.theme.hover : popup.theme.surface
                border.color: chosen ? popup.theme.accent : "transparent"
                UiButton {
                    x: 6
                    y: 13
                    tones: popup.theme
                    selected: entry.modelData.pinned
                    tint: selected ? tones.gold : tones.muted
                    glyph: selected ? "󰐃" : "󰐄"
                    onChosen: popup.act(entry.modelData.pinned ? "unpin" : "pin", entry.modelData.key)
                }
                Image {
                    id: preview
                    x: 50
                    y: 9
                    width: 66
                    height: 44
                    fillMode: Image.PreserveAspectFit
                    cache: false
                }
                property int inset: modelData.kind === "image" ? 126 : 54
                Rectangle {
                    visible: entry.modelData.pinned && !(popup.filtered[entry.index + 1] || {}).pinned
                    y: parent.height + 1
                    width: parent.width
                    height: 1
                    color: popup.theme.line
                }
                Process {
                    command: [popup.desk, "clip", "thumb", entry.modelData.key]
                    property int requestGeneration: popup.generation
                    Component.onCompleted: {
                        requestGeneration = popup.generation
                        if (entry.modelData.kind !== "image") return
                        if (popup.thumbs.has(entry.uid)) preview.source=popup.thumbs.get(entry.uid)
                        else running=true
                    }
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const response = JSON.parse(text || "{}");
                            if (response.ok && popup.shown && requestGeneration===popup.generation) {
                                if (popup.thumbs.size >= 64) popup.thumbs.delete(popup.thumbs.keys().next().value)
                                popup.thumbs.set(entry.uid,response.result)
                                preview.source = response.result
                            }
                        }
                    }
                }
                UiText {
                    x: entry.inset
                    y: 10
                    width: parent.width - entry.inset - 56
                    text: entry.modelData.title
                    color: popup.theme.ink
                    font.weight: Font.DemiBold
                }
                UiText {
                    x: entry.inset
                    y: 34
                    width: parent.width - entry.inset - 56
                    text: entry.modelData.detail
                    color: popup.theme.muted
                    font.pixelSize: 12
                }
                MouseArea {
                    id: selectHit
                    anchors.fill: parent
                    anchors.rightMargin: 48
                    anchors.leftMargin: 46
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: popup.act("copy", entry.modelData.key)
                }
                UiButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 9
                    y: 13
                    tones: popup.theme
                    tint: tones.red
                    glyph: ""
                    onChosen: popup.act("delete", entry.modelData.key)
                }
            }
        }
        UiText {
            visible: !popup.filtered.length
            anchors.centerIn: list
            text: reader.running ? "Loading…" : popup.entries.length ? "No results" : "No history"
            color: popup.theme.muted
        }
        UiText {
            anchors.bottom: parent.bottom
            width: parent.width
            font.pixelSize: 12
            color: popup.message ? popup.theme.red : popup.theme.muted
            text: popup.message
        }
    }
}
