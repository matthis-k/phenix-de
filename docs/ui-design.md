# Phenix shell UI composition contract

This document is the implementation contract for the Quickshell dashboard. It combines the source audit with the composition review.

## Scope

Controls belong to exactly one scope:

1. Dashboard-wide controls live in persistent dashboard chrome.
2. Page controls live in the page header.
3. Section controls live in the section header.
4. Object controls live in the object row.
5. Temporary interaction controls live in an inline interaction tray.

A control must not look local while changing a broader scope.

## Disclosure

A detail arrow always means **show more information about this object**.

- Global detail forces informational detail open.
- A section arrow is used only when the section represents one object.
- Lists of independent objects use row arrows, not another list-level arrow.
- Connection, pairing, password, and confirmation trays are operational state rather than informational detail.
- Local detail state remains stored while global detail is active.

## Composition

Overview exposes primary controls and exceptional state. Dedicated pages own management, history, and diagnostics.

- Quick controls: output, brightness, and an exceptional or expanded microphone.
- Connectivity: current Wi-Fi or wired state and Bluetooth state.
- Power: charge, time estimate, and power profile; history stays on Power & Display.
- Notifications: state and count; the full feed stays on Notifications.
- System health: CPU, RAM, root storage, available GPU, and promoted exceptions.
- Session actions remain last and visually separate destructive actions.

Active objects are not repeated in multiple competing cards. Device pages use one principal scrolling surface.

## Interaction states

Reusable controls provide enabled, hover, focus-visible, pressed, active, disabled, busy, and error states when applicable. Pressed is visually distinct from hover, and focus remains visible on active controls.

Minimum targets:

- 24 × 24 absolute minimum;
- 32 × 32 compact icon action;
- 36 px ordinary row or control;
- 40 px high-consequence action where space permits.

Every pointer action has a keyboard path and an accessible name. Custom content does not remove that requirement.

## Destructive actions

Clear, forget, logout, reboot, shutdown, and comparable actions require a second activation or reliable undo. Confirmation:

- retains focus on the same control;
- times out;
- is cancelled by Escape or focus loss;
- exposes its confirmation state to accessibility.

## Motion

Canonical durations are:

- micro: 100 ms;
- short: 160 ms;
- medium: 220 ms;
- long: 320 ms.

Feature modules do not invent raw transition durations or easings. Enter uses `OutCubic`, exit uses `InCubic`, and layout movement uses `InOutCubic`. Fast-input mode may shorten a transition but cannot reverse its semantic easing.

Motion is interruptible, reversible, and safe at a zero animation multiplier.

## Lifecycle

Signal connections, timers, queued callbacks, and render requests must not survive their visual owner. Dynamic connections are disconnected before destruction, queued rendering is cancelled, and callbacks become harmless while teardown is active.

## Catppuccin depth

Depth remains flat and opaque:

- crust: lowest underlay;
- mantle: persistent chrome;
- base: page canvas;
- surface0: cards;
- surface1: nested or hover state;
- surface2: pressed or strong selection.

Accent colors are semantic rather than decorative. Warning, critical, connected, Bluetooth, and special-mode colors mean the same thing on Overview and dedicated pages.

## Information density and interaction consistency

Phenix Shell keeps its existing compact Catppuccin identity rather than adopting
Canvas's Material components. Share semantic accents and behavior, not identical
widget styling. Prefer a recognizable icon plus a compact state/trend graphic
for monitoring: GPU/CPU load, memory, battery and connectivity. Keep exact
values available on hover or keyboard focus and on detailed pages. Never hide
critical states, unavailable data, or the meaning of an ambiguous icon. Use
labels where recognition otherwise fails. Graphs comparing utilization retain
stable scales, distinguish series without color alone, and disclose units and
time range in detail mode. Missing data must not render as zero.

A status icon opens its corresponding panel on primary activation. A control
inside a panel acts on that control only; it must not also navigate or dismiss
its parent. Search input retains keyboard continuity across pointer controls.
Hover/focus reveals information without side effects; expand/collapse retains
context, and Escape closes the deepest active surface first. Changes to live
values must not rebuild the surrounding layout or move the active target.

