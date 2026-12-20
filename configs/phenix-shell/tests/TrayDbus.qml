import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

ShellRoot {
    id: root
    property int phase: 0

    QsMenuOpener {
        id: menu
        menu: SystemTray.items.values[0]?.menu ?? null
    }
    QsMenuOpener {
        id: destination
        menu: menu.children.values[0] ?? null
    }
    QsMenuOpener {
        id: source
        menu: menu.children.values[1] ?? null
    }

    function labels(opener) {
        return opener.children.values.map(entry => entry?.text ?? "<deleted>").join("|");
    }

    Timer {
        interval: 50
        repeat: true
        running: true
        onTriggered: {
            if (root.phase === 0 && root.labels(destination) === "Existing"
                && root.labels(source) === "Moved|Remaining") {
                root.phase = 1;
                menu.children.values[2].triggered();
            } else if (root.phase === 1 && root.labels(destination) === "Existing|Moved"
                       && root.labels(source) === "Remaining") {
                root.phase = 2;
                destination.children.values[1].triggered();
            } else if (root.phase === 2 && root.labels(destination) === "Confirmed|Existing"
                       && root.labels(source) === "Remaining") {
                console.log("TRAY_DBUS_PASS");
                Qt.quit();
            }
        }
    }

    Timer {
        interval: 12000
        running: true
        onTriggered: {
            console.error("TRAY_DBUS_TIMEOUT", root.phase, root.labels(destination), root.labels(source));
            Qt.quit();
        }
    }
}
