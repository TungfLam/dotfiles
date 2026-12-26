import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

PopupFrame {
    id: gallery
    persistent: true
    centered: true
    cardWidth: 748
    cardHeight: 130 + Math.min(3, Math.max(2, Math.ceil((items.length + 1) / 3))) * 141
    property var items: []
    property int mode: 0
    property string message: ""
    WlrLayershell.keyboardFocus: picker.visible || !shown ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
    onShownChanged: if (shown) {
        mode = 0;
        refreshPalette();
        request(["list"]);
    }
    property var pending: null
    function request(args) {
        if (worker.running) {
            if (args[0] === "set") pending = args
            return
        }
        message = "";
        worker.command = [desk, "walls"].concat(args);
        worker.running = true;
    }
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim())
                    return;
                const result = JSON.parse(text);
                gallery.items = result.items;
                if (result.errors)
                    gallery.message = "Some images could not be imported";
                if (worker.command[2] === "import")
                    grid.positionViewAtBeginning();
            }
        }
        onExited: (code, status) => {
            if (gallery.pending) {
                const next = gallery.pending
                gallery.pending = null
                Qt.callLater(()=>gallery.request(next))
                return
            }
            if (code !== 0)
                gallery.message = "Could not update wallpapers";
            else if (command[2] === "set") {
                gallery.refreshPalette();
                Qt.callLater(() => gallery.request(["list"]));
            }
        }
    }
    FileDialog {
        id: picker
        parentWindow: gallery.body.Window.window
        title: "Import wallpapers"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Images (*.jpg *.jpeg *.png *.webp *.JPG *.JPEG *.PNG *.WEBP)"]
        onAccepted: gallery.request(["import"].concat(selectedFiles.map(url => url.toString())))
        onVisibleChanged: if (!visible && gallery.shown)
            gallery.restoreFocus()
    }
    Item {
        parent: gallery.body
        anchors.fill: parent
        anchors.margins: 20
        UiText {
            text: "Wallpapers"
            height: 36
            font.pixelSize: 22
            font.bold: true
            color: gallery.theme.ink
        }
        UiText {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 36
            color: gallery.theme.red
            text: gallery.message
            font.pixelSize: 12
        }
        UiButton {
            anchors.right: parent.right
            width: 105
            tones: gallery.theme
            tint: tones.accent
            label: "+  Import"
            enabled: !worker.running || !cell.modelData.add
            onChosen: picker.open()
        }
        Row {
            y: 48
            spacing: 6
            Repeater {
                model: ["Desktop", "Lock Screen", "Both"]
                UiButton {
                    required property int index
                    required property string modelData
                    width: index === 1 ? 128 : 104
                    height: 34
                    tones: gallery.theme
                    label: modelData
                    selected: index === gallery.mode
                    tint: selected ? tones.accent : tones.muted
                    onChosen: gallery.mode = index
                }
            }
        }
        GridView {
            id: grid
            y: 98
            width: parent.width
            height: parent.height - y + 10
            cellWidth: width / 3
            cellHeight: 141
            model: gallery.items.concat([
                {
                    add: true
                }
            ])
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            delegate: Item {
                id: cell
                required property var modelData
                width: grid.cellWidth
                height: grid.cellHeight
                property bool chosen: gallery.mode === 0 ? !!modelData.desktop : gallery.mode === 1 ? !!modelData.lock : !!modelData.lock && !!modelData.desktop
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: 8
                    color: hit.containsMouse ? gallery.theme.hover : gallery.theme.surface
                    border.width: cell.chosen ? 3 : 1
                    border.color: cell.chosen ? gallery.theme.accent : hit.containsMouse ? gallery.theme.muted : gallery.theme.line
                    scale: hit.pressed ? .97 : hit.containsMouse ? 1.018 : 1
                    Behavior on scale {
                        NumberAnimation {
                            duration: 120
                        }
                    }
                    Image {
                        anchors.fill: parent
                        anchors.margins: 6
                        source: cell.modelData.thumb || ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        clip: true
                    }
                    UiText {
                        anchors.centerIn: parent
                        visible: !!cell.modelData.add
                        text: "+"
                        font.pixelSize: 32
                        color: gallery.theme.accent
                    }
                    Row {
                        x: 12
                        y: 12
                        spacing: 4
                        Repeater {
                            model: [cell.modelData.desktop ? "" : "", cell.modelData.lock ? "" : ""]
                            Rectangle {
                                required property string modelData
                                visible: !!modelData
                                width: 27
                                height: 27
                                radius: 9
                                color: "#db191923"
                                UiText {
                                    anchors.centerIn: parent
                                    icon: true
                                    text: parent.modelData
                                    color: "white"
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                    MouseArea {
                        id: hit
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !worker.running || !cell.modelData.add
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (cell.modelData.add)
                                picker.open();
                            else
                                gallery.request(["set", ["desktop", "lock", "both"][gallery.mode], cell.modelData.path]);
                        }
                    }
                }
            }
        }
    }
}
