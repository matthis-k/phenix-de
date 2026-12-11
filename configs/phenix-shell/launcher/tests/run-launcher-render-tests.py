#!/usr/bin/env python3
"""Replay real Wayland input against the production QML launcher with fixture services."""
import argparse
import html
import json
import os
import random
from pathlib import Path
import shutil
import signal
import subprocess as sp
import tempfile
import time

from PIL import Image, ImageChops, ImageDraw

HERE = Path(__file__).resolve().parent
SHELL = HERE.parent.parent


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def wait_for(predicate, label, timeout=12):
    deadline = time.monotonic() + timeout
    last = None
    while time.monotonic() < deadline:
        try:
            last = predicate()
            if last:
                return last
        except (OSError, ValueError, sp.SubprocessError):
            pass
        time.sleep(0.06)
    raise RuntimeError(f"Timed out: {label}; last={last}")


class Replay:
    def __init__(self, args, work):
        self.args = args
        self.work = work
        self.output = args.output.resolve()
        self.output.mkdir(parents=True, exist_ok=True)
        self.processes = []
        self.env = os.environ.copy()
        for key in ("WAYLAND_DISPLAY", "DISPLAY", "SWAYSOCK", "HYPRLAND_INSTANCE_SIGNATURE",
                    "DBUS_SESSION_BUS_ADDRESS"):
            self.env.pop(key, None)
        for key, name in (("XDG_RUNTIME_DIR", "runtime"), ("XDG_CONFIG_HOME", "config"),
                          ("XDG_CACHE_HOME", "cache"), ("XDG_STATE_HOME", "state"),
                          ("XDG_DATA_HOME", "data"), ("HOME", "home")):
            directory = work / name
            directory.mkdir(mode=0o700)
            self.env[key] = str(directory)
        self.env.update(WLR_BACKENDS="headless", WLR_LIBINPUT_NO_DEVICES="1",
                        WLR_HEADLESS_OUTPUTS="1", WLR_RENDERER="pixman",
                        QT_QPA_PLATFORM="wayland", QT_QUICK_BACKEND="software",
                        LIBGL_ALWAYS_SOFTWARE="1", QT_SCALE_FACTOR="1",
                        QT_FONT_DPI="96", QS_ICON_THEME="Adwaita",
                        PHENIX_SHELL_TEST_MODE="1", PHENIX_DEV="0", LC_ALL="C.UTF-8")
        # Existing desktop backend consumes this inventory through TestMode,
        # not through the hand-authored control row fixture.
        inventory = work / "desktop-inventory.json"
        self.inventory = self.make_inventory(args.seed)
        inventory.write_text(json.dumps(self.inventory, indent=2))
        shutil.copyfile(inventory, self.output / "desktop-inventory.json")
        self.env.update(PHENIX_SHELL_DESKTOP_FIXTURE=str(inventory), QML_XHR_ALLOW_FILE_READ="1")
        self.file_root = work / "file-fixture"
        for relative in ("Documents/Subfolder/diagram.png", "Documents/Subfolder/deep/preview.PNG",
                         "Documents/Subfolder/document A.pdf", "Documents/Other/outside.png",
                         "Docs/Unrelated/ignored.png", "Documents/Document A.txt"):
            file = self.file_root / relative
            file.parent.mkdir(parents=True, exist_ok=True)
            file.touch()
        self.env.update(PHENIX_SHELL_FILE_ROOT=str(self.file_root), PHENIX_SHELL_FILE_TEST_DELAY_MS="1900")
        self.config = work / "quickshell"
        shutil.copytree(SHELL, self.config)
        entry = SHELL / "workbench.qml" if args.suite == "components" else HERE / "VisualReplayShell.qml.in"
        shutil.copyfile(entry, self.config / "shell.qml")
        self.report = {"resolution": [args.width, args.height], "suite": args.suite,
                       "seed": args.seed, "captures": [], "checks": [], "policy_trials": []}

    @staticmethod
    def make_inventory(seed):
        rng = random.Random(seed)
        # Representative desktop names, shared tokens, secondary actions, long
        # labels and near-duplicates. No real user inventory or executable.
        families = [
            ("Aurora Browser", "Web browser", "web-browser", ["New Window", "Private Window", "New Profile"]),
            ("Nimbus Terminal", "Terminal emulator", "utilities-terminal", ["New Window", "New Tab"]),
            ("Atlas Files", "File manager", "system-file-manager", ["New Window", "Home Folder"]),
            ("Vector Studio", "Graphics editor", "applications-graphics", ["New Drawing", "Open Recent"]),
            ("Orbit Music", "Music player", "multimedia-player", ["Play", "Next Track"]),
            ("Harbor Mail", "Mail client", "internet-mail", ["Compose Message", "New Window"]),
            ("Quartz Editor", "Text editor", "accessories-text-editor", ["New Document", "Open Recent"]),
            ("Echo Recorder", "Audio recorder", "audio-input-microphone", ["New Recording", "Open Folder"]),
            ("Lumen Photos", "Image viewer", "image-x-generic", ["Import Photos", "Slideshow"]),
            ("Delta Monitor", "System monitor", "utilities-system-monitor", ["Processes", "Resources"]),
            ("Cobalt Notes", "Notebook", "accessories-text-editor", ["New Note", "Search Notes"]),
            ("Sable Settings", "System settings", "preferences-system", ["Network Settings", "Display Settings"]),
        ]
        apps = []
        for name, generic, icon, actions in families:
            for variant in ["", " Beta", " Developer Edition", " Portable", " Workspace", " Classic"]:
                full = name + variant
                apps.append({"name": full, "desktopName": full.lower().replace(" ", "-") + ".desktop",
                             "genericName": generic, "comment": f"{generic} — {full}",
                             "icon": icon, "categories": ["Utility"],
                             "actions": [{"id": a.lower().replace(" ", "-"), "name": a,
                                          "icon": icon} for a in actions]})
        for i in range(120):
            kind = rng.choice(["Network", "Audio", "Display", "File", "System", "Workspace", "Media", "Developer"])
            name = f"{kind} {rng.choice(['Inspector', 'Manager', 'Tools', 'Viewer', 'Utility'])} {i + 1}"
            apps.append({"name": name, "desktopName": f"tool-{i}.desktop",
                         "genericName": f"{kind} utility", "icon": "applications-system",
                         "actions": [{"id": "settings", "name": "Settings"},
                                     {"id": "new-window", "name": "New Window"}]})
        rng.shuffle(apps)
        return apps

    def command(self, *args, timeout=15):
        result = sp.run(args, env=self.env, text=True, timeout=timeout, capture_output=True)
        if result.returncode:
            raise sp.CalledProcessError(result.returncode, args, output=result.stdout, stderr=result.stderr)
        return result.stdout.strip()

    def start_process(self, name, *args):
        log = (self.output / (name + ".log")).open("w")
        try:
            proc = sp.Popen(args, env=self.env, stdout=log, stderr=sp.STDOUT, start_new_session=True)
        finally:
            log.close()
        self.processes.append(proc)
        return proc

    def start(self):
        require(os.geteuid() != 0, "Sway must run as an unprivileged user")
        self.report["quickshell"] = {
            "resolved": str(Path(shutil.which("quickshell")).resolve()),
            "version": self.command("quickshell", "--version"),
        }
        require("0.3.2" in self.report["quickshell"]["version"], "Expected Quickshell 0.3.2")
        # A private bus and runtime directory prevent touching the user's desktop.
        bus_socket = Path(self.env["XDG_RUNTIME_DIR"]) / "bus"
        self.env["DBUS_SESSION_BUS_ADDRESS"] = f"unix:path={bus_socket}"
        bus_config = self.work / "bus.conf"
        bus_config.write_text(
            '<busconfig><type>session</type><listen>' + self.env["DBUS_SESSION_BUS_ADDRESS"]
            + '</listen><auth>EXTERNAL</auth><policy context="default">'
            + '<allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/>'
            + '</policy></busconfig>'
        )
        bus = self.start_process("dbus", "dbus-daemon", "--nofork", "--config-file=" + str(bus_config))
        def bus_ready():
            require(bus.poll() is None, "Private D-Bus exited; inspect dbus.log")
            return bus_socket.exists()
        wait_for(bus_ready, "private session bus")
        cfg = self.work / "sway.conf"
        cfg.write_text(f"output * resolution {self.args.width}x{self.args.height} scale 1\n"
                       "default_border none\nfocus_follows_mouse no\n")
        sway = self.start_process("sway", "sway", "--unsupported-gpu", "-c", str(cfg))
        runtime = Path(self.env["XDG_RUNTIME_DIR"])

        def sockets():
            require(sway.poll() is None, "Sway exited; inspect sway.log")
            displays = [p for p in runtime.glob("wayland-*") if not p.name.endswith(".lock")]
            ipc = list(runtime.glob("sway-ipc.*.sock"))
            return (displays[0], ipc[0]) if displays and ipc else None

        display, sock = wait_for(sockets, "headless compositor")
        self.env["WAYLAND_DISPLAY"] = display.name
        self.env["SWAYSOCK"] = str(sock)
        def ready_output():
            require(sway.poll() is None, "Sway exited; inspect sway.log")
            output = json.loads(self.command("swaymsg", "-s", str(sock), "-r", "-t", "get_outputs", timeout=4))
            if len(output) != 1:
                return None
            rect = output[0]["rect"]
            return output if rect["width"] == self.args.width and rect["height"] == self.args.height else None
        output = wait_for(ready_output, "configured headless output", timeout=30)
        self.output_name = output[0]["name"]
        protocol = Path(self.command("pkg-config", "--variable=pkgdatadir", "wlr-protocols"))
        xml = protocol / "unstable" / "wlr-virtual-pointer-unstable-v1.xml"
        header = self.work / "virtual-pointer-client.h"
        code = self.work / "virtual-pointer-protocol.c"
        self.command("wayland-scanner", "client-header", str(xml), str(header))
        self.command("wayland-scanner", "private-code", str(xml), str(code))
        flags = self.command("pkg-config", "--cflags", "--libs", "wayland-client").split()
        self.pointer = self.work / "pointer"
        self.command("cc", "-Wall", "-Wextra", "-Werror", "-I", str(self.work),
                     str(HERE / "virtual-pointer.c"), str(code), "-o", str(self.pointer), *flags)
        shell = self.start_process("quickshell", "quickshell", "-p", str(self.config))
        def ready():
            require(shell.poll() is None, "Quickshell exited; inspect quickshell.log")
            return self.state().get("testMode")
        wait_for(ready, "test launcher IPC", timeout=30)
        self.interact("open")
        if self.args.suite != "components":
            self.settle("")

    def ipc(self, method, *args):
        return json.loads(self.command("quickshell", "-p", str(self.config), "ipc", "call",
                                       "visualReplay", method, *args, timeout=4))

    def interact(self, action, **args):
        data = self.ipc("interact", json.dumps({"action": action, "visual": True, **args}))
        require(data.get("ok"), f"IPC failed: {data}")
        return data["after"]

    def state(self):
        return self.interact("state")

    def settle(self, query):
        previous = None
        stable_since = None
        def settled():
            nonlocal previous, stable_since
            s = self.state()
            v = s["visual"]
            if s["query"] != query or s["modelBusy"] or not s["revealed"]:
                return None
            card = v["card"]
            if abs(card.get("opacity", 0) - 1) > 0.002 or abs(card.get("revealOffset", 1)) > 0.05:
                return None
            if len(v["items"]) != s["resultsCount"]:
                return None
            if any(i["phase"] != "live" or abs(i["y"] - i["targetY"]) > 1
                   or abs(i["height"] - i["targetHeight"]) > 1 for i in v["items"]):
                return None
            fingerprint = json.dumps({
                "card": v["card"], "input": v["input"], "frame": v["resultsFrame"],
                "list": v["resultsList"], "items": v["items"], "controls": v["controls"]
            }, sort_keys=True)
            now = time.monotonic()
            if fingerprint != previous:
                previous, stable_since = fingerprint, now
                return None
            return s if now - stable_since >= 0.30 else None
        return wait_for(settled, f"settled {query!r}")

    def key(self, *keys):
        self.command("wtype", "-s", "100", *keys)

    def query(self, text):
        self.key("-M", "ctrl", "-k", "a", "-m", "ctrl", "-k", "BackSpace")
        if text:
            self.key("--", text)
        return self.settle(text)

    def control(self, key, query):
        state = self.settle(query)
        for item in state["visual"]["controls"]:
            if item["key"] == "fixture:" + key:
                return item
        raise AssertionError(f"Missing control {key}")

    def click(self, item, fraction=0.5, end=None):
        x = round(item["x"] + item["width"] * fraction)
        y = round(item["y"] + item["height"] / 2)
        args = [str(self.pointer), str(self.args.width), str(self.args.height), str(x), str(y)]
        if end is not None:
            args += [str(round(item["x"] + item["width"] * end)), str(y)]
        self.command(*args)

    def check(self, name, condition):
        self.report["checks"].append({"name": name, "passed": bool(condition)})
        require(condition, name)

    def geometry(self, state, name):
        v = state["visual"]
        c = v["card"]
        self.check(name + ":card-within-screen", c["x"] >= -1 and c["y"] >= -1
                   and c["x"] + c["width"] <= self.args.width + 1
                   and c["y"] + c["height"] <= self.args.height + 1)
        keys = [i["key"] for i in v["items"]]
        self.check(name + ":unique-live-keys", len(keys) == len(set(keys)))
        sorted_rows = sorted(v["items"], key=lambda i: i["y"])
        self.check(name + ":no-overlap", all(a["y"] + a["height"] <= b["y"] + 1
                   for a, b in zip(sorted_rows, sorted_rows[1:])))
        for item in v["controls"]:
            r = item["row"]
            self.check(name + ":" + item["key"] + ":control-in-row",
                       item["width"] > 0 and item["height"] > 0 and item["x"] >= r["x"] - 1
                       and item["y"] >= r["y"] - 1 and item["x"] + item["width"] <= r["x"] + r["width"] + 1
                       and item["y"] + item["height"] <= r["y"] + r["height"] + 1)

    def screenshot(self, path):
        self.command("grim", "-o", self.output_name, str(path))

    def compare(self, name, image, reference, state):
        actual, expected = Image.open(image).convert("RGB"), Image.open(reference).convert("RGB")
        self.check(name + ":same-size", actual.size == expected.size)
        diff = ImageChops.difference(actual, expected)
        # Exclude only the text-input box (blinking cursor), not the result rows.
        c, i = state["visual"]["card"], state["visual"]["input"]
        x, y = round(i["x"]), round(i["y"])
        ImageDraw.Draw(diff).rectangle((x, y, x + round(i["width"]), y + round(i["height"])), fill=(0, 0, 0))
        channels = diff.split()
        maximum = ImageChops.lighter(ImageChops.lighter(channels[0], channels[1]), channels[2])
        changed = sum(maximum.histogram()[9:])
        fraction = changed / (actual.width * actual.height)
        diff.point(lambda p: min(255, p * 4)).save(self.output / (name + "-diff.png"))
        self.report["captures"][-1][name + "_changed_fraction"] = fraction
        self.check(name + ":pixel-diff", fraction <= self.args.tolerance)

    def capture(self, name, query):
        state = self.settle(query)
        image = self.output / (name + ".png")
        self.screenshot(image)
        (self.output / (name + ".json")).write_text(json.dumps(state, indent=2))
        self.report["captures"].append({"name": name, "png": image.name, "state": name + ".json"})
        self.geometry(state, name)
        # A blank Wayland output can otherwise pass all model/geometry checks.
        with Image.open(image) as rendered:
            c = state["visual"]["card"]
            crop = rendered.convert("RGB").crop((round(c["x"]), round(c["y"]),
                round(c["x"] + c["width"]), round(c["y"] + c["height"])))
            extrema = crop.getextrema()
            self.check(name + ":nonblank-render", any(hi - lo >= 16 for lo, hi in extrema))
            if self.args.suite == "policies":
                # In the pinned desktop fixture, pure magenta checkerboards
                # are failed icon-provider placeholders, not theme colors.
                placeholder_pixels = sum(count for count, (r, g, b) in crop.getcolors(crop.width * crop.height)
                                         if r >= 180 and b >= 180 and g <= 20 and abs(r - b) <= 10)
                self.report["captures"][-1]["placeholder_pixels"] = placeholder_pixels
                self.check(name + ":no-missing-icon-placeholder", placeholder_pixels < 20)
        time.sleep(0.35)
        repeat = self.output / (name + "-repeat.png")
        self.screenshot(repeat)
        self.compare(name + "-repeat", image, repeat, state)
        if self.args.baseline:
            reference = self.args.baseline / image.name
            require(reference.is_file(), f"Missing reviewed baseline: {reference}")
            self.compare(name + "-baseline", image, reference, state)
        return state

    def policy_search(self, query):
        # Semantic input is intentional for the broad policy sweep. Separate
        # scenarios still use native input to test the UI event path.
        self.interact("setQuery", query=query)
        return self.settle(query)

    @staticmethod
    def signature(state):
        return [(r["key"], r["placement"], r["depth"]) for r in state["rows"]]

    def policy_trial(self, query, expected, kind, app=None):
        s = self.policy_search(query)
        keys = [r["key"] for r in s["rows"]]
        self.check("policy:unique:" + query, len(keys) == len(set(keys)))
        self.check("policy:selection:" + query, not s["selectedKey"] or s["selectedKey"] in keys)
        match = any(expected.casefold() in
                    (r["title"] + " " + (r.get("subtitle") or "") + " " + " ".join(map(str, r.get("path") or []))).casefold()
                    for r in s["rows"])
        if kind == "secondary" and app:
            # Text alone is insufficient: action must belong to the intended app.
            match = any(r["title"].casefold() == expected.casefold()
                        and (r.get("actionPayload") or {}).get("entryId") == app["desktopName"]
                        for r in s["rows"])
        record = {"query": query, "kind": kind, "expected": expected,
                  "retrieved": match, "rows": s["rows"]}
        if not match and app:
            owner = "desktop:apps:" + app["desktopName"].removesuffix(".desktop").replace("-", "_")
            node_ids = [owner]
            if kind == "secondary":
                node_ids += [owner + ":" + a["id"] for a in app["actions"] if a["name"] == expected]
            record["traces"] = {}
            for node_id in node_ids:
                try:
                    record["traces"][node_id] = self.ipc("policyTrace", json.dumps({
                        "query": query, "nodeId": node_id, "trace": True
                    }))
                except (ValueError, sp.SubprocessError) as error:
                    record["traces"][node_id] = {"error": str(error)}
        self.report["policy_trials"].append(record)
        return s, match

    def run_files(self):
        require(self.ipc("fileMode").get("ok"), "File mode unavailable")
        self.settle("")
        self.interact("setQuery", query="~ docs subfolder .png")
        def partial():
            state = self.state()
            if not state["loading"]:
                return None
            keys = {r["key"] for r in state["rows"] if r["title"] == "diagram.png"}
            visible = any(item["key"] in keys and item["opacity"] >= 0.9 and item["height"] >= 35
                          for item in state["visual"]["items"])
            return state if visible else None
        first = wait_for(partial, "first file result while search is pending")
        self.check("files:live-first-result", first["loading"])
        progress = next(p for p in first["discoveryProgress"] if p["backendId"] == "files")
        self.check("files:unknown-total", progress["total"] is None and progress["visitedEntries"] > 0)
        self.screenshot(self.output / "files-live.png")
        self.report["captures"].append({"name":"files-live","png":"files-live.png"})
        (self.output / "files-live.json").write_text(json.dumps(first, indent=2))
        done = self.capture("files-01-scoped-png", "~ docs subfolder .png")
        self.check("files:progressive-directory-claims", {r["title"] for r in done["rows"]} == {"diagram.png", "preview.PNG"})
        self.check("files:completion-clears-loading", not done["loading"])
        self.check("files:stable-selection", first["selectedKey"] == done["selectedKey"])
        self.interact("setQuery", query="~/Documents/")
        browse = self.capture("files-02-direct-browse", "~/Documents/")
        self.check("files:direct-only", {r["title"] for r in browse["rows"]} == {"Subfolder","Other","Document A.txt"})
        self.check("files:directory-default-is-browse", all(
            r["defaultAction"] == "browse" for r in browse["rows"] if r["title"] in ("Subfolder","Other")))
        self.interact("setQuery", query="~/Documents/document A")
        named = self.capture("files-03-name-with-space", "~/Documents/document A")
        self.check("files:literal-space-filename", {r["title"] for r in named["rows"]} == {"document A.pdf","Document A.txt"})
        self.interact("setQuery", query="~ docs subfolder .png")
        wait_for(partial, "pending generation before cancellation")
        self.interact("setQuery", query="~/Documents/no-such-file-zz")
        empty = self.capture("files-04-cancelled-old-generation", "~/Documents/no-such-file-zz")
        self.check("files:cancelled-generation-not-republished", not empty["rows"])
        time.sleep(1.5)
        self.check("files:late-result-rejected", not self.state()["rows"])
        self.interact("setQuery", query="@file")
        home = self.capture("files-05-prefix-root", "@file")
        self.check("files:empty-prefix-root", {r["title"] for r in home["rows"]} == {"Documents","Docs"})
        self.interact("setQuery", query="~")
        bare = self.capture("files-06-home-anchor", "~")
        self.check("files:bare-home-browse", {r["title"] for r in bare["rows"]} == {"Documents","Docs"})
        self.interact("setQuery", query="~ docs subfolder ")
        sub = self.capture("files-07-continue-directory", "~ docs subfolder ")
        self.check("files:trailing-boundary-browses-subfolder", {"diagram.png","deep","document A.pdf"}.issubset({r["title"] for r in sub["rows"]}))

    def run_policies(self):
        require(self.ipc("policyMode").get("ok"), "Policy mode unavailable")
        invariants = self.ipc("takeoverInvariants")
        self.report["takeover_invariants"] = invariants
        for result in invariants["results"]:
            self.check("takeover:" + result["name"], result["passed"])
        self.settle("")
        rng = random.Random(self.args.seed)
        base_apps = [a for a in self.inventory if a["name"] in
                     {"Aurora Browser", "Nimbus Terminal", "Atlas Files", "Vector Studio",
                      "Orbit Music", "Harbor Mail", "Quartz Editor", "Echo Recorder",
                      "Lumen Photos", "Delta Monitor", "Cobalt Notes", "Sable Settings"}]
        rng.shuffle(base_apps)
        counts = {kind: [0, 0] for kind in ("exact", "prefix", "case", "typo", "secondary")}
        for app in base_apps:
            name = app["name"]
            token = name.split()[0]
            typo_at = rng.randrange(1, len(token) - 1)
            typo = token[:typo_at] + token[typo_at + 1:]
            action = rng.choice(app["actions"])["name"]
            queries = [(name, name, "exact"), (token[:max(3, len(token)-2)], token, "prefix"),
                       (name.upper(), name, "case"), (typo, token, "typo"),
                       (token + " " + action, action, "secondary")]
            for query, expected, kind in queries:
                state, matched = self.policy_trial(query, expected, kind, app)
                if kind == "exact":
                    self.check("policy:exact-top:" + name,
                               bool(state["rows"]) and state["rows"][0]["title"] == name)
                counts[kind][0] += int(matched)
                counts[kind][1] += 1
            first = self.policy_search(name)
            self.policy_search(token + " ")
            again = self.policy_search(name)
            self.check("policy:type-cycle:" + name, self.signature(first) == self.signature(again))
        self.report["policy_recall"] = {k: {"matched": v[0], "total": v[1]} for k, v in counts.items()}
        # Save useful evidence before gating aggregate quality, even when a
        # ranking policy regresses.
        self.capture("policy-01-ambiguous", self.policy_search("window")["query"])
        family = self.policy_search("aurora")
        self.capture("policy-02-app-family", family["query"])
        self.check("policy:independent-application-variants", len({
            row["actionPayload"]["entryId"] for row in family["rows"]
            if row.get("actionPayload") and row["actionPayload"].get("entryId", "").startswith("aurora-browser")
        }) == 6)
        self.check("policy:collection-is-not-an-action-group",
                   not any(row["title"] == "Applications" for row in family["rows"]))
        self.capture("policy-03-secondary", self.policy_search("aurora private")["query"])
        ambiguous = self.policy_search("Aurora Browser New")
        self.capture("policy-03c-ambiguous-children", ambiguous["query"])
        # A context-only parent must not become the selected executable row
        # while its TreeView is being created/reordered.
        selectable = [r for r in ambiguous["rows"] if r.get("selectable")]
        self.check("policy:ambiguous-selectable-child", bool(selectable))
        self.check("policy:ambiguous-selection-is-executable-child",
                   any(r["key"] == ambiguous["selectedKey"] and r.get("actionPayload")
                       for r in selectable))
        self.check("policy:ambiguous-child-group", any(
            row["title"] == "Aurora Browser" and row["placement"] == "nested-group"
            and not row.get("actionPayload") for row in ambiguous["rows"]))
        for row in ambiguous["rows"]:
            path = row.get("path") or []
            self.check("policy:nonduplicated-breadcrumb:" + row["key"],
                       all(a != b for a, b in zip(path, path[1:])))
        child = self.policy_search("private window")
        self.check("policy:child-without-parent-query",
                   any(r["title"] == "Private Window" for r in child["rows"]))
        self.capture("policy-03a-child-only", child["query"])
        self.check("policy:child-only-owner-context", all(
            row.get("breadcrumbText") and "Aurora Browser" in row["breadcrumbText"]
            for row in child["rows"] if row["title"] == "Private Window"))
        exact_action = self.policy_search("Aurora Browser Private Window")
        self.capture("policy-03d-full-owner-and-action", exact_action["query"])
        self.check("policy:complete-owner-action", any(
            row["title"] == "Private Window" and (row.get("actionPayload") or {}).get("entryId") == "aurora-browser.desktop"
            and (row.get("actionPayload") or {}).get("actionId") == "private-window"
            for row in exact_action["rows"]))
        unmatched = self.policy_search("Aurora Browser zzzzz")
        self.capture("policy-03e-unmatched-residual", unmatched["query"])
        self.check("policy:unmatched-residual-no-implicit-owner-action",
                   not any((row.get("actionPayload") or {}).get("entryId") == "aurora-browser.desktop"
                           for row in unmatched["rows"]))
        expanded = self.policy_search("Aurora Browser ")
        self.check("policy:trailing-space-expands",
                   any(r["title"] == "Private Window" for r in expanded["rows"]))
        self.capture("policy-03b-trailing-space", expanded["query"])
        dense = self.policy_search("system")
        self.capture("policy-04-large-results", dense["query"])
        self.check("policy:dense-collection-preserves-independent-results", dense["resultsCount"] >= 8)
        final = self.policy_search("zzzz-nonexistent-9834")
        self.check("policy:unrelated-no-results", final["resultsCount"] == 0)
        self.capture("policy-05-no-match", final["query"])
        # No exact ranking snapshots. Enforce strong match retrieval and report
        # weaker typo tolerance separately until the existing policy is reviewed.
        failures = []
        for kind in ("exact", "prefix", "case", "secondary"):
            hits, total = counts[kind]
            passed = hits >= (total if kind == "exact" else round(total * 0.75))
            self.report["checks"].append({"name": "policy:recall:" + kind, "passed": passed})
            if not passed:
                failures.append(f"{kind} {hits}/{total}")
        require(not failures, "Policy recall below floor: " + ", ".join(failures))

    def run_components(self):
        import sys
        sys.path.insert(0,str(SHELL / "components/workbench"))
        from matrix import pairwise, exhaustive
        catalog = self.ipc("catalog")
        if self.args.story:
            catalog = [story for story in catalog if story["id"] == self.args.story]
            require(catalog, "Unknown component story")
        self.report["catalog"] = catalog
        self.report["component_cases"] = []
        self.report["scenario_failures"] = []
        definitions={story["id"]:story for story in catalog}
        def select(story, props=None):
            state = self.interact("select",story=story,properties=props or {})
            require(state["ready"],f"{story}: {state}")
            return state
        def snapshot(name, state=None):
            time.sleep(0.30)
            state = self.state()
            image = self.output / (name + ".png")
            self.screenshot(image)
            with Image.open(image) as rendered:
                g=state["geometry"]
                if g and g["visible"]:
                    sample=rendered.convert("RGB").crop((round(g["x"]),round(g["y"]),round(g["x"]+g["width"]),round(g["y"]+g["height"])))
                    sample.save(self.output/(name+"-widget.png"))
                    placeholder=sum(r>=180 and b>=180 and g<=20 and abs(r-b)<=10 for r,g,b in sample.getdata())
                    self.check(name+":no-placeholder",placeholder<20)
                    # Contained controls may paint focus/AA one pixel
                    # outside their nominal geometry, but labels must not.
                    if definitions[state["story"]].get("contained") and not state["properties"].get("_toolTipShown"):
                        rgb=rendered.convert("RGB")
                        x,y,w,h=[round(g[k]) for k in ("x","y","width","height")]
                        left,top,right,bottom=x-12,y-12,x+w+12,y+h+12
                        if left>=0 and top>=0 and right<rgb.width and bottom<rgb.height:
                            background=rgb.getpixel((left,top))
                            outside=0
                            for px in range(left,right):
                                for py in range(top,bottom):
                                    if x-2<=px<x+w+2 and y-2<=py<y+h+2: continue
                                    pixel=rgb.getpixel((px,py))
                                    if max(abs(a-b) for a,b in zip(pixel,background))>35:
                                        outside+=1
                            self.check(name+":no-paint-overflow",outside<12)
            (self.output / (name+".json")).write_text(json.dumps(state,indent=2))
            self.report["captures"].append({"name":name,"png":image.name,"state":name+".json"})
            return state
        def geometry_ok(state):
            g, stage = state["geometry"], state["stage"]
            return g and g["width"] > 0 and g["height"] > 0 and g["x"] >= stage["x"] - 1 and g["y"] >= stage["y"] - 1 and g["x"]+g["width"] <= stage["x"]+stage["width"]+1 and g["y"]+g["height"] <= stage["y"]+stage["height"]+1
        for story in catalog:
            sid = story["id"]
            variants = exhaustive(story["axes"]) if self.args.matrix == "exhaustive" else pairwise(story["axes"],self.args.seed)
            snapshot(sid+"-default",select(sid))
            variants += [preset["properties"] for preset in story.get("presets",[])]
            for i, props in enumerate(variants):
                state = select(sid,props)
                case = f"{sid}-{self.args.matrix}-{i:02}"
                # Assert the real component received each authored property.
                self.check(case+":properties",all(state["properties"].get(key)==value for key,value in props.items()))
                if sid=="icon":
                    expected=min(props["width"],props["height"],props["implicitSize"])
                    self.check(case+":aspect-size",state["properties"]["renderedSize"]==expected)
                if sid=="slider":
                    self.check(case+":full-track",state["properties"]["trackThickness"]>=28)
                    self.check(case+":single-grip",state["properties"]["indicatorLength"]>=state["properties"]["trackThickness"]-2)
                    metrics=state["properties"]
                    self.check(case+":track-gap",metrics["leadingLength"]+metrics["trailingLength"]+metrics["indicatorThickness"]<=metrics["axisExtent"]+0.01)
                    self.check(case+":grip-protrudes",metrics["indicatorLength"]>metrics["bodyThickness"])
                if not (sid=="badge" and props.get("text")==""):
                    state = self.state()
                    self.check(case+":geometry",geometry_ok(state))
                for name,target in state["targets"].items():
                    if target["visible"]:
                        g=state["geometry"]
                        self.check(case+":target:"+name,
                            target["width"]>0 and target["height"]>0
                            and target["x"]>=g["x"]-1 and target["y"]>=g["y"]-1
                            and target["x"]+target["width"]<=g["x"]+g["width"]+1
                            and target["y"]+target["height"]<=g["y"]+g["height"]+1)
                self.report["component_cases"].append({"story":sid,"properties":props,"name":case})
                snapshot(case)
                # Behavior is checked for the declared property combinations,
                # not just for the default story.
                interaction = story.get("interaction")
                if interaction:
                    before = self.state()
                    self.click(before["geometry"])
                    after = self.state()
                    enabled = before["properties"].get("enabled",True)
                    if interaction=="button":
                        self.check(case+":click",after["events"]["clicked"]==int(enabled))
                    elif interaction=="switch":
                        self.check(case+":toggle",after["properties"]["checked"]==(not before["properties"]["checked"] if enabled else before["properties"]["checked"]))
                    elif interaction=="confirm":
                        self.check(case+":arm",after["properties"]["confirming"]==enabled and after["events"]["confirmed"]==0)
                        if enabled:
                            self.key("-k","Escape")
                            self.check(case+":cancel",not self.state()["properties"]["confirming"])
                    elif interaction=="legend":
                        self.check(case+":legend",after["properties"]["effectiveChecked"]==(not before["properties"]["effectiveChecked"] if enabled else before["properties"]["effectiveChecked"]))
        for story in catalog:
            for scenario in story.get("scenarios",[]):
                prefix = story["id"]+"-"+scenario["id"]
                try:
                    select(story["id"],scenario.get("properties"))
                    remembered = {}
                    # Raw step captures deliberately do not wait for animations
                    # or change scenario timing (e.g. confirmation timeouts).
                    sequence = self.output / "steps" / prefix
                    sequence.mkdir(parents=True,exist_ok=True)
                    frames = []
                    def record_step(index, description):
                        name=f"{index:02d}"
                        self.screenshot(sequence/(name+".png"))
                        (sequence/(name+".json")).write_text(json.dumps(self.state(),indent=2))
                        frames.append({"step":index,"description":description,"image":name+".png","state":name+".json"})
                        (sequence/"index.json").write_text(json.dumps(frames,indent=2))
                    record_step(0,{"op":"initial"})
                    def read(state,path):
                        for key in path.split("."):
                            state=state[key]
                        return state
                    for index,step in enumerate(scenario["steps"]):
                        op=step["op"]
                        state=self.state()
                        target=state["targets"][step["target"]] if "target" in step else state["geometry"]
                        label=f"{prefix}:{index}:{op}"
                        if op=="click":
                            self.click(target,step.get("fraction",0.5))
                        elif op=="drag":
                            self.click(target,step["from"],step["to"])
                        elif op=="key":
                            self.key("-k",step["key"])
                        elif op=="edit":
                            self.interact("edit",property=step["property"],value=step["value"])
                        elif op=="capture":
                            snapshot(prefix+"-"+step["name"])
                        elif op=="remember":
                            remembered[step["name"]]=read(state,step["path"])
                        elif op=="hover":
                            g=target
                            args=[str(self.pointer),str(self.args.width),str(self.args.height),
                                  str(round(g["x"]+g["width"]/2)),str(round(g["y"]+g["height"]/2)),"hover"]
                            with sp.Popen(args,env=self.env) as pointer:
                                try:
                                    def hover_ready():
                                        hover_state=self.state()
                                        self.report.setdefault("hover_samples",[]).append({
                                            "properties":hover_state["properties"],"stage":hover_state["stage"]})
                                        return read(hover_state,step["path"]) is True
                                    wait_for(hover_ready,label,timeout=2.8)
                                    snapshot(prefix+"-"+step.get("capture","hover"))
                                finally:
                                    pointer.wait(timeout=5)
                            self.check(label+":native-motion",pointer.returncode==0)
                        elif op=="expect":
                            def matches():
                                actual=read(self.state(),step["path"])
                                return (("equals" not in step or actual==step["equals"])
                                    and ("minimum" not in step or actual>=step["minimum"])
                                    and ("maximum" not in step or actual<=step["maximum"])
                                    and ("fromRemembered" not in step or actual==remembered[step["fromRemembered"]]+step.get("delta",0))
                                    and ("differentFrom" not in step or actual!=remembered[step["differentFrom"]]))
                            wait_for(matches,label,timeout=4)
                            self.check(label,True)
                        else:
                            raise AssertionError("Unknown story operation "+op)
                        record_step(index+1,step)
                except Exception as error:
                    self.report["scenario_failures"].append({"scenario":prefix,"error":str(error),"state":self.state()})
                    self.report["checks"].append({"name":prefix,"passed":False})
                    try:
                        snapshot(prefix+"-failure")
                    except Exception:
                        pass
        self.check_component_logs()
        require(not self.report["scenario_failures"],f"Component scenarios failed: {self.report['scenario_failures']}")

    def check_component_logs(self):
        log=(self.output/"quickshell.log").read_text(errors="replace")
        errors=[line for line in log.splitlines() if any(marker in line for marker in ("TypeError:", "ReferenceError:", "Binding loop detected", "Cannot assign to", "is not a type"))]
        self.report["qml_errors"]=errors
        self.check("components:no-qml-runtime-errors",not errors)

    def run(self):
        self.start()
        if self.args.suite == "components":
            self.run_components()
            return
        if self.args.suite == "policies":
            self.run_policies()
            return
        if self.args.suite == "files":
            self.run_files()
            return
        self.capture("01-empty", "")
        self.query("controls")
        self.capture("02-controls", "controls")
        self.query("volume")
        self.capture("03-volume-before", "volume")
        self.key("-M", "alt", "-k", "l", "-m", "alt")
        wait_for(lambda: self.control("volume", "volume")["value"] == 70, "keyboard volume increase")
        self.click(self.control("volume", "volume"), 0.45, 0.85)
        wait_for(lambda: self.control("volume", "volume")["value"] >= 105, "real pointer slider drag")
        self.check("slider-keeps-open", self.state()["visible"])
        before = self.control("volume", "volume")["value"]
        self.key("-M", "alt", "-k", "h", "-m", "alt")
        wait_for(lambda: self.control("volume", "volume")["value"] == before - 5,
                 "keyboard adjustment after pointer drag")
        self.check("slider-keyboard-continuity", self.state()["visible"])
        self.capture("04-volume-drag", "volume")
        self.query("wifi")
        self.click(self.control("wifi", "wifi"))
        wait_for(lambda: self.control("wifi", "wifi")["value"] is False, "switch pointer toggle")
        self.check("switch-keeps-open", self.state()["visible"])
        self.capture("05a-switch-off", "wifi")
        self.key("-k", "Return")
        wait_for(lambda: self.control("wifi", "wifi")["value"] is True, "switch Enter toggle")
        self.capture("05-switch", "wifi")
        self.query("power")
        self.capture("06-nested-power", "power")
        self.click(self.control("profile", "power"), 0.9)
        wait_for(lambda: self.control("profile", "power")["value"] == 2, "nested power profile click")
        self.capture("06a-nested-power-changed", "power")
        # Actual backspace/typing causes insert/remove/reorder animations, not a model-only test.
        self.query("controls")
        self.key("-k", "BackSpace", "-s", "20", "s", "-k", "BackSpace", "-s", "20", "s")
        self.capture("07-reordered", "controls")
        self.query("volume")
        original = self.settle("volume")
        self.interact("setLayout",preset="bottom")
        bottom = self.capture("07a-layout-bottom","volume")
        self.check("layout:bottom-position",bottom["visual"]["input"]["y"] >= bottom["visual"]["resultsFrame"]["y"]+bottom["visual"]["resultsFrame"]["height"]-1)
        self.check("layout:preserve-selection-bottom",bottom["selectedKey"]==original["selectedKey"] and bottom["queryRevision"]==original["queryRevision"])
        self.check("layout:focus-bottom",bottom["visual"]["inputLocalFocus"] and
                   (not original["visual"]["inputFocused"] or bottom["visual"]["inputFocused"]))
        self.interact("setLayout",preset="split")
        split = self.capture("07b-layout-split","volume")
        self.check("layout:split-position",split["effectiveLayout"]=="split" and split["visual"]["input"]["x"]+split["visual"]["input"]["width"]<=split["visual"]["resultsFrame"]["x"]+1)
        self.check("layout:preserve-selection-split",split["selectedKey"]==original["selectedKey"] and split["queryRevision"]==original["queryRevision"])
        value_before_split_key = self.control("volume","volume")["value"]
        self.key("-M","alt","-k","h","-m","alt")
        wait_for(lambda:self.control("volume","volume")["value"]==value_before_split_key-5,"split keyboard control")
        self.key("-k","BackSpace")
        wait_for(lambda:self.state()["query"]=="volum","native input after switching layout")
        self.key("-s","20","e")
        self.settle("volume")
        self.interact("setLayout",preset="top")
        top = self.capture("07c-layout-top","volume")
        self.check("layout:top-position",top["visual"]["input"]["y"]+top["visual"]["input"]["height"]<=top["visual"]["resultsFrame"]["y"]+1)
        self.query("no matching fixture")
        self.capture("08-empty-results", "no matching fixture")
        self.report["fixture"] = self.ipc("fixtureState")
        # Follow a real keyboard journey beyond the static capture matrix.
        for query in ("volume", "power"):
            self.key("-k", "Escape")
            self.settle("")
            self.check("explore:escape-clears-query:" + query, self.state()["visible"])
            self.key("-k", "Escape")
            wait_for(lambda: not self.state()["visible"], "Escape dismisses empty launcher")
            self.check("explore:escape-dismisses:" + query, True)
            self.interact("open")
            self.query(query)
            self.check("explore:typing-after-reopen:" + query, self.state()["query"] == query)
        self.capture("09-reopened-power", "power")

    def close(self):
        for proc in reversed(self.processes):
            if proc.poll() is None:
                os.killpg(proc.pid, signal.SIGTERM)
                try:
                    proc.wait(timeout=5)
                except sp.TimeoutExpired:
                    os.killpg(proc.pid, signal.SIGKILL)
                    proc.wait()
        if hasattr(self, "bus_pid"):
            try:
                os.kill(self.bus_pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
        (self.output / "report.json").write_text(json.dumps(self.report, indent=2))
        self.write_gallery()

    def write_gallery(self):
        # Keep the original PNGs; the contact sheet is only an index for review.
        if self.args.suite == "components":
            from sys import path as module_path
            module_path.insert(0,str(SHELL / "components/workbench"))
            from gallery import write_component_gallery
            write_component_gallery(self.output,self.report)
        captures = [(c["name"], self.output / c["png"]) for c in self.report["captures"]]
        failure = self.output / "failure.png"
        if failure.exists():
            captures.append(("failure", failure))
        captures = [(name, path) for name, path in captures if path.is_file()]
        if captures:
            width, height = 640, round(640 * self.args.height / self.args.width)
            sheet = Image.new("RGB", (width * 2, (height + 28) * ((len(captures) + 1) // 2)), "#25252b")
            draw = ImageDraw.Draw(sheet)
            for index, (name, path) in enumerate(captures):
                x, y = index % 2 * width, index // 2 * (height + 28)
                draw.text((x + 8, y + 7), name, fill="white")
                with Image.open(path) as image:
                    sheet.paste(image.convert("RGB").resize((width, height), Image.Resampling.LANCZOS), (x, y + 28))
            sheet.save(self.output / "contact-sheet.png")
        sections = []
        for name, path in captures:
            sections.append(f'<section><h2>{html.escape(name)}</h2><a href="{path.name}">'
                            f'<img src="{path.name}" loading="lazy"></a></section>')
        status = "PASS" if self.report.get("passed") else "FAIL"
        (self.output / "index.html").write_text(
            '<!doctype html><meta charset="utf-8"><title>Launcher rendering review</title>'
            '<style>body{font:16px system-ui;margin:24px;background:#1e1e2e;color:#cdd6f4}'
            'a{color:#89b4fa}img{max-width:100%;height:auto}section{margin-bottom:24px}</style>'
            f'<h1>Native launcher replay — {status}</h1>'
            f'<p>{self.args.width} × {self.args.height} · {len(captures)} captures</p>'
            '<p><a href="report.json">Machine-readable report</a></p>'
            + "".join(sections)
        )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--width", type=int, default=1366)
    parser.add_argument("--height", type=int, default=768)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--suite", choices=["controls", "policies", "files", "components"], default="controls")
    parser.add_argument("--seed", type=int, default=271828)
    parser.add_argument("--story", help="Run one component story (components suite)")
    parser.add_argument("--matrix", choices=["pairwise","exhaustive"],default="pairwise")
    parser.add_argument("--tolerance", type=float, default=0.001)
    args = parser.parse_args()
    require(0 <= args.tolerance <= 1, "Invalid tolerance")
    with tempfile.TemporaryDirectory(prefix="phenix-visual-", dir="/tmp") as work:
        replay = Replay(args, Path(work))
        try:
            replay.run()
            replay.report["passed"] = True
        except Exception as error:
            replay.report["passed"] = False
            replay.report["error"] = str(error)
            if isinstance(error, sp.CalledProcessError):
                replay.report["stderr"] = error.stderr
                replay.report["stdout"] = error.stdout
                print(error.stderr or "", flush=True)
            try:
                replay.screenshot(replay.output / "failure.png")
                (replay.output / "failure.json").write_text(json.dumps(replay.state(), indent=2))
            except Exception:
                pass
            raise
        finally:
            replay.close()
    print(f"PASS: {len(replay.report['checks'])} checks, {len(replay.report['captures'])} captures: {replay.output}")


if __name__ == "__main__":
    main()
