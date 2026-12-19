import QtQuick
import QtTest
import "../HyprlandToplevelOrder.js" as ToplevelOrder

TestCase {
    name: "HyprlandToplevelOrder"

    function toplevel(address, at, appId) {
        return {
            address: address,
            appId: appId || "application",
            lastIpcObject: at === undefined ? {} : ({ at: at })
        };
    }

    function addresses(toplevels) {
        return toplevels.map(toplevel => toplevel.address);
    }

    function test_orders_offscreen_columns_and_stacked_windows() {
        const windows = [
            toplevel("d", [1922, 0]),
            toplevel("b", [-1534, 0]),
            toplevel("c", [1922, 1000]),
            toplevel("a", [194, 0]),
            toplevel("offscreen", [-3262, 0]),
            toplevel("right-offscreen", [3650, 0])
        ];
        compare(addresses(ToplevelOrder.spatialToplevels(windows)),
                ["offscreen", "b", "a", "d", "c", "right-offscreen"]);
    }

    function test_scrolling_the_viewport_does_not_reorder() {
        const windows = [
            toplevel("middle", [194, 0]),
            toplevel("left", [-1534, 0]),
            toplevel("right", [1922, 0])
        ];
        const original = addresses(ToplevelOrder.spatialToplevels(windows));
        for (const window of windows) {
            window.lastIpcObject.at[0] += 5000;
            window.lastIpcObject = { at: window.lastIpcObject.at };
        }
        compare(addresses(ToplevelOrder.spatialToplevels(windows)), original);
    }

    function test_unknown_coordinates_sort_last_with_stable_ties() {
        const windows = [
            toplevel("missing"),
            toplevel("nan", [Number.NaN, 0]),
            toplevel("text", ["x", "y"]),
            toplevel("null", [null, null]),
            toplevel("known", [-1534, 0]),
            toplevel("zero", [0, 0])
        ];
        compare(addresses(ToplevelOrder.spatialToplevels(windows)),
                ["known", "zero", "missing", "nan", "null", "text"]);
    }

    function test_distinct_toplevels_with_identical_app_ids_are_preserved() {
        const first = toplevel("0xb", [194, 0], "same-app");
        const second = toplevel("0xa", [194, 0], "same-app");
        const third = toplevel("0xc", [194, 0], "same-app");
        const ordered = ToplevelOrder.spatialToplevels([first, second, third]);
        compare(addresses(ordered), ["0xa", "0xb", "0xc"]);
        verify(ordered[0] === second);
        verify(ordered[1] === first);
        verify(ordered[2] === third);
    }

    function test_does_not_mutate_input_and_accepts_object_model_values() {
        const windows = [
            toplevel("b", [1922, 0]),
            toplevel("a", [194, 0])
        ];
        compare(addresses(ToplevelOrder.spatialToplevels(windows)), ["a", "b"]);
        compare(addresses(windows), ["b", "a"]);
        compare(addresses(ToplevelOrder.spatialToplevels({ values: windows })), ["a", "b"]);
        compare(addresses(ToplevelOrder.spatialToplevels([])), []);
        compare(addresses(ToplevelOrder.spatialToplevels(null)), []);
    }
}
