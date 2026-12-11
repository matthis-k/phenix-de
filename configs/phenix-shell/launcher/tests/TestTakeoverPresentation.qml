import QtQml
import "../logic/" as Logic
import "../logic/ScopePolicy.js" as ScopePolicy
import "../logic/DiscoveryLifecycle.js" as Discovery
import "../logic/NestedPresentation.js" as Nested
import "../delegates/RowText.js" as RowText
import "../delegates/RowProjection.js" as RowProjection
import "../../animations" as Animations

QtObject {
    property Animations.TransitionListCoordinator transitions: Animations.TransitionListCoordinator {}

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
        var textQuery = Logic.Tokenize.tokenize("aurora browser ");
        var intent = ScopePolicy.boundaryIntent(textQuery);
        check("lossless-tokenization", textQuery.parts.map(function(p) { return p.raw; }).join("") === textQuery.raw);
        check("separator-is-not-match-token", textQuery.tokens.length === 2 && textQuery.parts.length === 4);
        check("boundary-scope-explores", ScopePolicy.resolve("app", {consumed:[{}], passed:[]}, intent, false).mode === "explore");
        check("residual-overrides-boundary", ScopePolicy.resolve("app", {consumed:[{}], passed:[{raw:"new"}]}, intent, false).mode === "refine");
        check("unowned-scope-not-expanded", ScopePolicy.resolve("app", {consumed:[], passed:[]}, intent, false).mode === "match");
        check("no-boundary-retains-subject", ScopePolicy.resolve("app", {consumed:[{}], passed:[]},
            ScopePolicy.boundaryIntent(Logic.Tokenize.tokenize("aurora browser")), false).mode === "match");
        check("path-boundary", ScopePolicy.boundaryIntent(Logic.Tokenize.tokenize("~/Documents/"), {grammar:"path"}).continuation === "requested");
        check("explicit-anchor-explores", ScopePolicy.resolve("home", {passed:[]}, null, true).mode === "explore");
        var keyFor = function(item) { return item.id; };
        var first = Discovery.apply({}, [], {op:"upsert",items:[{id:"one"}],done:false}, keyFor);
        check("incremental-discovery-retains-pending", !Discovery.normalize({op:"upsert",done:false}).done && first.order.length === 1);
        var second = Discovery.apply(first.itemsById, first.order, {op:"batch",items:[{id:"one",value:2},{id:"two"}],done:false}, keyFor);
        check("incremental-upsert-stable-identity", second.order.join(",") === "one,two" && second.itemsById.one.value === 2);
        var removed = Discovery.apply(second.itemsById, second.order, {op:"batch",removedIds:["one"],done:false}, keyFor);
        check("incremental-remove", removed.order.join(",") === "two");
        check("progress-not-result-update", !Discovery.apply(removed.itemsById,removed.order,{op:"progress",done:false},keyFor).changed);
        check("unknown-denominator-stays-unknown", Discovery.progress(null,{found:1,total:null}).total === null);
        check("empty-terminal-completes", Discovery.normalize({op:"complete",done:true,status:"complete"}).done);
        var customContext = {queryIntentPolicies:["custom"], policyResolver:{resolve:function(kind,spec) {
            if (kind === "queryIntent" && spec.name === "custom")
                return {apply:function(q) { return {decision:{continuation:"requested",reason:"custom syntax"}}; }};
            if (kind === "continuation" && spec.name === "custom-scope")
                return {apply:function() { return {decision:{mode:"match",childSelection:"none",expansionPolicy:""}}; }};
            return null;
        }}};
        var customQuery = Logic.ScopeContinuation.interpret(Logic.Tokenize.tokenize("aurora"),customContext);
        check("custom-syntax-policy", customQuery.intent.policy === "custom" && Logic.ScopeContinuation.requested(customQuery));
        check("disabled-syntax-policy-does-not-fallback", !Logic.ScopeContinuation.requested(
            Logic.ScopeContinuation.interpret(textQuery,customContext,[])));
        var customNode = {id:"owner",evaluationProfile:{profile:{continuation:["custom-scope"]}}};
        check("custom-scope-policy-overrides-continuation", Logic.ScopeContinuation.resolve(customNode,
            customQuery,{passed:[],consumed:[{}]},customContext,false).childSelection === "none");
        const leafA = {node:{id:"leafA",kind:"item"},allowed:true,visible:true,score:1,children:[]};
        const leafB = {node:{id:"leafB",kind:"item"},allowed:true,visible:true,score:0.7,children:[]};
        const intermediate = {node:{id:"intermediate",kind:"item"},allowed:true,visible:true,score:1,
            children:[leafA,leafB]};
        const selectA = () => ({mode:"flatten-children",showParent:false,children:[leafA]});
        const promoted = Nested.plan([intermediate],0,3,false,false,selectA);
        check("nested-takeover-promotes-at-same-depth", promoted.length===1 && promoted[0].ev===leafA && promoted[0].depth===1);
        const retained = Nested.plan([intermediate],0,3,false,false,() => ({mode:"nested-group",showParent:true,
            suppressParentActions:true,children:[leafA]}));
        check("nested-group-authoritative-suppression", retained.length===1 && retained[0].options.suppressParentActions
            && retained[0].children.length===1 && retained[0].children[0].ev===leafA);
        const explored = Nested.plan([intermediate],0,3,true,false,selectA);
        check("explicit-nested-browse-is-literal", explored.length===1 && explored[0].children.length===2);
        check("highlight-escaping-and-overlap", RowText.highlighted("<abc&",[{start:0,end:2},{start:1,end:3}],"blue")
            === '<font color="blue">&lt;ab</font>c&amp;');
        const actions = [{id:"open",label:"Open"},{id:"toggle",label:"Toggle",default:true}];
        const controlRow = {id:"child",title:"Child",subtitle:"Parent",switchState:false,
            actions:actions,control:{kind:"slider",value:12,to:100},
            children:[{nodeId:"leaf",title:"Leaf",lazy:true}]};
        const icon = (child,parent) => child.icon || "";
        const projected = RowProjection.buildTreeRows([controlRow],{title:"Parent"},icon);
        check("projection-prefers-default-action", RowProjection.defaultAction(controlRow) === actions[1]
            && projected[0].defaultActionLabel === "Toggle");
        check("projection-hides-action-hint",
            RowProjection.defaultActionLabel({actions:actions,display:{showActionHint:false}}) === "");
        check("projection-preserves-switch-and-nested-identity",
            projected[0].hasSwitchActions && projected[0].subtitle === ""
            && projected[0].rows[0].key === "leaf" && projected[0].rows[0].rows.length === 0);
        const liveUpdate = Object.assign({}, controlRow,{switchState:true,
            control:Object.assign({},controlRow.control,{value:24})});
        const updated = RowProjection.buildTreeRows([liveUpdate],{title:"Parent"},icon);
        check("projection-live-update-retains-structure",
            RowProjection.structureSignature(projected) === RowProjection.structureSignature(updated));
        const newRange = Object.assign({}, liveUpdate,{control:Object.assign({},liveUpdate.control,{to:200})});
        check("projection-range-change-invalidates-structure",
            RowProjection.structureSignature(projected) !== RowProjection.structureSignature(
                RowProjection.buildTreeRows([newRange],{title:"Parent"},icon)));
        // Exercise the real transition owner: resets must cancel pending
        // entry callbacks and cleanup timers, including unusual stable keys.
        transitions.resetModel();
        transitions.rememberRecentlyRemoved("__proto__");
        transitions.queueEntry("old");
        check("transition-key-is-own-entry",
            Object.keys(transitions._recentlyRemovedKeys).indexOf("__proto__") !== -1);
        transitions.resetModel();
        check("transition-reset-cancels-pending-entries",
            Object.keys(transitions._pendingEntryKeys).length === 0);
        check("transition-reset-stops-cleanup",
            !transitions._removedKeyCleanupTimer.running
            && Object.keys(transitions._recentlyRemovedKeys).length === 0);
        transitions.applySnapshot([{key:"a"},{key:"b"}], {queryRevision:2, generation:2, reason:"hard-replace"});
        const staleAccepted = transitions.applySnapshot([{key:"stale"}], {queryRevision:1, generation:1});
        check("transition-stale-snapshot-preserves-current-model",
            staleAccepted === false && transitions.model.count === 2
            && transitions.model.get(0).key === "a");
        transitions.model.setProperty(0, "rank", 1);
        transitions.model.setProperty(1, "rank", 0);
        transitions.recomputeTargets();
        check("transition-target-order-follows-rank",
            transitions.model.get(1).targetY === 0
            && transitions.model.get(0).targetY === transitions.model.get(1).targetHeight);
        transitions.resetModel();
        return { passed: results.every(function(r) { return r.passed; }), results: results };
    }
}
