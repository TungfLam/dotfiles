import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

ShellRoot {
    PopupFrame {
        id: popup
        centered: true
        cardWidth: 640
        cardHeight: Math.floor(height * 0.65)
        property var entries: []
        property int category: 0
        property string message: ""
        property var filtered: {
            const query = search.text.trim().toLocaleLowerCase()
            return entries.filter(e => (!category || (category===2)===(e.kind==="image"))
                && (e.title+" "+e.detail).toLocaleLowerCase().includes(query))
        }
        function act(op,key) {
            if (action.running || reader.running || !key) return
            message=""
            action.command=[desk,"clip",op,key]
            action.running=true
        }
        function pick(op) {
            if (list.currentIndex>=0 && filtered[list.currentIndex])
                act(op,filtered[list.currentIndex].key)
        }
        onFilteredChanged: if (list) list.currentIndex=filtered.length?0:-1
        Process {
            id: reader
            command:[popup.desk,"clip","list"]
            running:true
            stdout: StdioCollector {
                onStreamFinished: {
                    const response=JSON.parse(text || "{}")
                    if (response.ok) popup.entries=response.result
                    else popup.message="Không đọc được lịch sử"
                }
            }
        }
        Process {
            id: action
            stdout: StdioCollector {
                onStreamFinished: {
                    if (!JSON.parse(text || "{}").ok) {
                        popup.message="Mục không còn khả dụng"
                        reader.running=true
                    } else if (action.command[2]==="copy") popup.dismiss()
                    else reader.running=true
                }
            }
        }
        Item {
            parent: popup.body
            anchors.fill: parent; anchors.margins: 20
            UiText { text:"Clipboard"; color:popup.theme.ink; font.pixelSize:21; font.bold:true }
            UiText { anchors.right:parent.right; height:26; text:popup.filtered.length+" mục"; color:popup.theme.muted }
            Rectangle {
                y:40; width:parent.width; height:44; radius:12
                color:popup.theme.surface; border.color:popup.theme.line
                UiText { x:15; height:parent.height; icon:true; text:""; color:popup.theme.accent }
                TextField {
                    id:search
                    x:40; width:parent.width-52; height:parent.height
                    font.family:"Inter"; font.pixelSize:15
                    color:popup.theme.ink; placeholderTextColor:popup.theme.muted
                    background:null; placeholderText:"Tìm trong lịch sử…"
                    Component.onCompleted: forceActiveFocus()
                    Keys.onPressed: event => {
                        if (event.key===Qt.Key_Escape) popup.dismiss()
                        else if (event.key===Qt.Key_Up) list.decrementCurrentIndex()
                        else if (event.key===Qt.Key_Down) list.incrementCurrentIndex()
                        else if (event.key===Qt.Key_Return || event.key===Qt.Key_Enter) popup.pick("copy")
                        else if (event.key===Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier)) popup.pick("delete")
                        else if ((event.modifiers & Qt.ControlModifier) && event.key>=Qt.Key_1 && event.key<=Qt.Key_3)
                            popup.category=event.key-Qt.Key_1
                        else return
                        event.accepted=true
                    }
                }
            }
            Row {
                y:96; spacing:7
                Repeater {
                    model:["Tất cả","Văn bản","Hình ảnh"]
                    UiButton {
                        required property int index
                        required property string modelData
                        width:90; height:32; tones:popup.theme; label:modelData
                        selected:index===popup.category; tint:selected?tones.accent:tones.muted
                        onChosen: { popup.category=index; search.forceActiveFocus() }
                    }
                }
            }
            ListView {
                id:list
                y:142; width:parent.width; height:Math.max(0,parent.height-y-36)
                clip:true; spacing:4; cacheBuffer:0; model:popup.filtered
                ScrollBar.vertical: ScrollBar { }
                delegate: Rectangle {
                    id:entry
                    required property var modelData
                    required property int index
                    property bool chosen: ListView.isCurrentItem
                    width:list.width-8; height:62; radius:12
                    color:chosen?Qt.alpha(popup.theme.accent,0.11):selectHit.containsMouse?popup.theme.hover:popup.theme.surface
                    border.color:chosen?popup.theme.accent:"transparent"
                    UiText {
                        x:12; width:62; height:parent.height; horizontalAlignment:Text.AlignHCenter
                        icon:true; visible:preview.status!==Image.Ready
                        text:entry.modelData.kind==="link"?"":entry.modelData.kind==="image"?"":""
                        color:entry.modelData.kind==="link"?popup.theme.blue:popup.theme.accent
                    }
                    Image { id:preview; x:10; y:9; width:66; height:44; fillMode:Image.PreserveAspectFit; cache:false }
                    Process {
                        command:[popup.desk,"clip","thumb",entry.modelData.key]
                        running:entry.modelData.kind==="image"
                        stdout: StdioCollector {
                            onStreamFinished: {
                                const response=JSON.parse(text || "{}")
                                if (response.ok) preview.source=response.result
                            }
                        }
                    }
                    UiText { x:86; y:10; width:parent.width-142; text:entry.modelData.title; color:popup.theme.ink; font.weight:Font.DemiBold }
                    UiText { x:86; y:34; width:parent.width-142; text:entry.modelData.detail; color:popup.theme.muted; font.pixelSize:12 }
                    MouseArea {
                        id:selectHit; anchors.fill:parent; anchors.rightMargin:48; hoverEnabled:true
                        cursorShape:Qt.PointingHandCursor
                        onClicked:popup.act("copy",entry.modelData.key)
                    }
                    UiButton {
                        anchors.right:parent.right; anchors.rightMargin:9; y:13
                        tones:popup.theme; tint:tones.red; glyph:""
                        onChosen:popup.act("delete",entry.modelData.key)
                    }
                }
            }
            UiText {
                visible:!popup.filtered.length; anchors.centerIn:list
                text:reader.running?"Đang tải…":popup.entries.length?"Không tìm thấy kết quả":"Lịch sử trống"
                color:popup.theme.muted
            }
            UiText { anchors.bottom:parent.bottom; width:parent.width; font.pixelSize:12; color:popup.message?popup.theme.red:popup.theme.muted
                text:popup.message || "↑ ↓   Chọn       Enter   Sao chép       Shift + Delete   Xóa       Esc   Đóng" }
        }
    }
}
