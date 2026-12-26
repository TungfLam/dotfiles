import "../components"
import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    ThemeReader { id: tones }
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: overlay

            required property var modelData

            screen: modelData
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            anchors {
                top: true
                bottom: true
                right: true
                left: true
            }

            MouseArea {
                id: selection

                property point origin
                property point end

                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: Qt.quit()
                onPressed: (mouse) => {
                    origin = Qt.point(mouse.x, mouse.y);
                    end = origin;
                }
                onPositionChanged: (mouse) => {
                    if (pressed)
                        end = Qt.point(Math.max(0, Math.min(width, mouse.x)), Math.max(0, Math.min(height, mouse.y)));

                }

                Rectangle {
                    id: region

                    x: Math.floor(Math.min(selection.origin.x, selection.end.x))
                    y: Math.floor(Math.min(selection.origin.y, selection.end.y))
                    width: 2 * Math.floor(Math.abs(selection.origin.x - selection.end.x) / 2)
                    height: 2 * Math.floor(Math.abs(selection.origin.y - selection.end.y) / 2)
                    color: "transparent"
                    border.color: tones.theme.accent
                    border.width: 2
                }

                Repeater {
                    model: [[0, 0, selection.width, region.y], [0, region.y, region.x, region.height], [region.x + region.width, region.y, selection.width, region.height], [0, region.y + region.height, selection.width, selection.height]]

                    Rectangle {
                        required property var modelData

                        x: modelData[0]
                        y: modelData[1]
                        width: modelData[2]
                        height: modelData[3]
                        color: "#77000000"
                    }

                }

            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 22
                color: tones.theme.base
                radius: 10
                width: 418
                height: 58
                visible: !selection.pressed

                Row {
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        width: 114
                        height: 38
                        verticalAlignment: Text.AlignVCenter
                        color: tones.theme.ink
                        text: region.width && region.height ? region.width + " × " + region.height : "Select area"
                    }

                    Repeater {
                        model: [["Capture", "shot"], ["Record", "record"], ["Cancel", "exit"]]

                        Rectangle {
                            required property var modelData

                            width: 82
                            height: 38
                            radius: 7
                            color: tones.theme.accent

                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData[0]
                                color: tones.theme.base
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    const action = parent.modelData[1];
                                    if (action === "exit") {
                                        Qt.quit();
                                        return ;
                                    }
                                    if (!region.width || !region.height)
                                        return ;

                                    const geometry = (overlay.screen.x + region.x) + "," + (overlay.screen.y + region.y) + " " + region.width + "x" + region.height;
                                    Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desk", action, geometry]);
                                    Qt.quit();
                                }
                            }

                        }

                    }

                }

            }

        }

    }

}
