import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "drag"
import "control"
import "overview"
import "clipboard"
import "capture"
import "wallpaper"
import "services"
import "services/Links.js" as Links

ShellRoot {
    id: shell
    SystemState {
        id: systemState
    }
    // Coalesce radio changes before asking Waybar to fetch fresh labels.
    property string linkState: Links.format("wifi",systemState,1920) + Links.format("bt",systemState,1920)
        + systemState.connectedNames.join("|") + (systemState.ssid?.name || "")
        + Quickshell.screens.map(s => s.name + s.width).join(",")
    onLinkStateChanged: linksChanged.restart()
    Timer {
        id: linksChanged
        interval: 180
        onTriggered: Quickshell.execDetached([systemState.desk, "refresh-links"])
    }
    Control {
        id: settings
        onClipboardRequested: shell.showClipboard()
        system: systemState
    }
    Overview {
        id: overviewPanel
        onClipboardRequested: shell.showClipboard()
    }

    // One owner of the keyboard at a time. IPC also works without a focused app.
    Wallpapers {
        id: gallery
        onClipboardRequested: shell.showClipboard()
    }
    Clipboard {
        id: historyPanel
        onClipboardRequested: historyPanel.toggle()
    }
    LevelOsd { id: levels }
    PowerMenu { id: powerMenu }
    Switcher { id: switcher }
    DragPreview { id: drag }
    Capture { id: selector }
    function closeOthers(keep) {
        for (const panel of [settings,gallery,historyPanel,powerMenu])
            if (panel !== keep && panel.shown) panel.dismiss()
        if (overviewPanel !== keep && overviewPanel.shown) overviewPanel.closeView()
        if (switcher !== keep && switcher.active) switcher.cancel()
        if (drag !== keep && drag.active) drag.cancel()
    }
    function showClipboard() {
        closeOthers(historyPanel)
        historyPanel.toggle()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (drag.active && ["workspacev2","closewindow","openwindow","movewindowv2","configreloaded"].includes(event.name))
                drag.cancel()
            if (event.name !== "custom" || !event.data.startsWith("hybrid:") || selector.active) return
            const [,action,a,b] = event.data.split(":")
            switch (action) {
            case "step":
                if (!switcher.active) shell.closeOthers(switcher)
                switcher.step(Number(a))
                break
            case "commit": switcher.commit(); break
            case "drag": shell.closeOthers(drag); drag.begin(Number(a),Number(b)); break
            case "point": drag.updatePoint(Number(a),Number(b)); break
            case "drop": drag.finish(); break
            case "cancel": switcher.cancel(); drag.cancel(); break
            }
        }
    }
    IpcHandler {
        target: "hybrid"
        function osd(kind: string, percent: int): void {
            levels.display(kind, percent)
        }
        function connection(kind: string, output: string): string {
            const width = Quickshell.screens.find(s=>s.name === output)?.width || 1366
            return Links.format(kind,systemState,width)
        }
        function power(mode: string): void {
            shell.closeOthers(powerMenu)
            powerMenu.open(mode === "shutdown")
        }
        function capture(id: string, snapshot: string): string {
            if (Number(id) <= Date.now()) return "expired"
            shell.closeOthers(selector)
            return selector.open(id, JSON.parse(snapshot))
        }
        function captureState(id: string): string {
            return id === selector.token || id === "current" ? selector.state : "idle"
        }
        function cancelCapture(id: string): void {
            if (selector.token === id) selector.cancel(true)
        }
        function clipboard(): void { shell.showClipboard() }
        function wallpaper(): void { shell.closeOthers(gallery); gallery.toggle() }
        function overview(): void { shell.closeOthers(overviewPanel); overviewPanel.toggle() }
        function control(): void { shell.closeOthers(settings); settings.toggle() }
    }
}
