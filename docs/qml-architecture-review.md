# QML architecture review

Baseline: `33679d2f1006543b4fdebd8bb16ac0253d8223a4`. The shell tree contains 311 QML files (~1.52 MB). This first review is a targeted inspection of production controls, launcher delegates, dashboard composition and the existing verification harness, plus a repository-wide diagnostic run. It is not a complete manual review of all 311 files.

## Source hierarchy

Primary: [Qt coding skill](https://doc.qt.io/agentictools/skills/qt-qml/), [Qt review skill](https://doc.qt.io/agentictools/skills/qt-qml-review/), [Qt Quick best practices](https://doc.qt.io/qt-6/qtquick-bestpractices.html), [performance](https://doc.qt.io/qt-6/qtquick-performance.html), [responsive layouts](https://doc.qt.io/qt-6/qtquicklayouts-responsive.html). Secondary: [dabstractor/quickshell-skill](https://github.com/dabstractor/quickshell-skill), [hicham-bouchikhi/quickshell-skills](https://github.com/hicham-bouchikhi/quickshell-skills) for shell-specific conventions, not authority over Qt APIs.

## Policy

- Use native Qt Quick Controls for interaction, explicit Basic styling for customized controls. Do not reproduce pointer/key/focus behavior.
- Keep authoritative model state separate from transient interaction; emit explicit requests, never overwrite a service binding.
- Select a representation at the boundary when topology or responsibilities change. Ordinary sizing, color, focus, enabled and optional text remain bindings. Small mutually exclusive visual layouts use named components, not cross-product boolean APIs.
- Compose with standard layouts; use anchors only outside layout-managed children. Prefer implicit sizes and typed public properties. Avoid indirect context dependencies; use required properties for model roles. No unnecessary Loaders for trivial components; use them for mutually exclusive heavier views and avoid recreating state owners. Avoid technology-preview LayoutItemProxy as a core dependency for now.
- Keep service work outside views, keep hot delegates small, and measure performance with profiler/replay data. Do not equate heuristic lint findings with bugs or automatically rewrite large files.
- Register production widgets and representative composites in the workbench, including rejected requests, state transitions and narrow layouts.

## Initial inspection and prioritized findings

| Domain | Provisional score / 10 | Evidence and priority |
|---|---:|---|
| Component composition | 6.5 | LabeledSlider, AudioLevelSlider, PowerProfileSlider duplicated value synchronization; launcher root and tree delegates each instantiated both slider presentations. First pass consolidates this. |
| Binding/state ownership | 7.0 | Recent fixes for switch rows and graphs are positive; duplicate live row state and UI-owned tree expansion in DefaultResultDelegate still need model ownership review. |
| Layout/responsiveness | 7.0 | Layouts and native narrow fixtures are good; fixed launcher trailing widths and long-label behavior need systematic testing. |
| Type safety and boundaries | 6.0 | Dynamic DTOs in launcher are useful but broad var APIs, large QML logic files and service dependencies in visual delegates weaken tooling and isolation. |
| Performance/instantiation | 6.5 | Native replay and batched graph updates are useful; large delegates and simultaneous hidden controls need scrutiny; no fresh profiler baseline. |
| Verification | 8.5 | 19-story native workbench at two sizes and real input; still no complete live compositor/service or touch/GPU coverage. |

Unweighted provisional review score: 6.9/10. Not a lint score or claim that all files were read. Reassess after whole-tree lint findings and deeper review. The highest-risk large files are Launcher.qml, DefaultResultDelegate.qml, Evaluate.qml, ResultShaping.qml, RenderedRows.qml, SystemStats.qml, and TransitionListCoordinator.qml. Size is a triage signal, not a bug.

## First implementation

- StyledSlider retains native Qt input with a thick track and one slim cross-axis grip, horizontally and vertically. No duplicate tick indicator on the power profile slider.
- ControlledSlider owns the common observation/preview/request protocol. LabeledSlider, InlineValueSlider, AudioLevelSlider and VerticalSlider compose it. The labeled icon sits in a square spanning the entire content column.
- LauncherSliderControl selects only one of plain level, audio/mute, or discrete power-profile representations. Both result delegates use it. Semantic and controller actions remain outside that selector.
- CI runs pinned upstream Qt heuristic lint across the full shell; the report is advisory and separate from native replay. The full Qt review skill's parallel semantic review and qmllint are not implied by that scan. Quickshell's special module environment must be accounted for before enforcing type-level results.

## Whole-tree diagnostic and second pass

Official heuristic linter, pinned revision 6b14b705c2cda548cf7d40d0473320ffea5bb642: 317 files / 40,059 lines / 3,391 candidates. 2,184 JS declaration-style, 523 property-order, 273 dynamic-type and 181 potential binding-overwrite findings; do not treat these as confirmed defects. The remaining 230 include lifecycle, rendering, delegate and style candidates. First slider refactor passed all eight native replay jobs (run 48724089495).

- LauncherSearchField owns keyboard handling with explicit controller and action signals. LauncherLayout defines three small placement presets using a standard GridLayout. The same field and list stay instantiated; no duplicate model, lost input or state reset. Bottom anchors the card to the bottom; split falls back to top below 760 logical pixels. Configure `Config.behaviour.launcherLayout` as top/bottom/split or use launcher interaction IPC `setLayout`. Native control replay tests all three placements and selection preservation.
- Dashboard page wiring now uses declarative bindings in component definitions instead of reflective post-load assignment; preserve existing tab lifetimes for now (no arbitrary state loss from unloading pages).
- Shared ButtonLabel removes identical label layout from ordinary/confirmation buttons. Audio command process creation uses a typed Component rather than runtime QML text. Notification image source is lazy and decode size bounded. Unused compatibility-effects import removed from Hyprland preview; Icon's actual ColorOverlay is intentionally retained until replacement has both GPU and software-rendering evidence.
- Next highest-risk area: derive result and tree row presentations from one typed row model, remove service-specific logic from delegates and simplify the large evaluation/representation pipeline. The wide lint report is a triage queue, not full manual review; live dashboard and audio commands need integration coverage beyond launcher fixtures.

## Cross-shell pass (after 62208f3)

- Root and tree delegates share LauncherControlObservation and RowText; service reads are separated from layout and action dispatch. Keep provider icon semantics explicit. Invalid range handling and nested ownership have synthetic invariants.
- Nested presentation is now planned in shaping, not invented by Engine's row conversion. Literal exploration remains literal; nested refinement uses the same placement policies as root collection, with a bounded structural depth.
- Dashboard severity and section ranking share MetricPresentation; the bar uses the same thresholds algorithm (preserving its existing domain thresholds). SystemStats metric grid, header metric and table row are standalone components; two new workbench stories exercise the latter.
- Animation entry updates are queued once per event turn rather than once per row; reset/hard replacement cancels pending entries and timers, and old rank is captured before mutation. Native replay is the regression check; no claimed frame-time improvement until benchmarked.
- Toggle progress is a derived binding with an animation, not an imperative duplicate of checked state.

Manual review remains incomplete: graph rendering, dashboard service integrations, broad launcher action ownership, and all dynamic DTO boundaries still need deeper inspection. Changes must be verified by native CI before revising scores.

Slider visual revision: inspired by Material 3's separate track segments, thumb-track gap and smaller inner corners (https://m3.material.io/components/sliders/overview and Android SliderDefaults). Preserve Phenix colors and native interaction. Grip is a thin rounded bar spanning slightly more than the thick track; no second indicator. Each native component scenario now writes ordered step screenshots and JSON states under steps/<scenario>/, alongside the settled captures. These are actual input replay frames, not a continuous video; timing-sensitive assertions remain in place.
