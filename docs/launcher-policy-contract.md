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
