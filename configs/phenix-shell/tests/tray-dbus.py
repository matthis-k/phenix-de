#!/usr/bin/env python3
"""Exercise real Quickshell DBusMenu reconciliation with a changing SNI provider."""
import asyncio
import os
from pathlib import Path
import sys
import tempfile

from dbus_next import Variant
from dbus_next.aio import MessageBus
from dbus_next.constants import PropertyAccess
from dbus_next.errors import DBusError
from dbus_next.service import ServiceInterface, dbus_property, method, signal


class Item(ServiceInterface):
    def __init__(self):
        super().__init__("org.kde.StatusNotifierItem")

    @dbus_property(access=PropertyAccess.READ)
    def Id(self) -> 's':
        return "phenix-tray-regression"

    @dbus_property(access=PropertyAccess.READ)
    def Title(self) -> 's':
        return "Tray regression"

    @dbus_property(access=PropertyAccess.READ)
    def Status(self) -> 's':
        return "Active"

    @dbus_property(access=PropertyAccess.READ)
    def Category(self) -> 's':
        return "ApplicationStatus"

    @dbus_property(access=PropertyAccess.READ)
    def ItemIsMenu(self) -> 'b':
        return True

    @dbus_property(access=PropertyAccess.READ)
    def Menu(self) -> 'o':
        return "/Menu"


def node(item_id, label, children=(), submenu=False):
    properties = {"label": Variant("s", label)}
    if submenu:
        properties["children-display"] = Variant("s", "submenu")
    return [item_id, properties, [Variant("(ia{sv}av)", child) for child in children]]


class Menu(ServiceInterface):
    def __init__(self):
        super().__init__("com.canonical.dbusmenu")
        self.revision = 1

    def layout(self):
        existing = node(12, "Existing")
        moved = node(11, "Confirmed" if self.revision == 3 else "Moved")
        remaining = node(13, "Remaining")
        if self.revision == 1:
            destination, source = [existing], [moved, remaining]
        elif self.revision == 2:
            destination, source = [existing, moved], [remaining]
        else:
            destination, source = [moved, existing], [remaining]
        # Destination intentionally precedes source: the new location is
        # encountered before the former parent removes the reused ID.
        return node(0, "", [
            node(1, "Destination", destination, submenu=True),
            node(2, "Source", source, submenu=True),
            node(30, "Move"),
        ], submenu=True)

    @dbus_property(access=PropertyAccess.READ)
    def Version(self) -> 'u':
        return 3

    @dbus_property(access=PropertyAccess.READ)
    def IconThemePath(self) -> 'as':
        return []

    @method()
    def AboutToShow(self, item_id: 'i') -> 'b':
        return False

    @method()
    def GetLayout(self, parent_id: 'i', depth: 'i', properties: 'as') -> 'u(ia{sv}av)':
        def find(entry):
            if entry[0] == parent_id:
                return entry
            for child in entry[2]:
                found = find(child.value)
                if found is not None:
                    return found
            return None

        def truncate(entry, remaining):
            children = [] if remaining == 0 else [
                Variant("(ia{sv}av)", truncate(child.value, remaining - 1))
                for child in entry[2]
            ]
            return [entry[0], entry[1], children]

        entry = find(self.layout())
        if entry is None:
            raise DBusError("com.canonical.dbusmenu.Error.InvalidMenuItem", "Unknown menu item")
        return [self.revision, truncate(entry, depth)]

    @signal()
    def LayoutUpdated(self, revision, parent) -> 'ui':
        return [revision, parent]

    @method()
    def Event(self, item_id: 'i', event: 's', data: 'v', timestamp: 'u'):
        if event != "clicked":
            return
        if (self.revision, item_id) in ((1, 30), (2, 11)):
            self.revision += 1
            self.LayoutUpdated(self.revision, 0)


async def main(quickshell):
    with tempfile.TemporaryDirectory(prefix="phenix-tray-dbus-") as directory:
        runtime = Path(directory)
        config = runtime / "config"
        config.mkdir()
        (config / "shell.qml").write_text(Path(__file__).with_name("TrayDbus.qml").read_text())
        env = dict(os.environ, XDG_RUNTIME_DIR=directory, QT_QPA_PLATFORM="offscreen",
                   QT_QUICK_BACKEND="software", XDG_CACHE_HOME=str(runtime / "cache"),
                   XDG_STATE_HOME=str(runtime / "state"))
        shell = await asyncio.create_subprocess_exec(
            quickshell, "-p", str(config), env=env, stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.STDOUT,
        )
        bus = await MessageBus().connect()
        menu = Menu()
        bus.export("/StatusNotifierItem", Item())
        bus.export("/Menu", menu)
        try:
            for _ in range(80):
                try:
                    xml = await bus.introspect("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher")
                    watcher = bus.get_proxy_object("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", xml)
                    await watcher.get_interface("org.kde.StatusNotifierWatcher").call_register_status_notifier_item(
                        "/StatusNotifierItem")
                    break
                except DBusError:
                    await asyncio.sleep(0.1)
            else:
                raise RuntimeError("Quickshell StatusNotifierWatcher did not register")
            output, _ = await asyncio.wait_for(shell.communicate(), timeout=20)
            print(output.decode(errors="replace"))
            if shell.returncode or b"TRAY_DBUS_PASS" not in output or menu.revision != 3:
                raise RuntimeError("Real DBusMenu reconciliation failed")
        finally:
            bus.disconnect()
            if shell.returncode is None:
                shell.kill()
                await shell.wait()


if __name__ == "__main__":
    asyncio.run(main(sys.argv[1]))
