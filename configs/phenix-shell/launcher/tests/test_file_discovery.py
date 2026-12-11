import importlib.util
import pathlib
import tempfile
import unittest
import sys

worker = pathlib.Path(__file__).resolve().parents[1] / "worker" / "file_discovery.py"
spec = importlib.util.spec_from_file_location("file_discovery", worker)
module = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = module
spec.loader.exec_module(module)


class FileDiscoveryTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        for relative in ("Documents/Subfolder/diagram.png", "Documents/Subfolder/deeper/preview.PNG",
                         "Documents/Subfolder/document A.pdf", "Docs/Other/ignored.png",
                         "Documents/Document A.txt", "Documents/.hidden.png"):
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        (self.root / "Documents/Subfolder/loop").symlink_to(self.root, target_is_directory=True)

    def discover(self, **kw):
        plan = dict(anchor=str(self.root),request="test",terms=[],pathSegments=[],
                    mixed=False,continuation=False,maxSeconds=3)
        plan.update(kw)
        events = []
        module.Discovery(plan, events.append).run()
        rows = {}
        for event in events:
            for key in event.get("removedIds", []):
                rows.pop(key, None)
            for item in event.get("items", []):
                rows[item["id"]] = item
        self.assertTrue(events[-1]["done"])
        self.assertIsNone(events[-1]["progress"]["total"])
        return rows, events

    def test_scoped_extension(self):
        rows, events = self.discover(mixed=True, terms=["docs","subfolder",".png"])
        self.assertEqual({r["title"] for r in rows.values()}, {"diagram.png","preview.PNG"})
        self.assertTrue(any(e.get("items") and not e["done"] for e in events[:-1]))
        self.assertEqual(events[-1]["status"],"complete")
        for r in rows.values():
            self.assertEqual(len(r["metadata"]["discovery"]["claims"]),2)

    def test_browse_and_literal_space(self):
        rows, _ = self.discover(pathSegments=["Documents"])
        self.assertEqual({r["title"] for r in rows.values()}, {"Subfolder","Document A.txt"})
        rows, _ = self.discover(pathSegments=["Documents"], terms=["document A"])
        self.assertEqual({r["title"] for r in rows.values()}, {"document A.pdf","Document A.txt"})

    def test_empty_and_limit(self):
        rows, events = self.discover(terms=["zzzz"])
        self.assertFalse(rows)
        self.assertEqual(events[-1]["status"],"complete")
        rows, events = self.discover(terms=[".png"],maxResults=1)
        self.assertEqual(len(rows),1)
        self.assertEqual(events[-1]["status"],"limited")
        self.assertGreater(events[-1]["progress"]["found"],1)

    def test_policy_can_disable_or_expand_discovery(self):
        rows, _ = self.discover(terms=[".png"],scope={"childSelection":"none"})
        self.assertFalse(rows)
        rows, _ = self.discover(pathSegments=["Documents"],terms=[".png"],scope={"childSelection":"all"})
        self.assertEqual({r["title"] for r in rows.values()}, {"Subfolder","Document A.txt"})

    def test_ambiguous_scopes_keep_both_supported_branches(self):
        extra = self.root / "Docs/Subfolder/also.png"
        extra.parent.mkdir(parents=True)
        extra.touch()
        rows, _ = self.discover(mixed=True,terms=["docs","subfolder",".png"],scope={"childSelection":"matching"})
        self.assertEqual({r["title"] for r in rows.values()}, {"diagram.png","preview.PNG","also.png"})

    def test_missing_anchor(self):
        rows, events = self.discover(anchor=str(self.root / "missing"))
        self.assertFalse(rows)
        self.assertEqual(events[-1]["status"],"failed")


if __name__ == "__main__":
    unittest.main()
