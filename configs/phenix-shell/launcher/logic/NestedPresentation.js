.pragma library

// Keep explicit browsing literal. Refinement applies the same placement
// decision as root collection; a promoted descendant stays inside its
// already retained ancestor rather than becoming an unrelated root result.
function plan(children, depth, remaining, browse, inheritedBrowse, decide, trace) {
    if (remaining <= 0) return [];
    const rows = [];
    for (const child of children || []) {
        if (!child.allowed || child.node.kind === "backend" ||
                (!browse && !child.visible && child.score < 0.02))
            continue;
        const descendants = child.children || [];
        const blocked = inheritedBrowse && child.node.behavior && child.node.behavior.exploration
            && child.node.behavior.exploration.descend === false;
        const plain = {placement:"group-child",mode:"normal",showParent:false};
        const decision = !browse && !blocked && descendants.length ? decide(child) : plain;
        if (decision !== plain && trace) trace(child, decision);
        const mode = decision.mode;
        const flatten = mode === "flatten-children" || mode === "flatten-all-children";
        const nested = mode === "nested-group";
        const projected = mode === "intent-projection";
        const selected = mode === "normal" ? descendants : decision.children || [];
        const childrenBrowse = browse || !!decision.includeAllChildren;
        const next = blocked || mode === "group" || projected ? []
            : plan(selected, depth+1, remaining-1, childrenBrowse, inheritedBrowse || childrenBrowse, decide, trace);
        if (!flatten || (mode === "flatten-children" && decision.showParent && (child.ownVisible || child.ownScore > 0))) {
            const placement = projected ? "intent-projection" : nested ? "nested-group" : "group-child";
            rows.push({ev:child, depth:depth+1, placement:placement,
                decision:decision, options:{explicitBrowseChild:browse,
                    suppressParentActions:!!decision.suppressParentActions,
                    includeAllChildren:!!decision.includeAllChildren},
                children:flatten ? [] : next});
        }
        if (flatten) {
            // Flatten the selected children at the same visual depth, but
            // consume structural depth so a long chain cannot evade the cap.
            for (const entry of next)
                rows.push(shiftDepth(entry,-1));
        }
    }
    return rows;
}

function shiftDepth(entry, delta) {
    return Object.assign({},entry,{depth:entry.depth+delta,
        children:entry.children.map(child=>shiftDepth(child,delta))});
}
