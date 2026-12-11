import QtQml

// Deterministic service substitutes for the real launcher. This object exists
// only in VisualReplayShell.qml.in; production never selects it by query/env.
QtObject {
    id: root
    property var values: ({ brightness: 45, volume: 65, profile: 1, wifi: true, mute: false })
    property int effectCount: 0
    property bool useSearchPolicies: false

    function write(key, value) {
        values = Object.assign({}, values, { [key]: value });
        effectCount += 1;
    }

    function read(control) {
        return Number(root.values[control.nodeId]);
    }

    property QtObject brightnessPort: QtObject {
        readonly property bool available: true
        readonly property real percent: root.values.brightness
        function setPercent(value) { root.write("brightness", value); return true; }
    }

    property QtObject audioPort: QtObject {
        function volumePercentById(id) { return root.values[id]; }
        function setVolumeById(id, value) {
            if (id !== "volume") return false;
            root.write(id, value);
            return true;
        }
    }

    property QtObject powerPort: QtObject {
        readonly property int profile: root.values.profile
        function profileIndex(value) { return value; }
        function profileFromIndex(value) { return Math.round(value); }
        function setProfile(value) { root.write("profile", value); }
    }

    function execute(payload) {
        if (!payload || payload.service !== "fixture" || !["wifi", "mute"].includes(payload.key))
            return false;
        root.write(payload.key, payload.state === null ? !root.values[payload.key] : payload.state === true);
        return true;
    }

    function action(id, key, state) {
        return { id: id, label: id, state: state, default: id === "toggle",
            payload: { service: "fixture", key: key, state: state } };
    }

    function switchRow(row, key) {
        var actions = { on: action("on", key, true), off: action("off", key, false), toggle: action("toggle", key, null) };
        return Object.assign(row, { switchActions: actions, switchState: root.values[key],
            actions: [actions.toggle, actions.on, actions.off] });
    }

    function row(id, title, icon, extra) {
        return Object.assign({ id: "fixture:" + id, nodeId: id, source: "fixture", title: title,
            subtitle: "", icon: icon, children: [], actions: [], ownVisible: true,
            alwaysExpanded: true, selectable: true, ownScore: 1 }, extra || {});
    }

    function slider(id, title, icon, target, from, to, step) {
        return row(id, title, icon, { control: { kind: "slider", target: target, nodeId: id,
            from: from, to: to, step: step, value: root.values[id] } });
    }

    function rows(query) {
        var brightness = slider("brightness", "Display brightness", "display-brightness-symbolic", "brightness", 0, 100, 5);
        var wifi = switchRow(row("wifi", "Wi-Fi", "network-wireless-symbolic"), "wifi");
        var volume = switchRow(slider("volume", "USB audio output — long device name", "audio-volume-high-symbolic", "pipewire", 0, 150, 5), "mute");
        var power = slider("profile", "Power profile", "power-profile-balanced-symbolic", "power-profile", 0, 2, 1);
        var audioGroup = row("audio-group", "Audio devices", "audio-card-symbolic", {
            children: [row("output-group", "Output devices", "audio-card-symbolic", { children: [volume] })]
        });
        var powerGroup = row("power-group", "Energy", "battery-symbolic", { children: [power] });
        switch (String(query).toLowerCase().trim()) {
        case "": return [];
        case "volume": return [volume];
        case "wifi": return [wifi];
        case "power": return [powerGroup];
        case "control": return [wifi, brightness, powerGroup]; // reorder/remove
        case "controls": return [brightness, wifi, audioGroup, powerGroup];
        default: return [];
        }
    }
}
