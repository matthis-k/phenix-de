import QtQml
import qs.services
import "../logic/"

QtObject {
    readonly property var tracer: Logger.scope("launcher.controlInteraction", { category: "launcher" })
    readonly property var prof: Profiler.scope("launcher.controlInteraction", { category: "launcher" })
    id: root

    property var controller: null
    function _refreshSwitchResult(result, action) {
        var payload = action && action.payload || {};
        var state = action && action.state !== undefined ? action.state : payload.state;
        var previous = result ? result.switchState : undefined;
        if (state === true || state === false) {
            result.switchState = state;
        } else if (action && action.id === "on") {
            result.switchState = true;
        } else if (action && action.id === "off") {
            result.switchState = false;
        } else if (state === null || (action && action.id === "toggle")) {
            result.switchState = result.switchState === true ? false : true;
        }
        tracer.info("refreshSwitchResult", function() { return { resultId: result ? result.id || result.nodeId || "" : "", actionId: action ? action.id || "" : "", payloadState: state, previousState: previous, nextState: result ? result.switchState : undefined }; });
        if (root.controller) {
            var key = result && root.controller.rowKey(result);
            root.controller.navigation.patchRow(key, { switchState: result.switchState });
        }
        if (root.controller && root.controller.fixtureEnvironment)
            return;
        Qt.callLater(function() {
            if (root.controller && typeof root.controller.searchRequested === "function")
                root.controller.searchRequested(root.controller.query, root.controller.generation);
        });
    }

    readonly property var refreshSwitchResult: prof.fn("refreshSwitchResult", _refreshSwitchResult)
}
