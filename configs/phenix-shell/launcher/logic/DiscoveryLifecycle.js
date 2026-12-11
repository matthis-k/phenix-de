.pragma library

// Existing one-shot backends publish an array or reset; streaming providers
// declare nonterminal updates explicitly. A terminal event may be empty.
function normalize(update) {
    if (Array.isArray(update)) return {op:"reset", items:update, done:true, status:"complete"};
    if (!update || typeof update !== "object") return {op:"complete", done:true, status:"complete"};
    var event = Object.assign({}, update);
    event.done = update.done !== false;
    if (event.done && !event.status) event.status = "complete";
    return event;
}

function apply(itemsById, order, update, keyFor) {
    var event = normalize(update);
    if (event.op === "progress" || event.op === "complete")
        return {itemsById:itemsById, order:order, changed:false};
    var reset = event.op === "reset" || event.op === "clear";
    var byId = Object.assign(Object.create(null), reset ? {} : itemsById || {});
    var ids = reset ? [] : (order || []).slice();
    var changed = reset;
    (event.removedIds || []).forEach(function(id) {
        if (Object.prototype.hasOwnProperty.call(byId,id)) {
            delete byId[id]; ids = ids.filter(function(key) { return key !== id; }); changed = true;
        }
    });
    if (event.op === "batch" || event.op === "upsert" || event.op === "reset") {
        (event.items || []).forEach(function(item) {
            var id = keyFor(item);
            if (!id) return;
            if (!Object.prototype.hasOwnProperty.call(byId,id)) ids.push(id);
            byId[id] = item; changed = true;
        });
    }
    return {itemsById:byId, order:ids, changed:changed};
}

function progress(previous, next) {
    if (!next) return previous || null;
    // Missing denominator stays unknown. Never synthesize a percent.
    var p = Object.assign({}, previous || {}, next);
    if (!(Number(p.total) > 0)) p.total = null;
    return p;
}
