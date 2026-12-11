// Pure presentation projection. TreeModel owns the projected rows; the
// controller remains authoritative for live values and action dispatch.
function defaultAction(row) {
    const actions = (row && row.actions) || [];
    return actions.find(action => action && action.default) || actions[0] || null;
}

function defaultActionLabel(row) {
    if (!row || (row.display && row.display.showActionHint === false))
        return "";
    const action = defaultAction(row);
    return action ? action.label || "" : "";
}

function hasSwitchActions(row) {
    if (!row)
        return false;
    const switches = row.switchActions;
    if (switches && (switches.on || switches.off || switches.toggle))
        return true;
    if (row.switchState === null || row.switchState === undefined)
        return false;
    return (row.actions || []).some(action => action &&
        (action.id === "on" || action.id === "off" || action.id === "toggle"));
}

function buildTreeRows(children, parent, nestedIcon) {
    const parentTitle = parent.title || "";
    return (children || []).map((child, index) => {
        const row = {
            title: child.title || "",
            subtitle: child.subtitle === parentTitle ? "" : child.subtitle || "",
            icon: nestedIcon(child, parent),
            iconColor: child.iconColor || "",
            labelMatches: child.labelMatches || [],
            subtitleMatches: child.subtitleMatches || [],
            switchState: child.switchState === true,
            hasActions: !!(child.actions && child.actions.length > 0),
            hasSwitchActions: hasSwitchActions(child),
            defaultActionLabel: defaultActionLabel(child),
            executable: !!child.executable,
            key: child.id || child.nodeId || String(index),
            filterable: !!child.filterable,
            lazy: !!child.lazy,
            control: child.control || null,
            alwaysExpanded: child.alwaysExpanded === true,
            presentation: child.presentation || null
        };
        if (child.children && child.children.length > 0)
            row.rows = buildTreeRows(child.children, child, nestedIcon);
        else if (child.lazy)
            row.rows = [];
        return row;
    });
}

function structureSignature(rows) {
    // Live values are obtained from the controller, not the structural model.
    return JSON.stringify(rows, (key, value) =>
        key === "switchState" || key === "value" ? undefined : value);
}
