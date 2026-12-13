"""Use original Shell components and fixture device names that must overflow."""
import importlib.util
from pathlib import Path
import sys
import tempfile

base, fixture, scenario, output, qs, icons = sys.argv[1:]
base = Path(base)
out = Path(output)
out.mkdir(parents=True, exist_ok=True)

def load(path):
    spec = importlib.util.spec_from_file_location(path.stem, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result

renderer = load(base / "components/tests/render-spacing.py")
devices = load(Path(fixture) / "components/tests/render-spacing.py")
tab, name = ("bluetooth", "Wireless Headphones – Studio Edition") if scenario == "bluetooth" else ("wifi", "Workshop East Wing Guest Access")
seed = devices.add_preview_data if scenario == "bluetooth" else renderer.add_preview_data

def data(config, tmp):
    bin_dir = seed(config, tmp)
    if scenario == "bluetooth":
        service = config / "services/BluetoothService.qml"
        raw = service.read_text()
        assert '"Wireless Headphones"' in raw
        service.write_text(raw.replace('"Wireless Headphones"', '"' + name + '"'))
    else:
        script = bin_dir / "nmcli"
        script.write_text(script.read_text().replace(":Workshop:", ":" + name + ":"))
    return bin_dir

renderer.add_preview_data = data
with tempfile.TemporaryDirectory() as work:
    shim = Path(work)
    template = (base / "components/tests/SpacingRender.qml.in").read_text()
    if scenario == "bluetooth":
        template = template.replace("!scan || scan.enabled || scan.opacity >= 1 || scan.mapToItem(item, 0, 0).y > 160",
                                    "!scan || !scan.enabled || BluetoothService.connectedCount !== 2")
    template = template.replace("    TestEvent { id: input }", """    TestEvent { id: input }
    TestCase { id: waiter; when: false }

    function waitUntil(check, limit) {
        const deadline = Date.now() + limit;
        while (!check() && Date.now() < deadline)
            waiter.wait(16);
        return check();
    }

    function marqueeAt(node, wanted) {
        if (node.visible && node.text === wanted && node.travel !== undefined && node.labelItem)
            return node;
        for (const child of node.children || []) {
            const found = marqueeAt(child, wanted);
            if (found) return found;
        }
        return null;
    }

    function renderRow(row, name) {
        let saved = false;
        if (!row.grabToImage(result => { saved = result.saveToFile(out + "/" + name + ".png"); }))
            return false;
        return waitUntil(() => saved, 800);
    }

    function checkMarquee(item, wanted, tab) {
        const title = marqueeAt(item, wanted);
        if (!title || title.travel <= 0)
            return false;
        let row = title.parent;
        while (row && row.title !== wanted)
            row = row.parent;
        if (!row)
            return false;
        waiter.mouseMove(item, 100, 100, 10);
        if (!waitUntil(() => !title.scrolling, 300))
            return false;
        waiter.mouseMove(row, row.width / 2, row.height / 2, 10);
        if (!waitUntil(() => title.scrolling, 500))
            return false;
        const width = row.width;
        const x = row.mapToItem(item, 0, 0).x;
        const completed = renderRow(row, tab + "-start") && title.offset === 0
            && waitUntil(() => title.offset >= title.travel - 0.1, 12000)
            && renderRow(row, tab + "-end")
            && row.mapToItem(item, 0, 0).x === x && row.width === width
            && waitUntil(() => title.offset === 0, 1200);
        waiter.mouseMove(item, 100, 100, 10);
        return completed && waitUntil(() => !title.scrolling && title.offset === 0, 500);
    }
""")
    anchor = '                if (root.tabs[index] === "wifi") {'
    template = template.replace(anchor, f'''                if (root.tabs[index] === "{tab}" && !DashboardPresentation.detailed) {{
                    if (!root.checkMarquee(item, "{name}", "{tab}")) {{
                        console.error("ROW_MARQUEE_FAIL {tab}");
                        Qt.exit(1);
                        return;
                    }}
                    console.log("ROW_MARQUEE_PASS {tab}: start, full end, reset; row geometry fixed");
                }}
''' + anchor)
    (shim / "SpacingRender.qml.in").write_text(template)
    renderer.__file__ = str(shim / "render-spacing.py")
    sys.argv[:] = ["render-spacing",str(out),"--source",str(base),"--quickshell",qs,"--icon-root",icons]
    renderer.main()
