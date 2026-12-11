import QtQml
import "../" as Launcher
import "../logic/ScopePolicy.js" as ScopePolicy

QtObject {
    Component.onCompleted: {
        Launcher.PolicyRegistry.registerQueryIntent("boundary-continuation", function(query, ctx, args) {
            return { decision: ScopePolicy.boundaryIntent(query, args) };
        });
        Launcher.PolicyRegistry.registerContinuation("owned-scope-continuation", function(input, ctx, args) {
            return { decision: ScopePolicy.resolve(input.node && input.node.id, input.flow,
                input.query && input.query.intent || ScopePolicy.boundaryIntent(input.query), input.anchored) };
        });
        // Expansion consumes semantic intent only; lexical scoring remains
        // authoritative for choosing matching children.
        Launcher.PolicyRegistry.registerExpand("expand-scoped-continuation", function(ev, ctx, args) {
            var scope = ev.scopeContinuation;
            if (!scope || scope.childSelection === "none" || !ev.children || !ev.children.length) return null;
            return { decision: { expand: true, includeAllChildren: scope.childSelection === "all",
                minScore: scope.mode === "explore" ? 0 : 0.02, promoteSingleResidual: scope.mode === "refine",
                childFilter: scope.mode === "refine" ? "residual-evidence" : null },
                priority: 100, reasons: [{code:"scope_continuation", text:scope.reason}] };
        });
    }
}
