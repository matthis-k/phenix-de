import QtQuick
import QtQuick.Controls.Basic
import qs.services
import "logic/" as Logic
import "logic/DebugLogger.js" as DebugLogger

TextField {
    id: root

    required property LauncherController launcherController
    signal closeRequested
    signal activationRequested(bool shift)
    signal alternateInteractionRequested(string keyName, int qtKey)
    placeholderText: qsTr("Search apps, ? for sources")
    text: root.launcherController.query
    color: Config.styling.text0
    placeholderTextColor: Config.styling.placeholderText
    selectedTextColor: Config.styling.selectionText
    selectionColor: Config.styling.selectionBackgroundActive
    font.pixelSize: 18
    implicitHeight: 32

    background: Rectangle {
        color: Config.styling.bg2
        border.color: root.activeFocus ? Config.styling.primaryAccent : Config.styling.bg4
        border.width: 1
        radius: Config.styling.radius
    }

    onTextEdited: root.launcherController.updateQuery(text)

    Keys.onPressed: function(event) {
        if (!handleLauncherKey(event))
            return;
        event.accepted = true;
    }

    function handleLauncherKey(event) {
        DebugLogger.log("key", "pressed", {
            key: event.key,
            text: event.text,
            modifiers: event.modifiers,
            activeNodeKey: root.launcherController.activeNodeKey,
            currentTreeKey: root.launcherController.currentTreeKey,
            selectedIndex: root.launcherController.selectedIndex,
            queryLength: text.length
        });

        if (event.key === Qt.Key_Escape)
            return handleEscapeKey(event);

        if (event.modifiers & Qt.AltModifier)
            return handleAltInteractionKey(event);

        if (event.modifiers & Qt.ControlModifier)
            return handleCtrlKey(event);

        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            root.launcherController.navigation.moveSelection(event.key === Qt.Key_Up ? -1 : 1);
            return true;
        }

        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            return handleActivationKey(event);

        if (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier))
            return handleTabKey(event);

        return false;
    }

    function handleEscapeKey(event) {
        if (text.length > 0) {
            text = "";
            root.launcherController.reset();
        } else {
            root.closeRequested();
        }
        return true;
    }

    function handleActivationKey(event) {
        const shift = !!(event.modifiers & Qt.ShiftModifier);
        const target = root.launcherController.actions.selectedActionTarget();
        DebugLogger.log("activate", "enter", {
            targetId: target ? target.id || target.nodeId || "" : "none",
            targetKind: target ? target.kind || "" : "",
            inTree: root.launcherController.navigation.isInTree(),
            shift: shift
        });

        root.activationRequested(shift);
        return true;
    }

    function handleTabKey(event) {
        root.launcherController.actions.runRecipeSlot("complete");
        return true;
    }

    function handleCtrlKey(event) {
        switch (event.key) {
        case Qt.Key_Down:
        case Qt.Key_N:
        case Qt.Key_J:
            root.launcherController.navigation.moveSelection(1);
            return true;
        case Qt.Key_Up:
        case Qt.Key_P:
        case Qt.Key_K:
            root.launcherController.navigation.moveSelection(-1);
            return true;
        case Qt.Key_H:
            if (root.launcherController.navigation.isInTree())
                root.launcherController.navigation.treeCollapseSelected();
            else
                root.launcherController.navigation.toggleCollapseResultTree();
            return true;
        case Qt.Key_L:
            if (root.launcherController.navigation.isInTree())
                root.launcherController.navigation.treeExpandSelected();
            else
                root.launcherController.navigation.toggleExpandResultTree();
            return true;
        }
        return false;
    }

    function handleAltInteractionKey(event) {
        const keyName = keyNameFromEvent(event);
        if (!keyName)
            return false;

        // Consume the event immediately to prevent the character
        // from being inserted into the search field.
        event.accepted = true;

        const target = root.launcherController.actions.selectedActionTarget();
        const targetId = target ? target.id || target.nodeId || "" : "none";
        const targetKind = target ? target.kind || "" : "";
        DebugLogger.log("alt-interaction", "dispatch", {
            keyName: keyName,
            qtKey: event.key,
            targetId: targetId,
            targetKind: targetKind,
            availableKeys: target ? Object.keys(Logic.RecipeResolver.effectiveInteractions(target)) : []
        });

        root.alternateInteractionRequested(keyName,event.key);
        return true;
    }

    function keyNameFromEvent(event) {
        const map = {};
        map[String(Qt.Key_H)] = "h";
        map[String(Qt.Key_L)] = "l";
        map[String(Qt.Key_M)] = "m";
        map[String(Qt.Key_J)] = "j";
        map[String(Qt.Key_K)] = "k";

        const lower = String.fromCharCode(event.key).toLowerCase();
        if (lower.length === 1)
            return lower;

        return map[String(event.key)] || lower;
    }
}
