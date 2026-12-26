import QtQuick
import Quickshell
import Quickshell.Io
import "control"
import "overview"
import "clipboard"
import "capture"
import "wallpaper"
import "services"

ShellRoot {
    id: shell
    SystemState {
        id: systemState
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
    function showClipboard() {
        if (settings.shown)
            settings.dismiss();
        if (gallery.shown)
            gallery.dismiss();
        if (overviewPanel.shown)
            overviewPanel.closeView();
        historyPanel.toggle();
    }
    Capture { id: selector }
    IpcHandler {
        function capture(id: string): string {
            if (Number(id) <= Date.now()) return "expired"
            if (historyPanel.shown) historyPanel.dismiss()
            if (gallery.shown) gallery.dismiss()
            if (settings.shown) settings.dismiss()
            if (overviewPanel.shown) overviewPanel.closeView()
            return selector.open(id)
        }
        function captureState(id: string): string {
            return id === selector.token || id === "current" ? selector.state : "idle"
        }
        function cancelCapture(id: string): void {
            if (selector.token === id) selector.cancel()
        }
        function clipboard(): void {
            shell.showClipboard();
        }
        target: "hybrid"
        function wallpaper(): void {
            if (historyPanel.shown)
                historyPanel.dismiss();
            if (settings.shown)
                settings.dismiss();
            if (overviewPanel.shown)
                overviewPanel.closeView();
            gallery.toggle();
        }
        function overview(): void {
            if (historyPanel.shown)
                historyPanel.dismiss();
            if (gallery.shown)
                gallery.dismiss();
            if (settings.shown)
                settings.dismiss();
            overviewPanel.toggle();
        }
        function control(): void {
            if (historyPanel.shown)
                historyPanel.dismiss();
            if (gallery.shown)
                gallery.dismiss();
            if (overviewPanel.shown)
                overviewPanel.closeView();
            settings.toggle();
        }
    }
}
