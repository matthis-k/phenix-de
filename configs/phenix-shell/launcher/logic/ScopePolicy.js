.pragma library

// Lossless lexical spans are independent of the grammar that interprets them.
function lex(raw) {
    var parts = [], re = /[^\s:/\\|,;]+|\s+|[:/\\|,;]/g, m;
    while ((m = re.exec(raw)) !== null) {
        parts.push({ raw: m[0], kind: /^[\s:/\\|,;]/.test(m[0]) ? "separator" : "content",
            start: m.index, end: m.index + m[0].length });
    }
    return parts;
}

function boundaryIntent(query, args) {
    var parts = query && query.parts || [];
    var last = parts[parts.length - 1];
    var grammar = args && args.grammar || "text";
    var anchored = !!(args && args.anchored);
    var boundary = !!(last && last.kind === "separator" &&
        (grammar === "path" ? last.raw === "/" : /^\s+$/.test(last.raw)));
    var hasSubject = (query && query.tokens || []).length > 0 || anchored;
    return { continuation: boundary && hasSubject ? "requested" : "none",
        grammar: grammar, boundary: boundary ? last.raw : "",
        reason: boundary && hasSubject ? "terminal boundary requests continuation" : "no continuation boundary" };
}

// Ownership (token-flow or an explicit provider anchor) and syntax are
// independent inputs. Residual evidence takes precedence over browsing.
function resolve(scopeId, flow, intent, anchored) {
    var residual = flow && flow.passed || [];
    var claims = flow && flow.consumed || [];
    var owned = !!anchored || claims.length > 0;
    var mode = !owned ? "match" : residual.length > 0 ? "refine"
        : (anchored || intent && intent.continuation === "requested") ? "explore" : "match";
    return { scopeId: scopeId || "", owned: owned, mode: mode,
        residualTokens: residual.slice(), childSelection: mode === "explore" ? "all" : mode === "refine" ? "matching" : "none",
        expansionPolicy: mode === "match" ? "" : "expand-scoped-continuation",
        reason: !owned ? "scope has no identity claim" : mode === "refine" ? "owned scope with residual terms"
            : mode === "explore" ? "continue inside owned scope" : "owned scope is the requested subject" };
}
