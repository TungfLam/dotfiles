import QtQuick
import QtQuick.Controls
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
        color: "transparent"
        property string desk: Quickshell.env("HOME") + "/.local/bin/desk"
        property var info: ({})
        property var devices: []
        property string page: ""
        property bool shown: false
        property color base: (info.colors || [])[0] || "#1e1e2e"
        property color ink: (info.colors || [])[1] || "#cdd6f4"
        property color accent: (info.colors || [])[2] || "#cba6f7"
        property string icons: "JetBrainsMono Nerd Font"
        function closePanel() { shown = false; exitTimer.start() }
        function run(args, leave = false) {
            Quickshell.execDetached([desk].concat(args))
            if (leave) closePanel()
            else refresh.restart()
        }
        Component.onCompleted: shown = true
        Timer { id: exitTimer; interval: 145; onTriggered: Qt.quit() }
        Timer { id: refresh; interval: 350; onTriggered: { stateReader.running = true; if (panel.page) listReader.running = true } }
        Timer { interval: 2500; running: true; repeat: true; onTriggered: stateReader.running = true }
        Process {
            id: stateReader
            command: [panel.desk,"state"]
            running: true
            stdout: StdioCollector { onStreamFinished: { if (text.trim()) panel.info = JSON.parse(text) } }
        }
        Process {
            id: listReader
            property string requested
            command: [panel.desk,"devices",requested]
            stdout: StdioCollector { onStreamFinished: { if (text.trim() && panel.page === listReader.requested) panel.devices = JSON.parse(text) } }
        }
        MouseArea {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: panel.closePanel()
            onClicked: panel.closePanel()
        }
        component LabelText: Text {
            color: panel.ink; font.family: "Inter"; font.pixelSize: 14
            textFormat: Text.PlainText; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
        }
        component Chip: Rectangle {
            id: chip
            property string glyph
            property bool selected: false
            signal chosen()
            width: 38; height: 38; radius: 19
            color: selected ? panel.accent : Qt.alpha(panel.accent, hover.containsMouse ? 0.25 : 0.11)
            LabelText { anchors.centerIn: parent; font.family: panel.icons; font.pixelSize: 18; text: chip.glyph; color: chip.selected ? panel.base : panel.ink }
            MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.chosen() }
        }
        Rectangle {
            id: card
            anchors.right: parent.right; anchors.rightMargin: 12
            y: panel.shown ? 54 : 38
            opacity: panel.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 135 } }
            Behavior on y { NumberAnimation { duration: 155; easing.type: Easing.OutCubic } }
            width: 392; height: Math.min(504,panel.height-62); radius: 24
            color: panel.base; border.color: Qt.alpha(panel.accent,0.26)
            MouseArea { anchors.fill: parent }
            Column {
                x: 20; y: 18; spacing: 12
                Row {
                    spacing: 8
                    LabelText { width: 214; height: 38; font.bold: true; font.pixelSize: 17
                        text: panel.page ? (panel.page==="wifi" ? "Wi-Fi" : "Bluetooth") : "Điều khiển" + (panel.info.bat ? "   ·   "+panel.info.bat+"%" : "") }
                    Chip { glyph: "󰹑"; onChosen: panel.run(["capture"],true) }
                    Chip { glyph: ""; onChosen: panel.run(["lock"],true) }
                    Chip { glyph: ""; onChosen: panel.run(["power"],true) }
                }
                Column {
                    visible: panel.page === ""
                    spacing: 10
                    Repeater {
                        model: 2
                        Row {
                            id: line
                            required property int index
                            spacing: 12
                            Chip {
                                glyph: line.index ? "" : panel.info.muted ? "󰝟" : ""
                                selected: !line.index && !!panel.info.muted
                                onChosen: panel.run(line.index ? ["night"] : ["volume","mute"])
                            }
                            Slider {
                                id: slider
                                width: 234; height: 38; from: line.index ? 1 : 0; to: 100; stepSize: 1
                                focusPolicy: Qt.NoFocus
                                Binding on value { when: !slider.pressed; value: (line.index ? panel.info.level : panel.info.volume) || 0; restoreMode: Binding.RestoreNone }
                                onMoved: { sender.target = Math.round(value); sender.restart() }
                                Timer { id: sender; property int target; interval: 65; onTriggered: panel.run([line.index ? "brightness" : "volume",target+"%"]) }
                                background: Rectangle {
                                    x: slider.leftPadding; y: 15; width: slider.availableWidth; height: 8; radius: 4; color: Qt.alpha(panel.accent,0.16)
                                    Rectangle { width: parent.width*slider.visualPosition; height: 8; radius: 4; color: panel.accent }
                                }
                                handle: Rectangle { width: 16; height: 16; radius: 8; color: panel.ink; y: 11; x: slider.leftPadding+slider.visualPosition*(slider.availableWidth-width) }
                            }
                            LabelText { width: 56; height: 38; horizontalAlignment: Text.AlignRight; text: Math.round(slider.value)+"%" }
                        }
                    }
                    Grid {
                        columns: 2; spacing: 10
                        Repeater {
                            model: [
                                ["","Wi-Fi",panel.info.wifi ? panel.info.ssid || "Chưa kết nối" : "Tắt","wifi",panel.info.wifi],
                                ["","Bluetooth",panel.info.bt ? "Bật" : "Tắt","bt",panel.info.bt],
                                ["","Giao diện tối",panel.info.dark ? "Bật" : "Tắt","dark",panel.info.dark],
                                ["󰖔","Ánh sáng đêm",panel.info.night ? "Bật" : "Tắt","night",panel.info.night],
                                ["","Chế độ pin",panel.info.profile || "—","profile",false],
                                ["","Không làm phiền",panel.info.dnd ? "Bật" : "Tắt","dnd",panel.info.dnd],
                                ["","Bảng màu",panel.info.dynamic ? "Theo hình nền" : "Cố định","dynamic",panel.info.dynamic],
                                ["","Hình nền","Waypaper","wallpaper",false]]
                            Rectangle {
                                id: tile
                                required property var modelData
                                property color fg: modelData[4] ? panel.base : panel.ink
                                width: 171; height: 62; radius: 16
                                color: modelData[4] ? panel.accent : Qt.alpha(panel.accent,hit.containsMouse ? 0.22 : 0.1)
                                LabelText { x: 13; height: parent.height; text: tile.modelData[0]; font.family: panel.icons; font.pixelSize: 18; color: tile.fg }
                                Column {
                                    x: 42; y: 12; spacing: 4
                                    LabelText { width: 125; text: tile.modelData[1]; font.pixelSize: 13; font.bold: true; color: tile.fg }
                                    LabelText { width: 114; text: tile.modelData[2]; font.pixelSize: 12; opacity: 0.8; color: tile.fg }
                                }
                                MouseArea {
                                    id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const key = tile.modelData[3]
                                        if (key==="wifi" || key==="bt") {
                                            panel.page = key; panel.devices = []; listReader.requested=key; listReader.running=true
                                        } else panel.run([key],key==="profile" || key==="wallpaper")
                                    }
                                }
                            }
                        }
                    }
                    LabelText { text: "Thiết bị âm thanh   ›"; color: panel.accent; height: 30; width: 352
                        MouseArea { anchors.fill: parent; onClicked: panel.run(["audio"],true) } }
                }
                Column {
                    visible: panel.page !== ""
                    spacing: 10
                    Row {
                        spacing: 12
                        Chip { glyph: ""; onChosen: panel.page="" }
                        Chip { glyph: ""; onChosen: listReader.running=true }
                        LabelText { width: 164; height: 38; text: panel.page==="wifi" ? "Mạng lân cận" : "Đã ghép đôi" }
                        Chip { glyph: ""; selected: !!(panel.page==="wifi" ? panel.info.wifi : panel.info.bt)
                            onChosen: panel.run(["radio",panel.page,selected?"off":"on"]) }
                    }
                    ListView {
                        width: 352; height: 312; clip: true; model: panel.devices
                        delegate: LabelText {
                            required property var modelData
                            width: 342; height: 42
                            color: modelData.active ? panel.accent : panel.ink
                            text: (modelData.active ? "✓   " : "     ")+modelData.name
                            MouseArea { anchors.fill: parent; onClicked: {
                                const item=parent.modelData
                                panel.run(["connect",panel.page,item.id,item.active?"disconnect":"connect"],true)
                            } }
                        }
                    }
                    LabelText { text: panel.page==="wifi" ? "Cài đặt mạng   ›" : "Ghép thiết bị mới   ›"; width: 352; height: 34; color: panel.accent
                        MouseArea { anchors.fill: parent; onClicked: panel.run([panel.page==="wifi"?"wifi":"bluetooth"],true) } }
                }
            }
        }
    }
}
