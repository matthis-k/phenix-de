.pragma library

// Matches DashboardObservation.Severity: Normal, Notice, Warning, Critical.
function severity(percent, warning, critical) {
    const value = Number(percent || 0);
    if (value >= Number(critical === undefined ? 90 : critical)) return 3;
    if (value >= Number(warning === undefined ? 75 : warning)) return 2;
    return 0;
}

function color(level, normal, palette) {
    switch (level) {
    case 3: return palette.critical;
    case 2: return palette.warning;
    case 1: return palette.primaryAccent;
    default: return normal;
    }
}

function percentColor(percent, normal, warning, critical, palette) {
    return color(severity(percent,warning,critical),normal,palette);
}

function sectionRanks(sections) {
    const sorted = sections.slice().sort((left,right) =>
        Number(right.shown)-Number(left.shown)
        || Number(right.exceptional)-Number(left.exceptional)
        || (left.exceptional && right.exceptional ? right.priority-left.priority : 0)
        || left.order-right.order);
    const ranks = Object.create(null);
    sorted.forEach((section,index)=>ranks[section.key]=index);
    return ranks;
}
