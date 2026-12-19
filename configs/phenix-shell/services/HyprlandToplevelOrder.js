.pragma library

const UNKNOWN_COORDINATE = Number.MAX_SAFE_INTEGER;

function toplevelArray(toplevels) {
    if (!toplevels)
        return [];
    if (Array.isArray(toplevels))
        return toplevels.slice();
    if (toplevels.values !== undefined)
        return Array.from(toplevels.values);
    if (typeof toplevels.length === "number")
        return Array.from(toplevels);
    return [];
}

function coordinate(value) {
    if (value === null || value === undefined || value === "")
        return UNKNOWN_COORDINATE;
    const number = Number(value);
    return Number.isFinite(number) ? number : UNKNOWN_COORDINATE;
}

function positionOf(toplevel) {
    return toplevel?.lastIpcObject?.at ?? [];
}

function spatialToplevels(toplevels, position) {
    const entries = toplevelArray(toplevels).map((toplevel, index) => {
        const coordinates = position ? position(toplevel) : positionOf(toplevel);
        const x = coordinate(coordinates?.[0]);
        const y = coordinate(coordinates?.[1]);
        const known = x !== UNKNOWN_COORDINATE && y !== UNKNOWN_COORDINATE;
        return {
            toplevel: toplevel,
            index: index,
            x: known ? x : UNKNOWN_COORDINATE,
            y: known ? y : UNKNOWN_COORDINATE,
            address: String(toplevel?.address ?? "")
        };
    });
    entries.sort((a, b) =>
        a.x - b.x
        || a.y - b.y
        || (a.address < b.address ? -1 : a.address > b.address ? 1 : 0)
        || a.index - b.index);
    return entries.map(entry => entry.toplevel);
}
