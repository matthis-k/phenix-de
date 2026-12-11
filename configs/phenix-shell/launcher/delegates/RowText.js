.pragma library

function escapeHtml(text) {
    return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

function calculator(title, color) {
    return '<font color="' + String(color) + '"><b>' + escapeHtml(title) + '</b></font>';
}

function highlighted(text, matches, color) {
    if (!matches || matches.length === 0 || !text)
        return text || "";
    const sorted = matches.slice().sort((a,b) => a.start-b.start);
    const merged = [];
    for (const range of sorted) {
        const start = Math.max(0, Math.min(text.length, Number(range.start)));
        const end = Math.max(0, Math.min(text.length, Number(range.end)));
        if (!Number.isFinite(start) || !Number.isFinite(end) || end <= start)
            continue;
        const previous = merged[merged.length-1];
        if (previous && start <= previous.end)
            previous.end = Math.max(previous.end,end);
        else
            merged.push({start:start,end:end});
    }
    let result = "";
    let position = 0;
    for (const range of merged) {
        result += escapeHtml(text.substring(position,range.start));
        result += '<font color="' + String(color) + '">' + escapeHtml(text.substring(range.start,range.end)) + '</font>';
        position = range.end;
    }
    return result + escapeHtml(text.substring(position));
}
