import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    PanelWindow {
        id: panel

        property var tones: ["#1e1e2e", "#cdd6f4", "#cba6f7"]

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        color: "#44000000"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Process {
            command: ["cat", Quickshell.env("HOME") + "/.cache/hybrid/current"]
            running: true

            stdout: StdioCollector {
                onStreamFinished: panel.tones = text.trim().split(" ")
            }

        }

        MouseArea {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Qt.quit()
            onClicked: Qt.quit()
        }

        Rectangle {
            width: 368
            height: grid.height + 82
            radius: 22
            color: panel.tones[0]

            anchors {
                right: parent.right
                top: parent.top
                rightMargin: 12
                topMargin: 48
            }

            Text {
                x: 22
                y: 17
                text: "Điều khiển nhanh"
                font.family: "Inter"
                font.pixelSize: 19
                font.bold: true
                color: panel.tones[2]
            }

            Grid {
                id: grid

                x: 18
                y: 60
                columns: 2
                spacing: 8

                Repeater {
                    model: [["Âm lượng −", "volume", "5%-"], ["Âm lượng +", "volume", "5%+"], ["Độ sáng −", "brightness", "5%-"], ["Độ sáng +", "brightness", "+5%"], ["Wi-Fi", "wifi"], ["Bluetooth", "bluetooth"], ["Âm thanh", "audio"], ["Chế độ pin", "profile"], ["Sáng / tối", "dark"], ["Ánh sáng đêm", "night"], ["Không làm phiền", "dnd"], ["Hình nền", "wallpaper"], ["Màu động / tĩnh", "dynamic"], ["Chụp / Quay", "capture"], ["Khóa", "lock"], ["Nguồn", "power"]]

                    Rectangle {
                        required property var modelData

                        width: 162
                        height: 46
                        radius: 14
                        color: hit.containsMouse ? panel.tones[2] : Qt.alpha(panel.tones[2], 0.13)

                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData[0]
                            font.family: "Inter"
                            color: hit.containsMouse ? panel.tones[0] : panel.tones[1]
                        }

                        MouseArea {
                            id: hit

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                const args = parent.modelData.slice(1);
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desk"].concat(args));
                                if (args.length === 1)
                                    Qt.quit();

                            }
                        }

                    }

                }

            }

        }

    }

}