Validate these rules using native screenshots, keyboard/pointer replay, dense
inventories, long labels, and narrow layouts. Visual review checks hierarchy,
contrast, clipping and meaningful state differentiation; behavioral assertions
check actual actions. This section describes the target, not a claim that every
existing bar and dashboard module has been migrated.

## Native component workbench

The production component library is `configs/phenix-shell/components/`.
The separate workbench under `components/workbench/` instantiates these actual
QML types and optional small fixture wrappers, without the launcher, bar or
production service graph. It provides component selection, editable property
axes, a centered preview, reset, and observable interaction events.

Local interactive usage from the repository root:

```sh
nix develop .#launcher-visual --command bash configs/phenix-shell/components/workbench/run-workbench.sh
```

Register a new story in StoryCatalog.js: stable id, source URL relative to
workbench/, valid defaults, property axes and observable properties. Prefer
production QML source directly. For required dependencies, use a small fixture
wrapper with deterministic injected data and the real public API; never recreate
the visual component as a test-only replica. Include long/empty labels, disabled,
active, narrow/wide and endpoint values where supported. Property axes represent
valid independent dimensions; correlated inputs require explicit valid presets.

CI runs the independent components suite at both desktop and compact resolutions.
The deterministic seeded pairwise matrix covers every two-axis value combination
without exhaustive Cartesian explosion. Native Wayland pointer and keyboard
checks cover activation, disabled controls, confirmation/cancel/timeout, slider
continuity, switch animation and real legend-series visibility. JSON snapshots
and screenshots are downloadable for each case; runtime QML errors fail the suite.
This is a starting catalog, not proof of coverage of every existing QML widget.

To exhaustively test one component rather than pairwise coverage:

```sh
nix develop .#launcher-visual --command python configs/phenix-shell/launcher/tests/run-launcher-render-tests.py --suite components --story icon-button --matrix exhaustive --output /tmp/phenix-component-review
```

Property combinations also exercise their declared native interaction type.
Each capture includes the full workbench screenshot, cropped real widget, and
JSON state. Missing-icon placeholder pixels fail the suite. A tooltip hover
and exit test exercises the real pointer without invoking internal callbacks.

The interactive command now opens the real `workbench.qml` source entrypoint,
so edits to production widgets can be hot-reloaded without rebuilding the shell.
The CI harness copies that same entrypoint into its isolated config. To run one
widget use `--suite components --story <id>`; its property matrix **and** named
interaction scenarios run, with no other component stories. `ComponentScenarios.js`
describes native click, drag, key, hover, property edits, assertions, and captures
as data. Custom composite stories may expose named QML items via
`workbenchTargets` and scalar/object state through `workbenchObservations`, so
scenarios can test individual child targets instead of rewriting the harness.

The component matrix also checks icon square sizing and visual containment of
buttons (not just outer geometry). Long button labels elide and expose the full
label through their tooltip. Scenario failures are accumulated, with failed
state and screenshots, so one broken interaction cannot hide the others.

### Composite and controlled-widget stories

The workbench can target named children by their stable QML objectName, and
fixtures can expose named targets through workbenchTargets. Every visible target
is checked against its parent widget bounds. Composite scenarios verify exact
request counts, keyboard and pointer parity, disabled inputs, rejected requests,
and externally changed values. A service-bound control must emit a request,
not sever or overwrite its observation binding. The switch-row and labeled
slider fixtures emulate accepting or rejecting service requests without real I/O.
GraphStory uses the real GraphView, Graph, DataCollector and LegendButton with
empty, single-sample, flat and varying deterministic datasets. Correlated detail
states are explicit presets instead of invalid Cartesian combinations.

Component artifacts also contain `components.html`: a grouped, offline index
with cropped production widgets, declared properties, full screenshots and JSON
state. Graph visibility overrides now live in GraphView rather than mutating the
source graph's visible binding. Legends read the same pure visibility snapshot
as the renderer. Source changes and collector revisions trigger redraws.

### Presentation hierarchy

Dashboard sections and navigable headers accept an injectable presentation controller (the production default is DashboardPresentation). Global and inherited detail modes override effective presentation, not local preferences. Adaptive sections do not instantiate hidden domain content, including when forced into detailed mode. The workbench includes nested sections, adaptive telemetry and navigation fixtures. Stable objectName paths identify child controls even when multiple sections contain identically named toggles.
