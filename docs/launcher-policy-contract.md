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
