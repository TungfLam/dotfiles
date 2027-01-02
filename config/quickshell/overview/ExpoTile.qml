import QtQuick
import "../components"

Rectangle {
    id: tile
    required property var expo
    required property int number
    readonly property var theme: ThemeReader.theme
    readonly property bool current: number === expo.snapshot.current
    readonly property bool selected: number === expo.selected
    readonly property bool landing: !!expo.dragging && expo.destination === number
    readonly property var windows: expo.snapshot.windows.filter(c => c.ws === number)
    readonly property var shownWindows: windows.filter(c => !c.hidden)
    readonly property int header: Math.min(40, Math.floor(height * .22))
    readonly property color accent: landing ? theme.green : theme.accent
    radius: 12
    color: Qt.tint(theme.surface, Qt.alpha(accent, landing ? .19 : selected ? .09 : 0))
    border.width: selected || landing ? 2 : 1
    border.color: selected || landing ? accent : Qt.alpha(theme.line, .68)
    Behavior on color { enabled: ThemeReader.progress >= 1; ColorAnimation { duration: 110 } }
    Behavior on border.color { enabled: ThemeReader.progress >= 1; ColorAnimation { duration: 110 } }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.expo.enter(tile.number)
    }
    // The app rail is also a handle for fully obscured and hidden windows.
    Rectangle {
        id: badge
        x: 10
        y: (tile.header-height)/2
        width: Math.min(42, tile.width*.26)
        height: Math.min(24,tile.header-4)
        radius: 6
        color: tile.current ? tile.theme.accent : Qt.alpha(tile.theme.ink,.08)
        UiText {
            anchors.centerIn: parent
            text: String(tile.number).padStart(2,"0")
            color: tile.current ? tile.theme.base : tile.theme.ink
            font.pixelSize: 13
            font.bold: true
        }
    }
    Row {
        id: rail
        anchors.right: parent.right
        anchors.rightMargin: 10
        y: (tile.header-height)/2
        readonly property real slot: Math.max(1,Math.min(32,tile.header-4,
            (tile.width-badge.width-28)/Math.max(1,tile.windows.length)))
        Repeater {
            model: tile.windows
            Rectangle {
                id: chip
                required property var modelData
                width: rail.slot; height: width
                radius: 6
                color: handle.containsMouse ? tile.theme.hover : "transparent"
                Image {
                    id: icon
                    anchors.centerIn: parent
                    width: parent.width*.68; height: width
                    source: tile.expo.iconFor(chip.modelData)
                    opacity: chip.modelData.hidden ? .48 : 1
                }
                UiText {
                    visible: icon.status!==Image.Ready
                    anchors.centerIn: parent
                    font.pixelSize: Math.max(1,Math.round(parent.width*.5))
                    text: chip.modelData.app.slice(0,1).toUpperCase()
                    color: tile.theme.ink
                }
                UiText {
                    visible: chip.modelData.hidden
                    anchors.right: parent.right; anchors.bottom: parent.bottom
                    text: ""; icon: true; color: tile.theme.gold
                    font.pixelSize: 12
                    style: Text.Outline; styleColor: tile.theme.base
                }
                Handle { id: handle; client: chip.modelData }
            }
        }
    }

    Item {
        id: area
        x: 7; y: tile.header
        width: Math.max(1,tile.width-14)
        height: Math.max(1,tile.height-y-7)
        clip: true
        Image {
            anchors.fill: parent
            source: tile.expo.wallpaper
            sourceSize.width: 768
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            opacity: tile.shownWindows.length ? .66 : .34
        }
        UiText {
            anchors.centerIn: parent
            visible: !tile.shownWindows.length
            text: String(tile.number).padStart(2,"0")
            font.pixelSize: Math.max(1,Math.round(parent.height*.32))
            font.weight: Font.ExtraBold
            color: Qt.alpha(tile.theme.ink,.33)
        }
        Repeater {
            model: tile.shownWindows
            WindowPreview {
                id: preview
                required property var modelData
                client: modelData
                paletteData: tile.theme
                miniature: true
                hovered: (hit.containsMouse || closeHit.containsMouse) && !tile.expo.dragging
                opacity: tile.expo.dragging && tile.expo.dragging.id===client.id ? .28 : 1
                readonly property var box: tile.expo.geometry(client,area.width,area.height)
                x: box.x; y: box.y; width: box.width; height: box.height
                Handle { id: hit; client: preview.client }
                Rectangle {
                    visible: preview.hovered && !!preview.surface && preview.width>64 && preview.height>44
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 5
                    width: 25; height: 25; radius: 6
                    color: closeHit.containsMouse ? tile.theme.red : tile.theme.base
                    UiText {
                        anchors.centerIn: parent; text: "×"; font.pixelSize: 19
                        color: closeHit.containsMouse ? tile.theme.base : tile.theme.ink
                    }
                    MouseArea {
                        id: closeHit
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (preview.surface) preview.surface.close()
                    }
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: tile.landing
            color: Qt.alpha(tile.theme.green,.15)
            border.color: tile.theme.green
            radius: 5
        }
    }

    component Handle: MouseArea {
        required property var client
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point start
        function pointAt(mouse) { return mapToItem(tile.expo.stageItem,mouse.x,mouse.y) }
        onEntered: tile.expo.caption = client
        onExited: if (tile.expo.caption===client) tile.expo.caption=null
        onPressed: mouse => {
            mouse.accepted = !tile.expo.busy
            if (!mouse.accepted) return
            start = pointAt(mouse)
            tile.expo.pressedClient = client
        }
        onPositionChanged: mouse => {
            if (!pressed || !tile.expo.pressedClient) return
            const p = pointAt(mouse)
            if (tile.expo.dragging || Math.hypot(p.x-start.x,p.y-start.y)>8)
                tile.expo.dragTo(client,p)
        }
        onCanceled: tile.expo.cancelDrag()
        onReleased: mouse => {
            if (!tile.expo.pressedClient) return
            if (tile.expo.dragging) {
                tile.expo.dragTo(client,pointAt(mouse))
                tile.expo.drop()
            } else {
                tile.expo.cancelDrag()
                if (containsMouse) tile.expo.focusClient(client)
            }
        }
    }
    HoverHandler {
        onPointChanged: if (hovered) tile.expo.pointAtWorkspace(tile.number)
        onHoveredChanged: if (!hovered) tile.expo.leaveWorkspace(tile.number)
    }
}
