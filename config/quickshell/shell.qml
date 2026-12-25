import QtQuick
import Quickshell
import Quickshell.Io
import "control"
import "overview"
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
    IpcHandler {
        target: "hybrid"
        function overview(): void {
            if (settings.shown)
                settings.dismiss();
            overviewPanel.toggle();
        }
        function control(): void {
            if (overviewPanel.shown)
                overviewPanel.closeView();
            settings.toggle();
        }
    }
}
