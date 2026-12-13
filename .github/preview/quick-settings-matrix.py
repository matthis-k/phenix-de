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
original_adapt = renderer.adapt_window

def adapt_wallpaper(path, launcher=False):
    original_adapt(path, launcher)
    if launcher:
        return
    config = path.parents[2]
    backdrop = config / "modules/background/Window.qml"
    qml = renderer.replace_once(backdrop.read_text(), "PanelWindow {", "Rectangle {")
    qml = renderer.replace_once(qml, "    focusable: false\n", "")
    qml = renderer.replace_once(qml, "            source: Config.wallpaper",
                                '            source: Qt.resolvedUrl("../../assets/frontal-phenix-wallpaper.svg")')
    qml, sections = re.subn(r"(?ms)^    (?:anchors|Component\.onCompleted:) \{\n.*?^    \}\n", "", qml)
    assert sections == 2, "expected both Wayland-only blocks"
    backdrop.write_text(qml)
    # Reserve the same top strip as the production window does on Wayland.
    source = path.read_text().replace("        anchors.top: parent.top\n        anchors.bottom: parent.bottom\n        anchors.right: parent.right\n        width: root.targetWidth",
                                      "        anchors.top: parent.top\n        anchors.topMargin: 36\n        anchors.bottom: parent.bottom\n        anchors.right: parent.right\n        width: root.targetWidth")
    path.write_text(source)
    bar = config / "modules/bar/HyprlandWidget.qml"
    raw = bar.read_text().replace("property bool onlyForScreen: true", "property bool onlyForScreen: false")
    raw = raw.replace("HyprlandService.workspacesForScreen(screen, HyprlandService.revision)",
                      '[{id: 1, name: "1", toplevels: []}, {id: 2, name: "2", toplevels: []}, {id: 3, name: "3", toplevels: []}]')
    bar.write_text(raw)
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
    cmd = cmd.replace('  monitor)', '  "dev wifi list --rescan yes") sleep 2;;\n  monitor)')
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
renderer.adapt_window = adapt_wallpaper
if populated:
    renderer.add_preview_audio = devices.add_preview_audio

