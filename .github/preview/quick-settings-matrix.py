#!/usr/bin/env python3
"""Preview-only fixtures. Product Quick Settings pages are not replaced."""
import importlib.util
from pathlib import Path
import re
import sys
import tempfile

base, device_fixture, scenario, output, qs, icons = sys.argv[1:]
base = Path(base)
out = Path(output)
out.mkdir(parents=True, exist_ok=True)

def load(path):
    spec = importlib.util.spec_from_file_location(path.stem, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result

renderer = load(base / "components/tests/render-spacing.py")
devices = load(Path(device_fixture) / "components/tests/render-spacing.py")
populated = scenario in ("wired-media", "portal-pressure")
use_audio = scenario != "offline"
source = devices if populated else renderer
original_add = source.add_preview_data

def set_text(config, path, before, after):
    file = config / path
    file.write_text(renderer.replace_once(file.read_text(), before, after))

def seed(config, temp):
    bin_dir = original_add(config, temp)
    nmcli = bin_dir / "nmcli"
    cmd = nmcli.read_text()
    if scenario == "offline":
        cmd = cmd.replace("networking) echo enabled", "networking) echo disabled")
        cmd = cmd.replace("enabled:enabled", "disabled:disabled")
        cmd = cmd.replace("echo full", "echo none")
        cmd = cmd.replace("wlan0:wifi:connected:192.0.2.10", "wlan0:wifi:unavailable:")
        cmd = re.sub(r"('.*SECURITY d wifi'\))\n.*?\n    ;;", r"\1 :;;", cmd, flags=re.S)
        (bin_dir / "brightnessctl").write_text("#!/bin/sh\nexit 1\n")
        set_text(config,"services/PowerService.qml","isLaptopBattery: true","isLaptopBattery: false")
        notif = config / "services/NotificationCenter.qml"
        raw = notif.read_text()
        start = raw.index("    readonly property var notifications:")
        end = raw.index("    readonly property int count:", start)
        notif.write_text(raw[:start] + "    readonly property var notifications: []\n" + raw[end:])
    if scenario == "portal-pressure":
        cmd = cmd.replace("enabled:disabled", "enabled:enabled")
        cmd = cmd.replace("echo full", "echo portal")
        cmd = cmd.replace("enp3s0:ethernet:connected:192.0.2.42\\nwlan0:wifi:unavailable:\\n",
                          "wlan0:wifi:connected:192.0.2.10\\n")
        cmd = cmd.replace("SECURITY d wifi') :;;", "SECURITY d wifi') echo 'yes:87:5180:Studio:02\\:00\\:00\\:00\\:00\\:01:WPA2';;")
        set_text(config,"services/PowerService.qml","percentage: 0.76","percentage: 0.09")
        set_text(config,"services/NotificationCenter.qml","doNotDisturbEnabled: !toastsEnabled","doNotDisturbEnabled: true")
        stats = config / "services/Stats.qml"
        raw = stats.read_text()
        for key,value in {"cpuPercent":93, "memoryPercent":88, "rootDiskPercent":92,
                          "gpuUtilPercent":84,"gpuVramPercent":90,"gpuAvailable":"true"}.items():
            raw,n = re.subn(r"(property (?:real|bool) " + key + r": )(?:0|false)\b",lambda m:m[1]+str(value),raw)
            assert n == 1, key
        raw = raw.replace("running: true\n        repeat: true","running: false\n        repeat: true")
        stats.write_text(raw)
    nmcli.write_text(cmd)
    if populated:
        file = bin_dir / "nordvpn"
        state = "Connected" if scenario == "wired-media" else "Disconnected"
        file.write_text("#!/bin/sh\ncase \"$1\" in\n"
                        + "status) printf 'Status: " + state + "\\nCountry: Germany\\nCity: Berlin\\nServer: Germany #1\\nTechnology: NORDLYNX\\n';;\n"
                        + "countries) echo 'Germany United_States';;\ngroups) echo 'P2P Dedicated_IP';;\nesac\n")
        file.chmod(0o755)
        player = config / "services/MediaPlayback.qml"
        raw = player.read_text().replace("import Quickshell.Io","import Quickshell.Io\nimport Quickshell.Services.Mpris")
        state = "Playing" if scenario == "wired-media" else "Paused"
        player.write_text(raw.replace(
            "readonly property var players: Media.PrimaryMprisPlayer.players\n    readonly property var primary: Media.PrimaryMprisPlayer.primary",
            """readonly property var players: [previewPlayer]
    readonly property var primary: previewPlayer
    property QtObject previewPlayer: QtObject {
        property string trackTitle: "Northbound"
        property string trackArtist: "Example Artist"
        property string identity: "Preview player"
        property string trackArtUrl: ""
        property string desktopEntry: ""
        property real length: 242
        property real position: 93
        property bool lengthSupported: true
        property bool positionSupported: true
        property bool canSeek: true
        property bool canControl: true
        property bool canGoNext: true
        property bool canGoPrevious: true
        property bool canPlay: true
        property bool canPause: true
        property bool canTogglePlaying: true
        readonly property bool isPlaying: playbackState === MprisPlaybackState.Playing
        property bool shuffleSupported: true
        property bool shuffle: false
        property bool loopSupported: true
        property int loopState: MprisLoopState.None
        property int playbackState: MprisPlaybackState.""" + state + """
    }"""))
    return bin_dir

renderer.add_preview_data = seed
if populated:
    renderer.add_preview_audio = devices.add_preview_audio

# Preserve all production tests except state assertions intentionally varied by a fixture.
with tempfile.TemporaryDirectory() as work:
    shim = Path(work)
    template = (base / "components/tests/SpacingRender.qml.in").read_text()
    if populated:
        template = template.replace("!scan || scan.enabled || scan.opacity >= 1 || scan.mapToItem(item, 0, 0).y > 160",
                                    "!scan || !scan.enabled || BluetoothService.connectedCount !== 2")
    if scenario == "offline":
        template = template.replace("levels.length !== 3 || levels[0] !== NotificationUrgency.Critical\n"
                                    "                            || levels[1] !== NotificationUrgency.Normal || levels[2] !== NotificationUrgency.Low",
                                    "levels.length !== 0")
    # Open the real VPN affordance for a separate pair of screenshots.
    if populated:
        template = template.replace("readonly property var tabs: DashboardPresentation.tabOrder",
                                    'readonly property var tabs: DashboardPresentation.tabOrder.concat(["vpn"])')
        template = template.replace("state.openDashboard(tabs[Math.floor(step / 2)]);",
                                    'const page = tabs[Math.floor(step / 2)];\n'
                                    '            state.openDashboard(page === "vpn" ? "wifi" : page);')
        anchor = '                if (root.tabs[index] === "wifi") {'
        insert = """                if (root.tabs[index] === "vpn" && !root.named(item, "vpnBack")) {
                    const vpn = root.named(item, "vpnOpenDetails");
                    if (!vpn || root.vpnPhase > 0) {
                        console.error("Could not open the VPN view");
                        Qt.exit(1);
                        return;
                    }
                    root.vpnPhase++;
                    input.mouseClick(vpn, vpn.width / 2, vpn.height / 2, Qt.LeftButton, Qt.NoModifier, 5);
                    settle.restart();
                    return;
                }
"""
        template = template.replace("    property int step: 0","    property int step: 0\n    property int vpnPhase: 0")
        template = template.replace(anchor, insert + anchor)
    (shim / "SpacingRender.qml.in").write_text(template)
    renderer.__file__ = str(shim / "render-spacing.py")
    sys.argv[:] = ["render-spacing",str(out),"--source",str(base),"--quickshell",qs,"--icon-root",icons]
    if use_audio:
        sys.argv.append("--audio-fixture")
    renderer.main()
