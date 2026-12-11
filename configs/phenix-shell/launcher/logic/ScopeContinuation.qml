pragma Singleton
import QtQml
import Quickshell
import "ScopePolicy.js" as ScopePolicy

Singleton {
    function interpret(query, ctx, specs) {
        var names = specs || ctx && ctx.queryIntentPolicies || ["boundary-continuation"];
        var selected = ctx && ctx.policyResolver ? PolicyChain.run(names, function(name, spec) {
            var policy = PolicyChain.resolvePolicy(ctx, "queryIntent", spec);
            return policy ? policy.apply(query, ctx, spec.args) : null;
        }, "first-wins") : null;
        var standaloneDefault = !(ctx && ctx.policyResolver) && names.length > 0;
        var intent = selected && selected.decision || (standaloneDefault
            ? ScopePolicy.boundaryIntent(query, PolicyPlan.compile(names)[0].args)
            : {continuation:"none",reason:"no query intent policy selected"});
        return Object.assign({}, query, { intent: Object.assign({}, intent,
            { policy: selected && selected.policy || (standaloneDefault ? "boundary-continuation" : "none") }) });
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
        var standaloneDefault = !(ctx && ctx.policyResolver) && names.length > 0;
        if (!decision) decision = standaloneDefault
            ? ScopePolicy.resolve(node && node.id, flow, query && query.intent || ScopePolicy.boundaryIntent(query), anchored)
            : ScopePolicy.resolve(node && node.id, { passed: flow && flow.passed || [], consumed: [] }, null, false);
        return Object.assign({}, decision, { policy: result && result.policy || (standaloneDefault ? "owned-scope-continuation" : "none") });
    }

    function forEvaluation(ev, ctx) {
        if (ev && ev.scopeContinuation) return ev.scopeContinuation;
        return resolve(ev && ev.node, ctx && ctx.query, ev && ev.tokenFlow, ctx, false);
    }
}
