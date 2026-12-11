import QtQml
import qs.services

QtObject {
    readonly property var tracer: Logger.scope("launcher.targetResolver", { category: "launcher" })
    readonly property var prof: Profiler.scope("launcher.targetResolver", { category: "launcher" })
    id: root

    property var controller: null

    function selectedActionTarget() {
        if (!root.controller) {
            tracer.trace("selectedActionTarget", function() { return { reason: "no controller" }; });
            return null;
        }

        if (root.controller.currentTreeKey) {
            var treeRow = root.controller.findTreeRowData(root.controller.currentTreeKey);
            if (treeRow) {
                var parent = root.controller.findParentResultByKey(root.controller.currentTreeKey);
                return Object.assign({}, treeRow, {
                    source: treeRow.source || (parent ? parent.source || parent.backendId : ""),
                    category: treeRow.category || (parent ? parent.category : "")
                });
            }
            // The visual tree may not have been materialized yet. Never fall back to its parent.
            return null;
        }
        return root.controller.selectedResult();
    }

    function _activateTreeRowByKey(key, actionId) {
        if (!root.controller) {
            tracer.debug("activateTreeRowByKey", function() { return { key: key, reason: "no controller" }; });
            return false;
        }
        var row = root.controller.findTreeRowData(key);
        if (!row) return false;
        var parent = root.controller.findParentResultByKey(key);
        var target = Object.assign({}, row, {
            source: row.source || (parent ? parent.source || parent.backendId : ""),
            category: row.category || (parent ? parent.category : "")
        });
        if (actionId) {
            var activated = root.controller.activateResultAction(target, actionId);
            return activated;
        }
        if (target.switchActions && root.controller.actions) {
            root.controller.actions.activateWithConfirmation(target, function() {
                return root.controller.actions.executeRecipeSlot(target, "activate");
            });
            return false; // Interactive activation never closes the launcher.
        }
        if (root.controller.actions && typeof root.controller.actions.activateWithConfirmation === "function") {
            return root.controller.actions.activateWithConfirmation(target, function() {
                return root.controller.applyIntent(target, target.enter);
            });
        }
        return root.controller.applyIntent(target, target.enter);
    }

    readonly property var activateTreeRowByKey: prof.fn("activateTreeRowByKey", _activateTreeRowByKey)

    function treeActivateCurrent() {
        if (root.controller && root.controller.currentTreeKey)
            return root.activateTreeRowByKey(root.controller.currentTreeKey, null);
        return false;
    }
}
