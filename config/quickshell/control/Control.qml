import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../components"

PopupFrame {
    id: panel
    readonly property var settingsRoot: panel
    readonly property var tiles: [
        { key: "ethernet", label: "Ethernet", icon: "󰈀", tone: "blue" },
        {
            key: "wifi",
            label: "Wi-Fi",
            icon: "",
            tone: "blue",
            menu: true
        },
        {
            key: "bt",
            label: "Bluetooth",
            icon: "",
            tone: "accent",
            menu: true
        },
        {
            key: "dark",
            label: "Dark Style",
            icon: "",
            tone: "accent"
        },
        {
            key: "night",
            label: "Night Light",
            icon: "󰖔",
            tone: "gold"
        },
        {
            key: "profile",
            label: "Power Mode",
            icon: "",
            tone: "green",
            menu: true
        },
        {
            key: "caffeine",
            label: "Caffeine",
            icon: "",
            tone: "gold"
        },
        {
            key: "dynamic",
            label: "Colors",
            icon: "",
            tone: "pink"
        },
        {
            key: "wallpaper",
            label: "Wallpaper",
            icon: "",
            tone: "blue"
        }
    ].filter(t => {
        if (t.key === "ethernet") return !!system.wired;
        if (t.key === "wifi") return system.hasWifi !== false;
        if (t.key === "bt") return system.hasBluetooth !== false;
        if (t.key === "profile") return system.profiles.length > 0;
        return true;
    })
    onTilesChanged: {
        if (expanded && expanded !== "audio" && !tiles.some(t => t.key === expanded))
            expanded = "";
    }
    persistent: true
    panelOpacity: 0.92
    required property var system
    property var info: system.stats
    cardHeight: main.height + 98
    onShownChanged: {
        system.active = shown;
        if (!shown)
            scroll.contentY = 0;
    }
    onExpandedChanged: {
        system.scanning = expanded === "wifi";
        if (!system.scanning)
            system.resetNetwork();
        system.message = "";
    }
    function expand(key) {
        expanded = expanded === key ? "" : key;
    }
    function run(args, leave = false) {
        system.message = "";
        if (leave || args[0] === "night") {
            if (leave)
                dismiss();
            Quickshell.execDetached([desk].concat(args));
            refresh.restart();
        } else if (!action.running) {
            action.command = [desk].concat(args);
            action.running = true;
        }
    }
    Process {
        id: action
        onExited: (code, status) => {
            if (code !== 0)
                panel.system.message = "Cannot change setting";
            panel.system.refresh();
        }
    }
    Timer {
        id: refresh
        interval: 270
        onTriggered: panel.system.refresh()
    }
    Timer { id: captureAfterClose; interval: 175; onTriggered: Quickshell.execDetached([panel.desk,"capture"]) }
    Item {
        parent: panel.body
        anchors.fill: parent
        anchors.margins: 18
        UiText {
            text: "Quick Settings"
            color: panel.theme.ink
            font.pixelSize: 20
            font.bold: true
        }
        UiText {
            y: 27
            width: parent.width - 176
            font.pixelSize: 12
            color: panel.system.message ? panel.theme.red : panel.theme.ink
            text: panel.system.message || (panel.info.host || "Desktop") + (panel.system.battery && panel.system.battery.isPresent ? "  ·  " + Math.round(panel.system.battery.percentage * 100) + "%" : "")
        }
        Row {
            anchors.right: parent.right
            spacing: 7
            y: 3
            UiButton {
                tones: panel.theme
                glyph: ""
                tint: tones.pink
                selected: !!panel.info.dnd
                ToolTip.visible: dndHover.hovered
                ToolTip.text: selected ? "Do Not Disturb · On" : "Do Not Disturb · Off"
                HoverHandler { id: dndHover }
                onChosen: panel.run(["dnd"])
            }
            UiButton {
                tones: panel.theme
                glyph: "󰹑"
                tint: tones.blue
                onChosen: { panel.dismiss(); captureAfterClose.restart() }
            }
            UiButton {
                tones: panel.theme
                glyph: ""
                tint: tones.gold
                onChosen: panel.run(["lock"], true)
            }
            UiButton {
                tones: panel.theme
                glyph: ""
                tint: tones.pink
                onChosen: panel.run(["power"], true)
            }
        }
        Flickable {
            id: scroll
            y: 58
            width: parent.width
            height: parent.height - y
            clip: true
            contentHeight: main.height
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            function reveal(item) {
                if (item.opened) {
                    const bottom = item.mapToItem(main, 0, item.height).y;
                    contentY = Math.max(0, Math.min(contentHeight - height, bottom - height));
                }
            }
            Column {
                id: main
                width: scroll.width
                spacing: 10
                Repeater {
                    model: 2
                    Column {
                        id: line
                        required property int index
                        width: main.width
                        visible: !index || panel.info.level != null
                        property var reading: index ? panel.info.level : panel.system.volume
                        property color tone: index ? panel.theme.gold : panel.theme.pink
                        Row {
                            spacing: 8
                            UiButton {
                                tones: panel.theme
                                tint: line.tone
                                glyph: line.index ? "" : panel.system.muted ? "󰝟" : ""
                                onChosen: {
                                    if (line.index)
                                        panel.run(["night"]);
                                    else if (panel.system.audio)
                                        panel.system.audio.muted = !panel.system.muted;
                                }
                            }
                            Slider {
                                id: slider
                                width: line.width - 142
                                height: 36
                                from: line.index ? 1 : 0
                                to: 100
                                stepSize: 1
                                enabled: line.reading != null
                                focusPolicy: Qt.NoFocus
                                Binding on value {
                                    when: !slider.pressed && !send.running
                                    value: line.reading || 0
                                    restoreMode: Binding.RestoreNone
                                }
                                onMoved: {
                                    if (!line.index)
                                        panel.system.volumeTo(value);
                                    else {
                                        send.percent = Math.round(value);
                                        send.restart();
                                    }
                                }
                                Timer {
                                    id: send
                                    property int percent
                                    interval: 55
                                    onTriggered: {
                                        if (action.running)
                                            restart();
                                        else
                                            panel.run(["brightness", percent + "%"]);
                                    }
                                }
                                background: Rectangle {
                                    x: slider.leftPadding
                                    y: 14
                                    width: slider.availableWidth
                                    height: 8
                                    radius: 4
                                    color: panel.theme.hover
                                    Rectangle {
                                        width: parent.width * slider.visualPosition
                                        height: 8
                                        radius: 4
                                        color: line.tone
                                    }
                                }
                                handle: Rectangle {
                                    width: 15
                                    height: 15
                                    radius: 8
                                    color: panel.theme.ink
                                    y: 10
                                    x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                                }
                            }
                            UiText {
                                width: 45
                                height: 36
                                horizontalAlignment: Text.AlignRight
                                color: panel.theme.ink
                                text: slider.enabled ? Math.round(slider.value) + "%" : "—"
                            }
                            UiButton {
                                width: 32
                                tones: panel.theme
                                glyph: panel.expanded === "audio" ? "" : ""
                                visible: !line.index
                                onChosen: panel.expand("audio")
                            }
                        }
                        Details {
                            width: main.width
                            panel: settingsRoot
                            section: line.index ? "" : "audio"
                            onHeightChanged: scroll.reveal(this)
                        }
                    }
                }
                Repeater {
                    // Stable delegates: backend updates never recreate the hovered MouseArea.
                    model: Math.ceil(panel.tiles.length / 2)
                    Column {
                        id: pair
                        property var entries: panel.tiles.slice(index * 2, index * 2 + 2)
                        required property int index
                        width: main.width
                        Row {
                            spacing: 10
                            Repeater {
                                model: pair.entries.length
                                ToggleTile {
                                    required property int index
                                    property var spec: pair.entries[index] || ({key:"",tone:"ink",label:"",icon:""})
                                    property string key: spec.key
                                    width: pair.entries.length === 1 ? main.width : (main.width - 10) / 2
                                    tones: panel.theme
                                    tone: tones[spec.tone]
                                    iconText: spec.icon
                                    label: spec.label
                                    property bool cable: key === "ethernet"
                                    checked: cable ? true : key === "wifi" ? panel.system.wifi : key === "bt" ? panel.system.bt : !!panel.info[key] && key !== "profile"
                                    detail: {
                                        if (key === "profile")
                                            return panel.system.profileNames[panel.info.profile] || "—";
                                        if (key === "wallpaper")
                                            return "Choose image";
                                        if (key === "dynamic")
                                            return checked ? "Adaptive" : "Static";
                                        if (cable) return panel.system.online ? "Connected" : "Limited";
                                        if (key === "wifi" && checked)
                                            return panel.system.ssid ? panel.system.ssid.name : "Disconnected";
                                        return checked ? "On" : "Off";
                                    }
                                    hasMenu: !!spec.menu
                                    expanded: panel.expanded === key
                                    onExpand: panel.expand(key)
                                    onToggle: {
                                        if (cable) panel.run(["wifi"], true);
                                        else if (key === "wifi") panel.system.toggleWifi();
                                        else if (key === "bt")
                                            panel.system.toggleBluetooth();
                                        else if (key === "profile")
                                            panel.expand(key);
                                        else
                                            panel.run([key], key === "wallpaper");
                                    }
                                }
                            }
                        }
                        Details {
                            panel: settingsRoot
                            width: main.width
                            section: pair.entries.some(t => t.key === panel.expanded) ? panel.expanded : ""
                            onHeightChanged: scroll.reveal(this)
                        }
                    }
                }
            }
        }
    }
}
