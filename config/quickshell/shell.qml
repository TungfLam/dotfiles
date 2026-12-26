import QtQuick
import Quickshell
import Quickshell.Io
import "control"
import "overview"
import "wallpaper"
import "services"

ShellRoot {
    id: shell
    SystemState {
        id: systemState
    }
    Control {
        id: settings
        system: systemState
    }
    Overview {
        id: overviewPanel
    }

    // One owner of the keyboard at a time. IPC also works without a focused app.
    Wallpapers {
        id: gallery
    }
    IpcHandler {
        target: "hybrid"
        function wallpaper(): void {
            if (settings.shown)
                settings.dismiss();
            if (overviewPanel.shown)
                overviewPanel.closeView();
            gallery.toggle();
        }
        function overview(): void {
            if (gallery.shown)
                gallery.dismiss();
            if (settings.shown)
                settings.dismiss();
            overviewPanel.toggle();
        }
        function control(): void {
            if (gallery.shown)
                gallery.dismiss();
            if (overviewPanel.shown)
                overviewPanel.closeView();
            settings.toggle();
        }
    }
}
