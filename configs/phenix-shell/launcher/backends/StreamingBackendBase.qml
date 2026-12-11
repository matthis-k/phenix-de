import qs.services
import "../logic/DiscoveryLifecycle.js" as Discovery

LauncherBackendBase {
    readonly property var tracer: Logger.scope("launcher.streamingBackend", { category: "launcher" })
    readonly property var prof: Profiler.scope("launcher.streamingBackend", { category: "launcher" })
    id: root

    property string pendingCompositeQuery: ""
    property string compositeQuery: ""
    property var streamItemsById: ({})
    property var streamOrder: []
    readonly property var compositeResults: streamOrder.map(function(id) { return streamItemsById[id]; }).filter(Boolean)

    function _applyStreamUpdate(update) {
        var next = Discovery.apply(root.streamItemsById, root.streamOrder, update, root.streamItemId);
        if (!next.changed) return false;
        root.streamItemsById = next.itemsById;
        root.streamOrder = next.order;
        return true;
    }

    readonly property var applyStreamUpdate: prof.fn("applyStreamUpdate", _applyStreamUpdate)

    function streamItemId(item) {
        return item && (item.id || item.key || (item.metadata && item.metadata.path) || item.title) || "";
    }
}
