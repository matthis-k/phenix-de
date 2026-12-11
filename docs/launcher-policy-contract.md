# Launcher policy contract

Keep the policy architecture. Policies own domain decisions, not QML delegates.
A pipeline stage may reduce policy proposals, but must not silently reinterpret
the selected decision at a later stage.

| Phase | Authority | Invariant |
| --- | --- | --- |
| Candidate retrieval | Search index | A supported lexical match is not excluded merely by duplicate index hits. |
| Evidence | Ordered lexical strategy per field/token | Exact, prefix, compact/acronym, substring, fuzzy are fallbacks; independent semantic evidence and bounded usage/recency are separate. |
| Token ownership | TokenFlow | Consume identity tokens belonging to the owner; pass remaining tokens to children. |
| Scoring | Evidence / Evaluate | Cover the relevant tokens; context and history do not invent identity matches. |
| Representation | ResultShaping | A dominant child may be promoted; ambiguous children remain grouped; trailing space explores children. Explicit nesting/retention decisions are final. |
| Action | Resolved row binding | Slot, subject and executable owner are distinct. Context-only groups must not execute a parent action. |
| Activation | RecipeResolver / CommandExecutor / ActivationGate | Pointer and keyboard use the same commands and the same risk checks. State changes stay open; launching an app may close. |
| Rendering | Delegates / transition coordinator | Render snapshots and stable keys. Do not rank, choose another action or infer service intent. |

## Diagnostics and evaluation

Keep failing seeds, synthetic inventories, visible row DTOs, screenshots and
candidate/evidence/score/policy/decision traces. A no-op policy must appear in
the trace rather than disappearing. Report the first divergent stage and
the competing policy or reducer. Retain multiple passing seeds and known
regression cases. Exact identity, correct action ownership, safe activation,
unique keys and explicit grouping are invariants. General relevance is measured
using recall, rank distributions and query transformations, not an entire
hard-coded ordered list.

## Open boundaries

There are still parallel default-action resolution paths and legacy intent
execution. Audit these against the effective row action before retiring them.
The current candidate cap and fuzzy strategy are performance/recall trade-offs;
measure their effect on larger inventories before changing defaults.
Do not infer universal correctness from desktop-only fixtures: add system,
network, file and service-state fixtures.

## Parent takeover and presentation

- Exact parent identity: render the parent; do not make children independently executable merely because the parent matched.
- Trailing-space browse: retain the parent and expose its available children; do not resolve an arbitrary child.
- Dominant child: promote that child only, or project it into the stable owner slot if configured. Preserve meaningful owner context and actual child action payload.
- Competing supported siblings: retain a context-only parent and group the contenders. No arbitrary default action on the header.
- No owner match: independently matching children may be promoted. Suppressing a parent does not itself make unmatched descendants visible.
- Token evidence indexes are local to the evaluated query; coverage maps to token objects and is counted once per token. Several claims by one child are not sibling ambiguity.
- The visible breadcrumb is separate from semantic ancestry. Do not repeat backend roots, already-visible parent labels or generic action hints in ordinary desktop results.

The initial ambiguity tolerance (0.05 claim strength, 0.06 own score) is a provisional implementation choice, exposed to the takeover policy through its arguments where applicable. Review distributions from seeded runs before tuning.

Collection roots are distinct from an actionable owner with secondary actions.
For example the Applications namespace contains independently ranked apps. Unless
the namespace itself is the requested subject, it is transparent: its children
enter global ranking without competing for a single takeover slot. Mark this
explicitly with `behavior.collectionRoot`; do not infer it from child count.

Nested application actions do not repeat their owner's icon or owner-name subtitle.
Distinct action icons and control icons remain. Missing-icon fallback uses a
known application icon. The pinned screenshot fixture also rejects the magenta
checkerboard placeholder observed in real CI output; this is a fixture-specific
pixel assertion, not a universal prohibition on magenta in user themes.


## Scoped search continuation — architecture target