# Preserve all production tests except state assertions intentionally varied by a fixture.
with tempfile.TemporaryDirectory() as work:
    shim = Path(work)
    template = (base / "components/tests/SpacingRender.qml.in").read_text()
    template = template.replace('import "modules/quickmenu" as Dashboard',
        'import "modules/quickmenu" as Dashboard\nimport "modules/background" as Background\nimport "modules/bar" as Bar')
    template = template.replace("property int audioPhase: 0", "property int audioPhase: 0\n    property int scanPhase: 0\n    property int btPhase: 0")
    template = template.replace("        function openDashboard(tab)", """        property bool barExpandedForDashboard: dashboardOpen
        property int dashboardTransitionMs: Config.motion.medium
        function isIndicatorActive(tab) { return dashboardOpen && activeTab === tab; }
        function openDashboard(tab)""")
    template = template.replace('        shellScreenState: state\n    }\n\n    Launcher.Launcher', """        shellScreenState: state
        Background.Window { anchors.fill: parent; z: -2 }
        Item {
            anchors.top: parent.top
            width: parent.width
            height: 36
            z: 2
            Bar.Bar { screenState: state }
        }
    }

    Launcher.Launcher""")
    template = template.replace("    function findFeed(node)", """    function matching(node, predicate) {
        if (node.visible && predicate(node))
            return node;
        for (const child of node.children || []) {
            const found = matching(child, predicate);
            if (found) return found;
        }
        return null;
    }

    function findFeed(node)""")
    template = template.replace('                if (root.tabs[index] === "wifi") {',
    """                if (root.tabs[index] === "overview" && Brightness.available) {
                    const caption = root.matching(item, n => n.text === "Brightness" && n.truncated !== undefined
                        && n.mapToItem(item, 0, 0).x >= 1528 && n.mapToItem(item, n.width, 0).x <= 1920);
                    if (!caption || caption.truncated) {
                        console.error("Overview must show the full Brightness label at the normal dashboard width");
                        Qt.exit(1);
                        return;
                    }
                }
                if (root.tabs[index] === "wifi") {""")
    template = template.replace("    property int audioPhase:", """    property int legendPhase: 0
    property bool initialCores: false
    property int audioPhase:""")
    template = template.replace('                if (root.tabs[index] === "notifications") {',
    """                if (root.tabs[index] === "stats" && DashboardPresentation.detailed && root.legendPhase < 3) {
                    const legend = root.matching(item, n => n.seriesPrefix === "core");
                    if (legend && legend.mapToItem(item, 0, 0).y + legend.height < item.height) {
                        if (root.legendPhase === 0)
                            root.initialCores = legend.effectiveChecked;
                        if ((root.legendPhase === 1 && legend.effectiveChecked === root.initialCores)
                             || (root.legendPhase === 2 && legend.effectiveChecked !== root.initialCores)) {
                            console.error("CPU cores legend failed to follow the current graph visibility");
                            Qt.exit(1);
                            return;
                        }
                        if (++root.legendPhase < 3) {
                            input.mouseClick(legend, legend.width / 2, legend.height / 2, Qt.LeftButton, Qt.NoModifier, 5);
                            settle.restart();
                            return;
                        }
                        console.log("STATS_PASS CPU cores legend tracks visibility after toggling twice");
                    }
                }
                if (root.tabs[index] === "notifications") {""")
    template = template.replace("    function findFeed(node)", """    function firstDevice(node) {
        if (node.heading && node.heading.active && node.heading.title === "Travel Mouse")
            return node;
        for (const child of node.children || []) {
            const found = firstDevice(child);
            if (found) return found;
        }
        return null;
    }

    function findFeed(node)""")
    if scenario == "wifi":
        template = template.replace("                    const connected = root.named(item,",
        """                    if (!DashboardPresentation.detailed && root.scanPhase === 0) {
                        root.scanPhase++;
                        input.mouseClick(scan, scan.width / 2, scan.height / 2, Qt.LeftButton, Qt.NoModifier, 5);
                        settle.restart();
                        return;
                    }
                    if (!DashboardPresentation.detailed && root.scanPhase === 1) {
                        if (!NetworkService.scanning) {
                            console.error("Expected scan in progress after clicking discovery");
                            Qt.exit(1);
                            return;
                        }
                        root.scanPhase++;
                        item.grabToImage(result => {
                            if (!result.saveToFile(root.out + "/08-wifi-scanning.png"))
                                Qt.exit(1);
                            else
                                settle.restart();
                        }, size);
                        return;
                    }
                    if (NetworkService.scanning) {
                        if (++root.scanPhase > 15) {
                            console.error("Wi-Fi scan did not exit after the mock backend completed");
                            Qt.exit(1);
                            return;
                        }
                        settle.restart();
                        return;
                    }
                    if (!DashboardPresentation.detailed && root.scanPhase >= 2)
                        console.log("SCAN_PASS active scan returned to available networks");
                    const connected = root.named(item,""")
    if populated:
        template = template.replace('                    const scan = root.named(item, "bluetoothDiscoveryButton");',
        """                    if (DashboardPresentation.detailed && root.btPhase < 2) {
                        const device = root.firstDevice(item);
                        if (!device) {
                            console.error("Missing connected Bluetooth row");
                            Qt.exit(1);
                            return;
                        }
                        if (root.btPhase === 0) {
                            root.btPhase++;
                            const header = device.heading;
                            input.mouseClick(header, 64, header.height / 2, Qt.LeftButton, Qt.NoModifier, 5);
                            settle.restart();
                            return;
                        }
                        if (!device.interactionExpanded || device.height < device.heading.height + 40) {
                            console.error("Connected Bluetooth actions did not expand inside the card");
                            Qt.exit(1);
                            return;
                        }
                        root.btPhase++;
                    }
                    const scan = root.named(item, "bluetoothDiscoveryButton");""")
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
