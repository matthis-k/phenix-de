"""Bounded incremental filesystem discovery; JSONL events, no shell execution.

Syntax and initial scope come from the launcher policy plan. Filesystem-specific
matching and I/O remain here; all result events use the generic discovery
lifecycle. Never follow symlinks or cross a mount during implicit traversal.
"""
import json
import os
import re
import sys
import time
from collections import deque
from dataclasses import dataclass
from difflib import SequenceMatcher


def lexical_score(name, term):
    """First matching lexical strategy. Preserve distinct plausible scopes."""
    name, term = name.casefold(), term.casefold()
    if name == term:
        return 1.0, "exact"
    if name.startswith(term):
        return 0.9, "prefix"
    compact = lambda text: re.sub(r"[^\w]", "", text).replace("_", "")
    n, t = compact(name), compact(term)
    if t and n == t:
        return 0.88, "compact"
    if term in name:
        return 0.8, "substring"
    if len(t) >= 3 and n and n[0] == t[0]:
        it = iter(n)
        if all(any(c == ch for c in it) for ch in t):
            return 0.65, "abbreviation"
        if len(t) >= 4 and abs(len(n) - len(t)) <= 2:
            similarity = SequenceMatcher(None, n, t, autojunk=False).ratio()
            if similarity >= 0.8:
                return similarity * 0.75, "fuzzy"
    return 0.0, "none"


@dataclass(frozen=True)
class Scope:
    path: str
    remaining: tuple
    claims: tuple = ()
    score: float = 1.0


