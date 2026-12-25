import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    PanelWindow {
        id: panel
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "#f21e1e2e"
        property string desk: Quickshell.env("HOME") + "/.local/bin/desk"
        property var dataSet: ({current:1,workspaces:[],windows:[]})
        function pick(action, arg) {
            Quickshell.execDetached([desk,action,String(arg)])
            Qt.quit()
        }
        Process {
            command: [panel.desk,"overview-data"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: { if (text.trim()) panel.dataSet=JSON.parse(text) }
            }
        }
        MouseArea {
            anchors.fill: parent; focus: true
            Keys.onEscapePressed: Qt.quit()
            Keys.onReleased: event => { if (event.key===Qt.Key_Super_L || event.key===Qt.Key_Super_R) Qt.quit() }
            onClicked: Qt.quit()
        }
        component Caption: Text {
            textFormat: Text.PlainText; font.family: "Inter"; color: "#cdd6f4"
            font.pixelSize: 15; elide: Text.ElideRight
        }
        Caption {
            x: 48; y: 30; text: "Tổng quan"; font.pixelSize: 26; font.bold: true
        }
        Caption {
            anchors.right: parent.right; anchors.rightMargin: 48; y: 40
            text: "Chọn cửa sổ để mở    ·    Esc để đóng"
        }
        ListView {
            x: 48; y: 90; height: 66; width: parent.width-96
            orientation: ListView.Horizontal; spacing: 10; clip: true
            model: panel.dataSet.workspaces.concat(["+"])
            currentIndex: panel.dataSet.workspaces.indexOf(panel.dataSet.current)
            delegate: Rectangle {
                required property var modelData
                width: 116; height: 54; radius: 16
                color: modelData===panel.dataSet.current ? "#cba6f7" : wsHit.containsMouse ? "#585b70" : "#313244"
                Caption {
                    anchors.centerIn: parent
                    text: parent.modelData==="+" ? "+  Tạo mới" : "Workspace "+parent.modelData
                    color: parent.modelData===panel.dataSet.current ? "#1e1e2e" : "#cdd6f4"
                }
                MouseArea {
                    id: wsHit; anchors.fill: parent; hoverEnabled: true
                    onClicked: panel.pick("workspace",parent.modelData==="+" ? panel.dataSet.nextId || 2 : parent.modelData)
                }
            }
        }
        GridView {
            id: grid
            x: 40; y: 164; width: parent.width-80; height: parent.height-188; clip: true
            cellWidth: width/Math.max(1,Math.floor(width/360)); cellHeight: Math.min(290,cellWidth*0.68)
            model: panel.dataSet.windows
            delegate: Item {
                id: entry
                required property var modelData
                width: grid.cellWidth; height: grid.cellHeight
                property var surface: ToplevelManager.toplevels.values.find(t=>t.title===modelData.title && t.appId===modelData.app)
                Rectangle {
                    anchors.fill: parent; anchors.margins: 8; radius: 19; color: "#313244"
                    border.width: 2; border.color: hit.containsMouse ? "#cba6f7" : "#45475a"
                    Caption {
                        x: 16; y: 12; width: parent.width-32
                        text: "WS "+entry.modelData.ws+"    ·    "+(entry.modelData.hidden?"ĐÃ ẨN    ·    ":"")+entry.modelData.app
                        color: entry.modelData.hidden ? "#fab387" : "#cba6f7"
                    }
                    Caption { anchors.centerIn: parent; visible: !preview.hasContent; text: entry.modelData.app; font.pixelSize: 20 }
                    ScreencopyView {
                        id: preview
                        anchors.fill: parent; anchors.margins: 40
                        captureSource: entry.surface || null
                        live: false
                    }
                    Caption { x: 16; y: parent.height-32; width: parent.width-32; text: entry.modelData.title }
                    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; onClicked: panel.pick("focus",entry.modelData.id) }
                }
            }
        }
    }
}
