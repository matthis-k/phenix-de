#!/usr/bin/env python3
"""Replay real Wayland input against the production QML launcher with fixture services."""
import argparse
import html
import json
import os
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
        self.config = work / "quickshell"
        shutil.copytree(SHELL, self.config)
        shutil.copyfile(HERE / "VisualReplayShell.qml.in", self.config / "shell.qml")
        self.report = {"resolution": [args.width, args.height], "captures": [], "checks": []}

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
        def settled():
            s = self.state()
            v = s["visual"]
            if s["query"] != query or s["modelBusy"] or not s["revealed"]:
                return None
            if len(v["items"]) != s["resultsCount"]:
                return None
            if any(i["phase"] != "live" or abs(i["y"] - i["targetY"]) > 1
                   or abs(i["height"] - i["targetHeight"]) > 1 for i in v["items"]):
                return None
            return s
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
        x, y = round(c["x"] + 8 + i["x"]), round(c["y"] + 8 + i["y"])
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
        time.sleep(0.35)
        repeat = self.output / (name + "-repeat.png")
        self.screenshot(repeat)
        self.compare(name + "-repeat", image, repeat, state)
        if self.args.baseline:
            reference = self.args.baseline / image.name
            require(reference.is_file(), f"Missing reviewed baseline: {reference}")
            self.compare(name + "-baseline", image, reference, state)
        return state

    def run(self):
        self.start()
        self.capture("01-empty", "")
        self.query("controls")
        self.capture("02-controls", "controls")
        self.query("volume")
        self.capture("03-volume-before", "volume")
        self.key("-M", "alt", "-k", "l", "-m", "alt")
        wait_for(lambda: self.control("volume", "volume")["value"] == 70, "keyboard volume increase")
        self.click(self.control("volume", "volume"), 0.45, 0.85)
        wait_for(lambda: self.control("volume", "volume")["value"] >= 105, "real pointer slider drag")
        self.check("slider-keeps-focus-and-open", self.state()["visible"] and self.state()["visual"]["inputFocused"])
        self.capture("04-volume-drag", "volume")
        self.query("wifi")
        self.click(self.control("wifi", "wifi"))
        wait_for(lambda: self.control("wifi", "wifi")["value"] is False, "switch pointer toggle")
        self.check("switch-keeps-focus-and-open", self.state()["visible"] and self.state()["visual"]["inputFocused"])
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
        self.query("no matching fixture")
        self.capture("08-empty-results", "no matching fixture")
        self.report["fixture"] = self.ipc("fixtureState")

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
