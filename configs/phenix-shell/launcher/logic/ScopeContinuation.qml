pragma Singleton
import QtQml
import Quickshell
import "ScopePolicy.js" as ScopePolicy

Singleton {
    function interpret(query, ctx, specs) {
        var selected = ctx && ctx.policyResolver ? PolicyChain.run(specs || ctx.queryIntentPolicies || ["boundary-continuation"], function(name, spec) {
            var policy = PolicyChain.resolvePolicy(ctx, "queryIntent", spec);
            return policy ? policy.apply(query, ctx, spec.args) : null;
        }, "first-wins") : null;
        var intent = selected && selected.decision || ScopePolicy.boundaryIntent(query);
        return Object.assign({}, query, { intent: Object.assign({}, intent,
            { policy: selected && selected.policy || "boundary-continuation" }) });
    }

    function requested(query) {
        var intent = query && query.intent || ScopePolicy.boundaryIntent(query);
        return intent.continuation === "requested";
    }

    function resolve(node, query, flow, ctx, anchored) {
        var input = { node: node, query: query, flow: flow, anchored: !!anchored };
        var profile = node && node.evaluationProfile && node.evaluationProfile.profile || {};
        var names = profile.continuation || ["owned-scope-continuation"];
        var result = ctx && ctx.policyResolver ? PolicyChain.run(names, function(name, spec) {
            var policy = PolicyChain.resolvePolicy(ctx, "continuation", spec);
            return policy ? policy.apply(input, ctx, spec.args) : null;
        }, "first-wins") : null;
        var decision = result && result.decision;
        if (!decision) decision = names.length === 0
            ? ScopePolicy.resolve(node && node.id, { passed: flow && flow.passed || [], consumed: [] }, null, false)
            : ScopePolicy.resolve(node && node.id, flow, query && query.intent || ScopePolicy.boundaryIntent(query), anchored);
        return Object.assign({}, decision, { policy: result && result.policy || (names.length ? "owned-scope-continuation" : "disabled") });
    }

    function forEvaluation(ev, ctx) {
        if (ev && ev.scopeContinuation) return ev.scopeContinuation;
        return resolve(ev && ev.node, ctx && ctx.query, ev && ev.tokenFlow, ctx, false);
    }
}
