import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

ShellRoot {
    PopupFrame {
        id: panel
        cardHeight: 532
        property var info: ({})
        property var devices: []
        property string page: ""
        property string errorText: ""
        property var names: ({"wifi":"Wi-Fi","bt":"Bluetooth","profile":"Chế độ pin","audio":"Âm thanh"})
        property var profiles: ({"performance":"Hiệu năng cao","power-saver":"Tiết kiệm pin","balanced":"Cân bằng"})
        function run(args, leave=false) {
            if (args[0]==="night") {
                Quickshell.execDetached([desk,"night"])
                refresh.restart()
            } else if (leave) {
                Quickshell.execDetached([desk].concat(args))
                dismiss()
            } else if (!action.running) {
                errorText=""
                action.command=[desk].concat(args)
                action.running=true
            }
        }
        function loadPage(key) {
            errorText=""
            page=key
            devices=[]
            if (key && key!=="profile" && !listReader.running) {
                listReader.requested=key
                listReader.running=true
            }
        }
        Process {
            id: action
            onExited: (code,status) => {
                if (code!==0) panel.errorText="Không thể thay đổi cài đặt"
                refresh.restart()
                panel.refreshPalette()
            }
        }
        Timer { id:refresh; interval:320; onTriggered: {
            stateReader.running=true
            if (panel.page && panel.page!=="profile") listReader.running=true
        } }
        Timer { interval:2500; running:true; repeat:true; onTriggered:stateReader.running=true }
        Process {
            id:stateReader
            command:[panel.desk,"state"]
            running:true
            stdout: StdioCollector { onStreamFinished: { if (text.trim()) panel.info=JSON.parse(text); else panel.errorText="Không đọc được trạng thái" } }
        }
        Process {
            id:listReader
            property string requested
            command:[panel.desk,"devices",requested]
            stdout: StdioCollector { onStreamFinished: {
                if (panel.page===listReader.requested) panel.devices=JSON.parse(text || "[]")
            } }
            onExited: (code,status) => {
                if (panel.page!==requested && panel.page && panel.page!=="profile") panel.loadPage(panel.page)
                else if (code!==0) panel.errorText="Không đọc được thiết bị"
            }
        }
        Item {
            parent:panel.body
            anchors.fill:parent; anchors.margins:18
            UiText {
                text:panel.names[panel.page] || "Điều khiển nhanh"
                color:panel.theme.ink; font.pixelSize:19; font.bold:true; width:parent.width-130
            }
            UiText {
                y:26; width:parent.width-130; font.pixelSize:12
                color:panel.errorText?panel.theme.red:panel.theme.muted
                text:panel.errorText || (panel.info.host || "Hệ thống")+(panel.info.bat?"  ·  Pin "+panel.info.bat+"%":"")
            }
            Row {
                anchors.right:parent.right; spacing:7; y:3
                UiButton { tones:panel.theme; glyph:"󰹑"; tint:tones.blue; onChosen:panel.run(["capture"],true) }
                UiButton { tones:panel.theme; glyph:""; tint:tones.gold; onChosen:panel.run(["lock"],true) }
                UiButton { tones:panel.theme; glyph:""; tint:tones.pink; onChosen:panel.run(["power"],true) }
            }
            Item {
                y:54; width:parent.width; height:parent.height-y; clip:true
                Column {
                    id: main
                    width:parent.width; spacing:10
                    x:panel.page ? -width:0
                    Behavior on x { NumberAnimation {duration:160; easing.type:Easing.OutCubic} }
                    Repeater {
                        model:2
                        Row {
                            id: line
                            required property int index
                            property var reading: index?panel.info.level:panel.info.volume
                            property color tone: index?panel.theme.gold:panel.theme.pink
                            width:main.width; spacing:8
                            UiButton {
                                tones:panel.theme; tint:line.tone
                                glyph:line.index?"":panel.info.muted?"󰝟":""
                                onChosen: panel.run(line.index?["night"]:["volume","mute"])
                            }
                            Slider {
                                id:slider
                                enabled:line.reading!=null
                                width:line.width-142; height:36; from:line.index?1:0; to:100; stepSize:1
                                focusPolicy:Qt.NoFocus
                                Binding on value { when:!slider.pressed && !send.running; value:line.reading || 0; restoreMode:Binding.RestoreNone }
                                onMoved:{send.target=Math.round(value);send.restart()}
                                Timer {
                                    id:send; property int target; interval:65
                                    onTriggered: {
                                        if (panel.page) return
                                        if (action.running) restart()
                                        else panel.run([line.index?"brightness":"volume",target+"%"])
                                    }
                                }
                                background:Rectangle {
                                    x:slider.leftPadding; y:14; width:slider.availableWidth; height:8; radius:4; color:panel.theme.hover
                                    Rectangle {width:parent.width*slider.visualPosition;height:8;radius:4;color:line.tone}
                                }
                                handle:Rectangle { width:15;height:15;radius:8;color:panel.theme.ink;y:10;x:slider.leftPadding+slider.visualPosition*(slider.availableWidth-width) }
                            }
                            UiText { width:45;height:36;horizontalAlignment:Text.AlignRight;color:panel.theme.ink;text:slider.enabled?Math.round(slider.value)+"%":"—" }
                            UiButton { width:32; tones:panel.theme; glyph:"";visible:!line.index;onChosen:panel.loadPage("audio") }
                        }
                    }
                    Grid {
                        columns:2; spacing:10
                        Repeater {
                            model:[
                                ["","Wi-Fi",panel.info.wifi?panel.info.ssid || "Chưa kết nối":"Tắt","wifi",panel.info.wifi,"blue"],
                                ["","Bluetooth",panel.info.bt?"Đang bật":"Tắt","bt",panel.info.bt,"accent"],
                                ["","Giao diện tối",panel.info.dark?"Đang bật":"Tắt","dark",panel.info.dark,"accent"],
                                ["󰖔","Ánh sáng đêm",panel.info.night?"Đang bật":"Tắt","night",panel.info.night,"gold"],
                                ["","Chế độ pin",panel.profiles[panel.info.profile] || "—","profile",false,"green"],
                                ["","Không làm phiền",panel.info.dnd?"Đang bật":"Tắt","dnd",panel.info.dnd,"pink"],
                                ["","Bảng màu",panel.info.dynamic?"Theo hình nền":"Cố định","dynamic",panel.info.dynamic,"pink"],
                                ["","Hình nền","Waypaper","wallpaper",false,"blue"]]
                            Rectangle {
                                id:tile
                                required property var modelData
                                property string key:modelData[3]
                                property color tone:panel.theme[modelData[5]]
                                property bool radio:key==="bt" || key==="wifi"
                                width:(main.width-10)/2; height:66; radius:14
                                color:hit.containsMouse?panel.theme.hover:modelData[4]?Qt.alpha(tone,0.13):panel.theme.surface
                                border.color:modelData[4]?Qt.alpha(tone,0.23):"transparent"
                                Behavior on color {ColorAnimation {duration:140}}
                                UiText {x:13;height:parent.height;icon:true;text:tile.modelData[0];color:tile.tone}
                                UiText {x:41;y:14;width:parent.width-(tile.radio?69:46);text:tile.modelData[1];color:panel.theme.ink;font.pixelSize:13;font.weight:Font.DemiBold}
                                UiText {x:41;y:35;width:parent.width-(tile.radio?69:46);text:tile.modelData[2];color:panel.theme.muted;font.pixelSize:12}
                                UiText {visible:tile.radio || tile.key==="profile";anchors.right:parent.right;anchors.rightMargin:12;height:parent.height;text:"›";font.pixelSize:20;color:panel.theme.muted}
                                MouseArea {
                                    id:hit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (tile.radio && mouse.x<40) panel.run(["radio",tile.key,tile.modelData[4]?"off":"on"])
                                        else if (tile.radio || tile.key==="profile") panel.loadPage(tile.key)
                                        else panel.run([tile.key],tile.key==="wallpaper")
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {width:main.width;height:1;color:panel.theme.line}
                    Row {
                        Repeater {
                            model:[["","CPU",panel.info.cpu?panel.info.cpu+"%":"—","blue"],["","RAM",panel.info.ram?panel.info.ram+"%":"—","accent"],["","",panel.info.temp || "—","gold"]]
                            UiText {
                                required property var modelData
                                width:main.width/3; height:34; horizontalAlignment:Text.AlignHCenter
                                font.family:"JetBrainsMono Nerd Font"; font.pixelSize:13
                                text:modelData[0]+" "+modelData[1]+" "+modelData[2];color:panel.theme[modelData[3]]
                                MouseArea {anchors.fill:parent;onClicked:panel.run(["open","monitor"],true)}
                            }
                        }
                    }
                }
                Column {
                    id: sub
                    width:parent.width; spacing:12
                    x:panel.page?0:width
                    Behavior on x { NumberAnimation {duration:160;easing.type:Easing.OutCubic} }
                    Row {
                        spacing:10
                        UiButton {tones:panel.theme;glyph:"";onChosen:panel.loadPage("")}
                        UiButton {tones:panel.theme;glyph:"";visible:panel.page!=="profile";onChosen:panel.loadPage(panel.page)}
                        UiButton {
                            visible:panel.page==="bt" || panel.page==="wifi"
                            tones:panel.theme;tint:tones.blue;width:108;selected:!!panel.info[panel.page]
                            label:selected?"Đang bật":"Đã tắt"
                            onChosen:panel.run(["radio",panel.page,selected?"off":"on"])
                        }
                    }
                    ListView {
                        width:sub.width;height:sub.parent.height-108;clip:true;spacing:5
                        model:panel.page==="profile"?(panel.info.profiles || []).map(id=>({id:id,name:panel.profiles[id],active:panel.info.profile===id})):panel.devices
                        UiText {anchors.centerIn:parent;visible:!parent.count;text:listReader.running?"Đang tải…":"Không có lựa chọn";color:panel.theme.muted}
                        delegate:Rectangle {
                            required property var modelData
                            width:sub.width;height:46;radius:12;color:pick.containsMouse?panel.theme.hover:panel.theme.surface
                            UiText {x:12;width:parent.width-24;height:parent.height;text:(parent.modelData.active?"✓  ":"")+parent.modelData.name;color:parent.modelData.active?panel.theme.green:panel.theme.ink}
                            MouseArea {
                                id:pick;anchors.fill:parent;hoverEnabled:true
                                onClicked:{
                                    const item=parent.modelData
                                    if (panel.page==="profile") panel.run(["set-profile",item.id])
                                    else if (panel.page==="audio") panel.run(["sink",item.id])
                                    else if (panel.page==="bt" || !item.active) panel.run(["connect",panel.page,item.id,item.active?"disconnect":"connect"],true)
                                }
                            }
                        }
                    }
                    UiButton {
                        visible:panel.page!=="profile";width:sub.width;tones:panel.theme;tint:tones.blue
                        label:panel.page==="audio"?"Mở Pavucontrol":panel.page==="wifi"?"Cài đặt mạng":"Ghép thiết bị mới"
                        onChosen:panel.run([panel.page==="audio"?"mixer":panel.page==="wifi"?"wifi":"bluetooth"],true)
                    }
                }
            }
        }
    }
}
