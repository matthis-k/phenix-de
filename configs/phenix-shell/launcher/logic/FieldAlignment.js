.pragma library

// A field keeps its original UTF-16 offsets for QML highlighting. Only
// separators between words are soft. Keep punctuation such as +, # and /.
function key(text) {
    return text.normalize("NFKD").replace(/[\u0300-\u036f]/g, "").replace(/(\S)[\s_-]+(?=[^\s_-])/g, "$1");
}

function queryKey(query) {
    if (/[:/\\|,;]/.test(query.raw || "")) return "";
    return key(query.tokens.map(token => token.normalized).join(" "));
}

function prepare(text) {
    const words = [], offsets = [], ends = [];
    let joined = "";
    const parts = /[^\s_-]+/g;
    let match;
    while ((match = parts.exec(text)) !== null) {
        const start = joined.length;
        let offset = match.index;
        for (const ch of Array.from(match[0])) {
            const folded = ch.normalize("NFKD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
            for (let i = 0; i < folded.length; ++i) {
                offsets.push(offset);
                ends.push(offset + ch.length);
            }
            if (!folded && joined.length > start) ends[ends.length - 1] = offset + ch.length;
            joined += folded;
            offset += ch.length;
        }
        if (joined.length > start) words.push({ start, end: joined.length });
    }
    if (!words.length || /^[-_]|[-_]$/.test(text.trim())) return null;
    return { joined, words, offsets, ends };
}

function ranges(view, start, end, kind) {
    const out = [];
    for (const word of view.words) {
        if (word.start >= end) break;
        if (word.end <= start) continue;
        out.push({ start: view.offsets[Math.max(start, word.start)],
            end: view.ends[Math.min(end, word.end) - 1], kind });
    }
    return out;
}

// At each word boundary retain the cheapest path to each query offset.
// Taking only a prefix of each word prevents reuse of a character. A skipped
// word costs more than skipping the same number of letters within a word.
function prefixes(view, query) {
    if (!view || view.words.length < 2 || query.length < 3 || query.length > 64
            || query.length > view.joined.length || view.joined[0] !== query[0]) return null;
    let states = [{ cost: 0, ranges: [] }];
    let best = null;
    for (let wi = 0; wi < Math.min(view.words.length, 12); ++wi) {
        const word = view.words[wi], length = word.end - word.start;
        const next = [];
        for (let at = 0; at < states.length; ++at) {
            const path = states[at];
            if (!path) continue;
            for (let n = 0; n <= length; ++n) {
                if (n && view.joined[word.start + n - 1] !== query[at + n - 1]) break;
                if (!n && !wi) continue;
                const done = at + n === query.length;
                const cost = path.cost + (done ? 0 : length - n + (n ? 0 : 4));
                const old = done ? best : next[at + n];
                if (!old || cost < old.cost) {
                    const hits = n ? path.ranges.concat([{ start: view.offsets[word.start],
                        end: view.ends[word.start + n - 1], kind: "fuzzy" }]) : path.ranges;
                    const candidate = { cost, ranges: hits };
                    if (done) best = candidate;
                    else next[at + n] = candidate;
                }
                if (done) break;
            }
        }
        states = next;
    }
    if (!best || best.cost > query.length * 2) return null;
    best.score = 0.56 - 0.08 * best.cost / query.length;
    return best;
}

// One insertion, deletion, substitution or adjacent transposition in a word.
// Reject short spelling guesses and compare code points, not UTF-16 halves.
function oneEdit(a, b) {
    if (a === b || Math.min(a.length, b.length) < 4 || Math.abs(a.length - b.length) > 2) return false;
    const x = Array.from(a), y = Array.from(b);
    if (Math.min(x.length, y.length) < 4 || Math.max(x.length, y.length) < 5
            || Math.abs(x.length - y.length) > 1
            || !x.concat(y).every(c => c.toLowerCase() !== c.toUpperCase()))
        return false;
    let i = 0;
    while (i < x.length && x[i] === y[i]) ++i;
    if (x.length !== y.length)
        return x.slice(i + (x.length > y.length ? 1 : 0)).join("")
            === y.slice(i + (y.length > x.length ? 1 : 0)).join("");
    return x.slice(i + 1).join("") === y.slice(i + 1).join("")
        || (x[i] === y[i + 1] && x[i + 1] === y[i] && x.slice(i + 2).join("") === y.slice(i + 2).join(""));
}
