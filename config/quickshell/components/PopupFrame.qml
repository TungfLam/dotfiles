import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: root
    property real panelOpacity: 0.97
    signal clipboardRequested()
    property int cardWidth: 400
    property int cardHeight: 540
    property bool instantOpen: false
    property bool leaving: false
    property bool centered: false
    property alias body: frame
    property string desk: Quickshell.env("HOME") + "/.local/bin/desk"
    readonly property var theme: ThemeReader.theme
    property bool shown: false
    property bool persistent: false
    property bool mapped: !persistent
    property string expanded: ""
    visible: mapped
    function dismiss() {
        leaving = true;
        expanded = "";
        shown = false;
        exitTimer.start();
    }
    function restoreFocus() {
        keyboard.forceActiveFocus();
    }
    function toggle() {
        if (shown) {
            dismiss();
            return;
        }
        leaving = false;
        exitTimer.stop();
        screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0];
        mapped = true;
        shown = true;
        restoreFocus();
    }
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
    Component.onCompleted: if (!persistent)
        shown = true
    Timer {
        id: exitTimer
        interval: 155
        onTriggered: {
            if (root.persistent)
                root.mapped = false;
            else
                Qt.quit();
        }
    }
    MouseArea {
        id: keyboard
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (root.expanded)
                root.expanded = "";
            else
                root.dismiss();
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_S && (event.modifiers & Qt.MetaModifier) && (event.modifiers & Qt.ShiftModifier)) {
                event.accepted = true;
                if (!event.isAutoRepeat) Quickshell.execDetached([root.desk, "capture"]);
                return;
            }
            if ((event.modifiers & Qt.MetaModifier) && event.key === Qt.Key_V) {
                event.accepted = true;
                if (!event.isAutoRepeat) root.clipboardRequested();
            } else if (root.persistent && event.key === Qt.Key_A && (event.modifiers & Qt.MetaModifier)) {
                event.accepted = true;
                if (!event.isAutoRepeat)
                    root.dismiss();
            }
        }
        onClicked: root.dismiss()
    }
    Rectangle {
        id: frame
        width: Math.min(root.width - 28, root.cardWidth)
        height: Math.min(root.height - 76, root.cardHeight)
        x: root.centered ? (root.width - width) / 2 : root.width - width - 14
        y: (root.centered ? (root.height - height) / 2 : 54) + (root.shown ? 0 : -10)
        opacity: root.shown ? 1 : 0
        Behavior on opacity {
            enabled: !root.instantOpen || root.leaving
            OpacityAnimator {
                duration: 145
            }
        }
        Behavior on y {
            enabled: !root.instantOpen || root.leaving
            YAnimator {
                duration: 155
                easing.type: Easing.OutCubic
            }
        }
        radius: 10
        color: Qt.alpha(root.theme.base, root.panelOpacity)
        border.color: root.theme.line
        MouseArea {
            anchors.fill: parent
        }
    }
}
