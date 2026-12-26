import QtQuick
import QtQuick.Controls
import "../components"

Rectangle {
    id: detail
    required property var panel
    required property string section
    property var system: panel.system
    property var theme: panel.theme
    property bool opened: section !== "" && panel.expanded === section
    property bool compact: ["profile", "dark"].includes(section)
    property var styles: ["dark", "light", "auto"].map((mode, i) => ({
                name: ["Dark", "Light", "Auto from Wallpaper"][i],
                object: mode,
                active: mode === (panel.info.appearance || (panel.info.dark ? "dark" : "light"))
            }))
    property var choices: !opened ? [] : section === "dark" ? styles : section === "wifi" ? system.networks : section === "bt" ? system.paired : section === "profile" ? system.profiles : system.outputs
    property bool prompt: opened && section === "wifi" && !!system.passwordNetwork
    property int contentSize: Math.min(4, Math.max(choices.length, 1)) * 38
    height: opened ? contentSize + (compact ? 16 : 56) + (prompt ? 46 : 0) : 0
    visible: height > 0
    clip: true
    color: theme.surface
    radius: 8
    Behavior on height {
        NumberAnimation {
            duration: 155
            easing.type: Easing.OutCubic
        }
    }
    onPromptChanged: {
        password.clear();
        if (prompt)
            Qt.callLater(() => {
                if (prompt)
                    password.forceActiveFocus();
            });
        else if (panel.shown)
            panel.restoreFocus();
    }
    function choose(item) {
        if (section === "dark")
            panel.run(["appearance", item.object]);
        else if (section === "wifi")
            system.selectNetwork(item.object);
        else if (section === "bt") {
            if (item.active)
                item.object.disconnect();
            else
                item.object.connect();
        } else if (section === "profile")
            panel.run(["set-profile", item.object]);
        else
            system.setSink(item.object);
    }
    ListView {
        id: rows
        x: 8
        y: 8
        width: parent.width - 16
        height: detail.contentSize
        clip: true
        model: detail.choices
        ScrollBar.vertical: ScrollBar {}
        UiText {
            anchors.centerIn: parent
            visible: !rows.count
            text: "No devices available"
            color: detail.theme.muted
        }
        delegate: Rectangle {
            required property var modelData
            width: rows.width
            height: 38
            radius: 8
            color: pick.containsMouse ? detail.theme.hover : "transparent"
            UiText {
                x: 12
                width: parent.width - 45
                height: parent.height
                text: parent.modelData.name
                color: parent.modelData.active ? detail.theme.green : detail.theme.ink
            }
            UiText {
                anchors.right: parent.right
                anchors.rightMargin: 16
                height: parent.height
                text: parent.modelData.active ? "✓" : parent.modelData.busy ? "…" : ""
                color: detail.theme.green
            }
            MouseArea {
                id: pick
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: detail.choose(parent.modelData)
            }
        }
    }
    TextField {
        id: password
        visible: detail.prompt
        x: 10
        y: rows.height + 12
        width: parent.width - 20
        height: 38
        echoMode: TextInput.Password
        placeholderText: "Wi-Fi password · Enter to connect"
        color: detail.theme.ink
        placeholderTextColor: detail.theme.muted
        background: Rectangle {
            radius: 8
            color: detail.theme.base
        }
        onAccepted: {
            detail.system.submit(text);
            clear();
        }
        Keys.onEscapePressed: detail.panel.expanded = ""
        Keys.onPressed: event => {
            if (event.key === Qt.Key_V && (event.modifiers & Qt.MetaModifier)) {
                event.accepted = true;
                if (!event.isAutoRepeat)
                    detail.panel.clipboardRequested();
            } else if (event.key === Qt.Key_A && (event.modifiers & Qt.MetaModifier)) {
                event.accepted = true;
                detail.panel.dismiss();
            }
        }
    }
    UiButton {
        x: 8
        y: rows.height + 12 + (detail.prompt ? 46 : 0)
        width: parent.width - 16
        height: 32
        visible: !detail.compact
        tones: detail.theme
        tint: tones.blue
        label: detail.section === "audio" ? "Pavucontrol" : detail.section === "wifi" ? "Advanced network settings" : "Pair a new device"
        onChosen: detail.panel.run([detail.section === "audio" ? "mixer" : detail.section === "wifi" ? "wifi" : "bluetooth"], true)
    }
}
