import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Scope {
    id: root
    property string desk: Quickshell.env("HOME") + "/.local/bin/desk"
    property var sink: Pipewire.defaultAudioSink
    property var audio: sink && sink.audio
    property var adapter: Bluetooth.defaultAdapter
    readonly property var radios: Networking.devices.values.filter(d => d instanceof WifiDevice)
    property var wifiDevice: radios.find(d => d.networks.values.some(n => n.connected)) || radios[0] || null
    property bool hasWifi: radios.length > 0
    property bool hasBluetooth: !!adapter
    property bool wired: false
    property bool online: false
    onWifiDeviceChanged: resetNetwork()
    Process {
        id: network
        command: [root.desk, "network"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.wired = text.startsWith("wired");
                root.online = text.trim().endsWith("full");
            }
        }
    }
    Process {
        id: monitor
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser { onRead: debounce.restart() }
        onExited: reconnect.restart()
    }
    Timer { id: debounce; interval: 180; onTriggered: network.running = true }
    Timer { id: reconnect; interval: 15000; onTriggered: { monitor.running = true; network.running = true } }
    property bool wifi: Networking.wifiEnabled && !!wifiDevice
    property bool bt: !!adapter && adapter.enabled
    property var ssid: wifiDevice && wifiDevice.networks.values.find(n => n.connected)
    property var battery: UPower.displayDevice
    property var stats: ({})
    property string message: ""
    property var profileNames: ({
            "balanced": "Balanced",
            "power-saver": "Power saver",
            "performance": "Performance"
        })
    property var pendingNetwork: null
    property var passwordNetwork: null
    property var volume: audio ? Math.round(audio.volume * 100) : null
    property bool muted: audio ? audio.muted : false
    property bool active: false
    property bool scanning: false
    onActiveChanged: {
        if (active)
            refresh();
        else {
            message = "";
            resetNetwork();
        }
    }
    function refresh() {
        if (!reader.running)
            reader.running = true;
    }
    function resetNetwork() {
        passwordNetwork = null;
        pendingNetwork = null;
    }
    function selectNetwork(net) {
        root.message = "";
        resetNetwork();
        if (net.connected) {
            net.disconnect();
            return;
        }
        pendingNetwork = net;
        if (!net.known && needsKey(net))
            passwordNetwork = net;
        else
            net.connect();
    }
    function needsKey(net) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(net.security);
    }
    function submit(secret) {
        const net = passwordNetwork;
        if (!net || !secret)
            return;
        message = "";
        passwordNetwork = null;
        net.connectWithPsk(secret);
    }
    function volumeTo(percent) {
        if (!audio)
            return;
        audio.volume = percent / 100;
        audio.muted = false;
    }
    function setSink(node) {
        Pipewire.preferredDefaultAudioSink = node;
    }
    function toggleWifi() {
        resetNetwork();
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }
    function toggleBluetooth() {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }
    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }
    Binding {
        target: root.wifiDevice
        property: "scannerEnabled"
        when: !!root.wifiDevice
        value: root.scanning && root.wifi
    }
    Connections {
        target: root.pendingNetwork
        function onConnectionFailed(reason) {
            if (root.pendingNetwork && root.needsKey(root.pendingNetwork))
                root.passwordNetwork = root.pendingNetwork;
            root.message = "Connection failed";
        }
    }
    property var networks: wifiDevice && wifi ? wifiDevice.networks.values.filter(n => n.name).map(n => ({
                name: n.name,
                active: n.connected,
                object: n,
                busy: n.stateChanging
            })).sort((a, b) => Number(b.active) - Number(a.active)) : []
    property var paired: bt ? adapter.devices.values.filter(d => d.paired).map(d => ({
                name: d.name || d.address,
                active: d.connected,
                object: d
            })) : []
    property var connectedNames: []
    onPairedChanged: {
        const now = paired.filter(d=>d.active).map(d=>d.name)
        connectedNames = connectedNames.filter(name=>now.includes(name))
                         .concat(now.filter(name=>!connectedNames.includes(name)))
    }
    property var outputs: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio).map(n => ({
                name: n.description || n.name,
                active: n === root.sink,
                object: n
            }))
    property var profiles: (stats.profiles || []).map(id => ({
                name: profileNames[id] || id,
                active: stats.profile === id,
                object: id
            }))
    // Only read settings that lack a corresponding reactive service.
    Process {
        id: reader
        command: [root.desk, "settings"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    root.stats = JSON.parse(text);
            }
        }
    }
    Timer {
        interval: root.active ? 2500 : 15000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
