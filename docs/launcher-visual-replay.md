# Launcher visual verification

Keep the existing QML components, palette, icons, spacing and animation policy.
This harness runs the real launcher, not a recreated web preview. It starts a
private headless Sway compositor, private session bus and temporary HOME/XDG
directories, copies the shell configuration, and replaces only the shell entry
point. Deterministic fixture services replace brightness, audio, power and
switch side effects. The normal launcher action recipes, command executor,
positioned delegates, Qt Quick controls, animation and rendering code remain.

```sh
nix develop .#launcher-visual --command python configs/phenix-shell/launcher/tests/run-launcher-render-tests.py --output /tmp/phenix-visual
nix develop .#launcher-visual --command python configs/phenix-shell/launcher/tests/run-launcher-render-tests.py --width 800 --height 480 --output /tmp/phenix-visual-small
```

The runner uses virtual keyboard and virtual pointer Wayland protocols for
native input; IPC is used only for initial open and observation. It waits for
settled model/geometry rather than relying on a fixed animation delay. It checks
selection, focus, switch state, drag response, geometry, non-overlapping rows,
and repeat screenshots. Every checkpoint has a full PNG, state JSON and a
repeat diff. Failures retain the available screenshot, state and logs.

After a human reviews a successful run, use its directory as a baseline with
`--baseline /path/to/reviewed/run`. Never silently replace the baseline.
Without a reviewed baseline, repeat-image tests establish repeatability, not
visual correctness. The input field is masked in diffs due to the caret.
The default tolerance is 0.1% of pixels with >8 channel difference. Font and
icon theme are pinned for CI. Do not compare screenshots from different
resolutions or graphics backends.

The fixture bypasses external search/ranking and hardware effects intentionally.
It does not prove live PipeWire, brightnessctl, Hyprland focus-grab behaviour,
GPU-driver rendering, or real-device input. Run the existing IPC/determinism
suites separately and follow up on Hyprland with a nested or test session.
The visual replay workflow uploads evidence on both success and failure.

CI produces `contact-sheet.png` and `index.html` from the original screenshots, in addition to the full-resolution PNGs, JSON and diffs. The contact sheet is an overview, not a substitute for inspecting original pixels. Failure artifacts include the last obtainable screenshot and startup logs. No installation on the user's desktop is necessary.

The GPU-less CI runner uses Qt Quick's software scene-graph renderer on the headless Wayland compositor. This captures the native layout and controls, but GPU-only effects are not guaranteed to match a hardware-rendered desktop. Blank screenshots are explicitly rejected.

## Seeded search-policy evaluation

Run with `--suite policies --seed 271828`. The real DesktopAppsBackend consumes
192 synthetic desktop entries with overlapping terms, secondary actions, generic
names and long variants, via its existing fixture port. This is separate from
hand-authored renderer rows. The normal routing/evaluation/ranking/selection and
rendering pipeline runs. Twelve representative app families produce exact,
prefix, uppercase, deletion-typo and secondary-action queries, plus query cycles,
no-match and dense result cases. Full ranking snapshots are diagnostic, not
hard-coded expected order. Exact matches must be retrieved; prefix, case and
secondary action recall have a provisional 75% floor; typo recall is reported
rather than assuming typo tolerance is currently implemented. Seed, corpus,
queries, observed rows and PNGs are uploaded. Multiple seeds run independently
from control replay. Add further domain backend fixtures (network, file, GPU,
etc.) instead of replacing the search engine with fake output.

The settle gate observes the actual card opacity/offset and a stable geometry
fingerprint over 300 ms, so opening animations are not mistaken for pixel drift.