A separator is syntax, not a presentation decision. A query can request
continuation within a resolved subject. This is shared by desktop actions,
service namespaces, directory paths and explicit backend routing. Keep the
existing policy registry and deterministic reducers; extend the contract
instead of adding independent whitespace branches.

### Boundaries

1. Query parsing preserves raw input, token ranges, separators and explicit
   route syntax. It must not choose expansion, promotion or default actions.
   A syntax policy interprets a boundary as a continuation request, using the
   selected grammar (e.g. space for textual queries, slash for path segments).
2. Routing selects eligible providers; scope resolution/token flow identifies
   the subject and unconsumed terms. An explicit provider prefix can establish
   a root scope even with no remaining terms. An owner name can establish a
   scope only with sufficient identity evidence, not merely descendant score.
3. A scope-continuation policy resolves one structured decision for each
   matched scope. Suggested fields: scopeId, intent (match/explore/refine),
   residualTokens, childSelection (none/all/matching), reason and provenance.
   Exact path resolution and lazy loading are provider responsibilities.
4. Candidate traversal, child evaluation and representation consume that
   decision. They do not inspect literal whitespace or slash characters.
   Takeover remains a separate representation policy: explicit exploration
   retains context; refining may promote a dominant child or group contenders.
5. Delegates render the effective representation and action. No syntax rules
   belong in visual delegates.

Scope resolution can be ambiguous: do not convert the best fuzzy match into
an exclusive scope merely because the user typed a separator. Preserve
independent matching scopes and expose ambiguity rather than inventing intent.
Continuation is a declarative property of the current query, not sticky UI
state or a record of what keys were previously pressed. Removing a boundary
must reverse its effect. A complete child query followed by a boundary may
continue into that child if it has browseable descendants; it must not
automatically expand unrelated siblings.

### Migration audit

- QueryTokenizer currently produces lastTokenEmpty; TokenFlow forwards it.
- IndexBuilder directly uses it to select preview children.
- Evaluate bypasses candidate pruning using its own trailing-browse predicate.
- IntentProjection rejects every query with a trailing space.
- ResultShaping uses an implicit high-priority direct expansion and a separate
  takeover override.
- ExpandRetainPolicies, NestingPolicies and ExpandOnTrailingSpace interpret
  the same syntax independently. Consolidate overlapping registrations and
  remove the implicit bypass after equivalent explicit policy tests pass.
- FileQueryParser independently parses ~, /, file://, @file and mixed queries.
  FilesBackend handles participation and path mode separately. Keep its path
  grammar and path resolution, but emit the shared scope decision; empty
  file-prefix routing, lazy directory children and real file listings need
  end-to-end verification. The existing file fixture bypasses path parsing.
- Evaluation/debug output must expose the syntax evidence, resolved scope,
  selected continuation policy and effective representation.

### Acceptance cases

Parent name (no boundary) yields parent subject; parent plus trailing
boundary explores children; adding a residual token filters children;
removing the boundary restores the previous subject. Partial owner names,
unknown residual tokens, competing siblings, unrelated matching applications,
multiple levels, empty prefix scopes, absolute paths and home-relative paths
need coverage. Literal spaces in filenames must remain valid in the file
grammar. Test the same invariants for synthetic desktop and real isolated
filesystem fixtures, using fixed and seeded variations; never assume that a
passing desktop replay establishes correct file exploration.

This section is an architecture target, not a claim that the migration or
the file-browsing replay is implemented.


## Incremental scoped discovery (design target)

A resolved search scope is independent of the mechanism used to acquire its
contents. For filesystem input `~/Documents/`, browse direct children of the
resolved directory. For `~/Documents/document A`, discover filename matches
recursively within that directory, ranking exact/direct matches above deeper
or weaker matches when supported by evidence. Do not search file contents
unless requested by a distinct policy. Preserve literal spaces in paths and
filenames. Ambiguous path segments remain explicit alternatives.

