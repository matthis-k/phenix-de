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
