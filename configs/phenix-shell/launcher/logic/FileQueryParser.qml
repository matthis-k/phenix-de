import QtQml
import "ScopePolicy.js" as ScopePolicy

QtObject {
    // Domain grammar: preserve literal path segments (including spaces).
    // Only the scope contract decides explore vs refine.
    function discoveryPlan(raw, home, ctx) {
        var request = String(raw || "");
        var text = request.replace(/^\s+/, "");
        var explicit = /^@files?(?:\s+|$)/.exec(text);
        if (explicit) text = text.slice(explicit[0].length);
        if (text.indexOf("file://") === 0) {
            text = text.slice(7);
            if (text[0] !== "/") return null;
            try { text = decodeURIComponent(text); } catch (e) { return null; }
        }
        var anchor = home, pathSegments = [], terms = [], grammar = "text";
        var mixed = false;
        if (text === "~" || /^~\s/.test(text)) {
            mixed = true;
            text = text.slice(1).replace(/^\s+/, "");
            terms = text.split(/\s+/).filter(Boolean);
        } else if (text.indexOf("~/") === 0 || text[0] === "/") {
            grammar = "path";
            anchor = text[0] === "~" ? home : "/";
            var pieces = text.slice(text[0] === "~" ? 2 : 1).split("/");
            var endsInBoundary = ScopePolicy.boundaryIntent(Tokenize.tokenize(text), {grammar:"path",anchored:true}).continuation === "requested";
            if (!endsInBoundary && pieces.length) {
                var last = pieces.pop();
                if (last) terms = [last];
            }
            pathSegments = pieces.filter(Boolean);
        } else if (explicit) {
            mixed = true;
            terms = text.split(/\s+/).filter(Boolean);
        } else return null;

        var parsed = Tokenize.tokenize(text);
        // Path syntax selects its grammar; the same registered policy interprets it.
        parsed = ScopeContinuation.interpret(parsed, ctx, [["boundary-continuation",{grammar:grammar,anchored:true}]]);
        var residual = terms.map(function(t) { return {raw:t,normalized:t.toLowerCase()}; });
        var scope = ScopeContinuation.resolve({id:anchor}, parsed, {passed:residual,consumed:[]}, ctx, true);
        return { request:request, anchor:anchor, pathSegments:pathSegments, terms:terms,
            mixed:mixed, scope:scope, continuation:ScopeContinuation.requested(parsed),
            maxEntries:100000, maxSeconds:8, maxResults:128, maxScopes:16 };
    }
}