Use a generic asynchronous discovery lifecycle for all providers (files,
network devices, remote services, etc.). A request has an identity, query
generation and resolved scope. Its ordered events can carry result upserts,
removals, progress and an explicit terminal outcome (complete, cancelled,
failed or limited). Partial updates do not finish the request. Terminal
completion is independent of whether the result set is empty. Progress is
optional provider data: phase, processed count/unit, optional total, and
discovered count. A missing total is not zero and must not imply a percentage.

Filesystem acquisition can initially stream fd output rather than buffer it
until process completion. fd matching output establishes results discovered,
not files scanned or percentage of the tree traversed. For actual visited
entry/directory counters, use an instrumented traversal worker; only show a
determinate percentage if a meaningful denominator is available. Avoid a
pre-scan solely to compute a progress bar. Search budgets, ignore/hidden-file
policy and inaccessible directories must be accounted for; hitting a result
limit is not equivalent to exhaustive completion. No symlink traversal outside
the chosen scope by default.

Publish the first useful results promptly, batch subsequent updates (initial
target 30–80 ms, subject to measurement), retain stable result IDs and preserve
the active selection when rows reorder. Cancel stale generations and discard
their late events. Progress-only events should not trigger a complete
evaluation/ranking pass. Scope-stable enumeration may be reused across
query refinements if complete or explicitly identified as partial; never use
a capped previous match set as the whole search corpus.

Presentation: a small activity indicator next to the active scope, optionally
a count of matches; expose exact counts, visited directories/entries and
elapsed time on focus/hover or details. Keep previously found results usable
during discovery. No fake percentage for an unknown total; no indefinite
spinner after a terminal event.

Migration blockers in the current implementation:
- ProcessBackendBase collects stdout with waitForEnd=true and sends one reset.
- StreamingBackendBase applies reset/clear, but no incremental upsert/remove
  operation despite maintaining stable-ID storage.
- LauncherSearchSession marks every async callback as completed and clears
  pending state; split nonterminal updates from terminal completion.
- FilesBackend caps fd results at five and the test fixture bypasses actual
  discovery; do not describe this as exhaustive scanning or live progress.

Acceptance: isolate a filesystem fixture with nested directories and spaces
in names, deliver a known first result before completion, then additional
results, verify stable selection through reorder, cancel a query mid-scan,
discard late updates, and verify accurate unknown-total progress, empty
completion, failure and limited-result states. Include seeded directory
layouts and native screenshot scenarios.

This section is a design contract, not implemented streaming behavior.

### Implemented continuation and discovery

- `ScopePolicy.js` preserves lexical spans and defines the match/explore/refine contract. `ScopeContinuation.qml` resolves registered `queryIntent` and per-profile `continuation` policies; the selected scope policy supplies its optional expansion policy. Explicitly disabled or unresolved policy plans do not silently restore defaults.
- FileQueryParser chooses the file grammar, supplies the anchored scope and literal segments; the isolated Python discovery worker resolves ordered directory claims, preserves competing scopes, applies suffix/name filters and emits incremental generic discovery events. It honors the selected child-selection mode. Its lexical policies are filesystem-specific, not yet identical to the launcher text-scoring implementation.
- Provider evidence is bound to the exact request and is evaluated only within that provider's declared discovery context. Discovery progress uses stable-ID batches; exact counts are available in the feedback tooltip.
- Directory Enter continues the search (Browse); Open and Copy Path remain explicit actions. The provider supplies its own generic contextLabel instead of the renderer inspecting filename syntax.
- Current explicit safety/latency budgets: 100,000 inspected entries, 8 seconds of cooperative traversal, 128 retained results, 16 competing scopes; recursive fallback for an unresolved directory word is limited to three levels. Hidden entries, symlinks and implicit mount traversal are excluded; no file-content scanning or gitignore integration yet. A limited or inaccessible scan is labelled incomplete rather than exhaustive.
- Native replay runs real isolated directory fixtures at both resolutions, including visible live results, cancellation, literal spaces, root-prefix and continuation browsing. Unit tests cover scope ambiguity, incomplete budgets and provider policy overrides. This is not a benchmark of large real home directories or network mounts.
