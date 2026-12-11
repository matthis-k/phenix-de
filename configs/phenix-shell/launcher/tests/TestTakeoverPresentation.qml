import QtQml
import "../logic/" as Logic

QtObject {
    function runAll() {
        var results = [];
        function check(name, value) { results.push({ name: name, passed: !!value }); }
        var tokens = [{normalized:"audio"}, {normalized:"new"}, {normalized:"window"}];
        var parent = { node: { id: "parent", label: "Audio" }, ownScore: 0.25,
            queryTokens: tokens, tokenFlow: { passed: tokens.slice(1) },
            ownEvidence: [{ tokenIndex: 0 }], children: [] };
        function child(id, score, indexes) {
            return { node: { id: id, label: id, parent: parent.node }, ownScore: score,
                score: score, visible: true, allowed: true, queryTokens: tokens.slice(1),
                ownEvidence: indexes.map(function(i) { return { tokenIndex: i, field: "label" }; }) };
        }
        var a = child("a", 0.82, [0, 1, 1]);
        var b = child("b", 0.80, [0, 1]);
        var partial = child("partial", 0.50, [0, 0, 0]);
        parent.children = [a, b, partial];
        var ctx = { query: { tokens: tokens } };
        var claimA = Logic.TakeoverEngine.childCoversPassedTokens(a, parent, ctx);
        var claimB = Logic.TakeoverEngine.childCoversPassedTokens(b, parent, ctx);
        check("unique-local-residual-coverage", claimA.length === 1 && claimA[0].strength <= 0.8);
        check("partial-evidence-cannot-takeover", Logic.TakeoverEngine.childCoversPassedTokens(partial, parent, ctx).length === 0);
        check("local-token-explicit-claim", Logic.TakeoverEngine.explicitChildToken(a, parent, ctx).length === 1);
        var single = Logic.TakeoverEngine.defaultAcceptPolicy(parent, claimA.concat(claimA), ctx).decision;
        check("duplicate-claims-one-owner", single.representation === "promote-child" && single.childIds.length === 1 && single.selectedOwnerId === "a");
        var group = Logic.TakeoverEngine.defaultAcceptPolicy(parent, claimA.concat(claimB), ctx).decision;
        check("competing-children-stay-grouped", group.ambiguous && group.representation === "nested-group" && group.childIds.length === 2);
        check("ambiguous-group-has-no-default-owner", group.suppressParentActions && group.defaultActionOwnerId === "");
        b.allowed = false;
        var denied = Logic.TakeoverEngine.defaultAcceptPolicy(parent, claimA.concat(claimB), ctx).decision;
        check("disallowed-child-never-takes-over", denied.selectedOwnerId === "a" && denied.childIds.length === 1);
        var root = { kind: "backend", label: "Applications" };
        var namespace = { kind: "group", label: "Applications", parent: root, behavior: {visualRoot:true} };
        var owner = { kind: "item", label: "Aurora Browser", parent: namespace };
        var leaf = { node: { kind: "item", label: "New Window", parent: owner } };
        check("promoted-owner-context", Logic.PresentationContext.visibleBreadcrumbText(leaf, "promoted-child", false, {}) === "Aurora Browser");
        check("projected-owner-context", Logic.PresentationContext.visibleBreadcrumbText({node:owner}, "intent-projection", true, {}) === "Aurora Browser");
        check("nested-child-no-repeated-context", Logic.PresentationContext.visibleBreadcrumbText(leaf, "group-child", false, {}) === "");
        check("ordinary-app-no-generic-root-label", Logic.PresentationContext.visibleBreadcrumbText({node:owner}, "standalone", false, {}) === "");
        var app = {source:"desktop", icon:"web-browser"};
        check("inherited-app-icon-not-repeated", Logic.PresentationContext.nestedIcon(
            {source:"desktop", icon:"web-browser"}, app) === "");
        check("distinct-action-icon-retained", Logic.PresentationContext.nestedIcon(
            {source:"desktop", icon:"window-new"}, app) === "window-new");
        check("control-icon-retained", Logic.PresentationContext.nestedIcon(
            {source:"desktop", icon:"web-browser", control:{kind:"slider"}}, app) === "web-browser");
        return { passed: results.every(function(r) { return r.passed; }), results: results };
    }
}