class Discovery:
    def __init__(self, plan, emit):
        self.plan, self.emit = plan, emit
        self.started = self.last_emit = time.monotonic()
        self.entries = self.directories = self.errors = 0
        self.cache, self.results, self.seen = {}, {}, set()
        self.pending, self.removed = {}, set()
        self.limited = False
        self.exhausted = False
        self.phase = "resolve"
        self.active_scope = plan["anchor"]
        self.first_published = False
        self.max_entries = int(plan.get("maxEntries", 100000))
        self.max_seconds = float(plan.get("maxSeconds", 8))
        self.max_results = max(1, int(plan.get("maxResults", 128)))
        self.max_scopes = max(1, int(plan.get("maxScopes", 16)))
        self.delay = max(0, min(2, float(plan.get("testDelay", 0))))
        self.scope_count = 0

    def progress(self):
        return {"phase": self.phase, "activeScope": self.active_scope,
                "visitedEntries": self.entries, "visitedDirectories": self.directories,
                "found": len(self.seen), "retained": len(self.results), "errors": self.errors,
                "total": None, "scopeCount": self.scope_count,
                "elapsedMs": round((time.monotonic() - self.started) * 1000)}

    def flush(self, force=False):
        now = time.monotonic()
        first = bool(self.pending) and not self.first_published
        if not (force or first or now - self.last_emit >= 0.05):
            return
        items = list(self.pending.values())
        self.emit({"op": "batch" if items or self.removed else "progress",
                   "items": items, "removedIds": sorted(self.removed), "done": False,
                   "progress": self.progress()})
        self.pending.clear()
        self.removed.clear()
        self.last_emit = now
        if first:
            self.first_published = True
            if self.delay:
                time.sleep(self.delay)

    def budget(self):
        if self.entries >= self.max_entries or time.monotonic() - self.started >= self.max_seconds:
            self.exhausted = self.limited = True
        return not self.exhausted

    def scan(self, path):
        if path in self.cache:
            return self.cache[path]
        if not self.budget():
            return []
        rows = []
        self.active_scope = path
        try:
            # Explicit root resolution is separate; implicit descent never
            # follows a symlink or crosses into a different mounted filesystem.
            device = os.stat(path, follow_symlinks=False).st_dev
            if os.path.islink(path):
                return []
            with os.scandir(path) as iterator:
                self.directories += 1
                for entry in iterator:
                    if not self.budget():
                        break
                    self.entries += 1
                    if entry.name.startswith(".") or entry.is_symlink():
                        continue
                    try:
                        is_dir = entry.is_dir(follow_symlinks=False)
                        traversable = is_dir and entry.stat(follow_symlinks=False).st_dev == device
                        rows.append((entry.name, entry.path, is_dir, traversable))
                    except OSError:
                        self.errors += 1
                    self.flush()
        except OSError:
            self.errors += 1
        rows.sort(key=lambda r: (r[0].casefold(), r[0]))
        self.cache[path] = rows
        self.flush()
        return rows

    def walk(self, path, max_depth=None):
        todo = deque([(path, 0)])
        while todo and self.budget():
            folder, depth = todo.popleft()
            for row in self.scan(folder):
                yield row, depth
                if row[3] and (max_depth is None or depth < max_depth):
                    todo.append((row[1], depth + 1))

    def resolve_segment(self, scope, term, recursive):
        # Exact explicit segments may include hidden directories and '..'.
        # Symlinks are not followed implicitly.
        exact = os.path.join(scope.path, term)
        if not recursive and os.path.isdir(exact) and not os.path.islink(exact):
            return [(os.path.normpath(exact), 1.0, "exact")]
        direct = []
        for name, path, _, traversable in self.scan(scope.path):
            if traversable:
                score, kind = lexical_score(name, term)
                if score:
                    direct.append((path, score, kind))
        if not direct and recursive:
            # Fuzzy namespace traversal is bounded; final filename discovery
            # below a resolved scope may still traverse its full subtree.
            for (name, path, _, traversable), depth in self.walk(scope.path, 2):
                if depth and traversable:
                    score, kind = lexical_score(name, term)
                    if score:
                        direct.append((path, score * (0.92 ** depth), kind))
        direct.sort(key=lambda item: (-item[1], item[0].casefold(), item[0]))
        if len(direct) > self.max_scopes:
            self.limited = True
        return direct[:self.max_scopes]

    def advance(self, scope, term, recursive):
        return [Scope(path, scope.remaining[1:],
                      scope.claims + ({"term": term, "path": path, "strategy": kind, "score": score},),
                      scope.score * score)
                for path, score, kind in self.resolve_segment(scope, term, recursive)]

    def bound(self, scopes):
        by_key = {}
        for scope in sorted(scopes, key=lambda s: (-len(s.claims), -s.score, s.path, s.remaining)):
            by_key.setdefault((scope.path, scope.remaining), scope)
        if len(by_key) > self.max_scopes:
            self.limited = True
        return list(by_key.values())[:self.max_scopes]

    def resolve(self):
        anchor = os.path.abspath(self.plan["anchor"])
        if not os.path.isdir(anchor) or os.path.islink(anchor):
            raise OSError("Search anchor is not an accessible directory")
        segments = tuple(self.plan.get("pathSegments", []))
        terms = tuple(self.plan.get("terms", []))
        states = [Scope(anchor, segments + terms)]
        for segment in segments:
            states = self.bound([next_scope for scope in states
                                 for next_scope in self.advance(scope, segment, False)])
            if not states:
                return []
        if not self.plan.get("mixed"):
            return states
        active, final = states, []
        while active and self.budget():
            following = []
            for scope in active:
                rest = scope.remaining
                # Last unclosed term is a filename filter, not an automatic
                # directory takeover. A suffix constraint never owns a scope.
                if (not rest or rest[0].startswith(".") or
                        (len(rest) == 1 and not self.plan.get("continuation"))):
                    final.append(scope)
                    continue
                choices = self.advance(scope, rest[0], True)
                if choices:
                    following.extend(choices)
                else:
                    final.append(scope)
            active = self.bound(following)
        return self.bound(final + active)

    def match_file(self, name, is_dir, terms):
        scores = []
        for term in terms:
            if term.startswith(".") and len(term) > 1 and "/" not in term:
                if is_dir or not name.casefold().endswith(term.casefold()):
                    return 0
                scores.append(1.0)
            else:
                score, _ = lexical_score(name, term)
                if not score:
                    return 0
                scores.append(score)
        return sum(scores) / len(scores) if scores else 1.0

    def publish(self, row, depth, scope, score):
        name, path, is_dir, _ = row
        key = "file:" + path
        rank = max(0.25, min(0.99, score * 0.8 + scope.score * 0.16 - min(depth, 12) * 0.015))
        item = {"id": key, "title": name, "metadata": {"path": path, "isDirectory": is_dir,
                "discovery": {"request": self.plan["request"], "scope": scope.path,
                              "claims": list(scope.claims), "residualTerms": list(scope.remaining),
                              "score": rank}}}
        previous = self.results.get(key)
        self.seen.add(key)
        if previous and previous["metadata"]["discovery"]["score"] >= rank:
            return
        self.results[key] = item
        self.pending[key] = item
        self.removed.discard(key)
        if len(self.results) > self.max_results:
            worst = min(self.results, key=lambda k: (self.results[k]["metadata"]["discovery"]["score"], k))
            del self.results[worst]
            self.pending.pop(worst, None)
            self.removed.add(worst)
            self.limited = True
        self.flush()

    def run(self):
        self.flush(force=True)
        status, message = "complete", ""
        try:
            selection = self.plan.get("scope", {}).get("childSelection")
            scopes = [] if selection == "none" else self.resolve()
            self.scope_count = len(scopes)
            self.phase = "discover"
            for scope in scopes:
                if not self.budget():
                    break
                terms = () if selection == "all" else scope.remaining
                rows = self.walk(scope.path) if terms else ((r, 0) for r in self.scan(scope.path))
                for row, depth in rows:
                    score = self.match_file(row[0], row[2], terms)
                    if score:
                        self.publish(row, depth, scope, score)
            if self.limited:
                status, message = "limited", "Discovery or retained-result budget reached"
            elif self.errors:
                status, message = "limited", "Some directories or entries were inaccessible"
        except (OSError, ValueError) as error:
            status, message = "failed", str(error)
        self.flush(force=True)
        self.emit({"op": "complete", "done": True, "status": status,
                   "progress": dict(self.progress(), message=message)})


def main():
    try:
        plan = json.loads(sys.argv[1])
        Discovery(plan, lambda event: print(json.dumps(event, ensure_ascii=True), flush=True)).run()
    except Exception as error:
        print(json.dumps({"op":"complete","done":True,"status":"failed",
                          "progress":{"message":str(error),"total":None}}), flush=True)


if __name__ == "__main__":
    main()
