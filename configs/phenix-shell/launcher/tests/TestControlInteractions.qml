import QtQml
import "../logic/"

QtObject {
    property CommandExecutor executor: CommandExecutor {
        runtime: ({})
        controlPort: ({ setValue: function(control, value) { return false; } })
        serviceCommands: ({})
    }

    property LauncherControlPort port: LauncherControlPort {
        brightness: ({ available: true, percent: 42, setPercent: function(value) {} })
        audio: ({})
        power: ({
            profile: "balanced",
            profileIndex: function(profile) { return 1; },
            profileFromIndex: function(index) { return index; },
            setProfile: function(profile) {}
        })
    }

    function runAll() {
        var slider = { control: { kind: "slider" }, switchActions: {
            toggle: { id: "toggle" }, on: { id: "on" }, off: { id: "off" }
        }, actions: [{ id: "on" }, { id: "off" }, { id: "toggle" }] };
        var sw = { switchActions: slider.switchActions, actions: slider.actions,
            recipes: { activate: [["run-action", { action: "default" }], ["close"]] } };
        var keys = RecipeResolver.effectiveInteractions(slider);
        var switchKeys = RecipeResolver.effectiveInteractions(sw);
        var enter = RecipeResolver.effectiveRecipe(sw, "activate");
        function check(ok, label) { return { ok: !!ok, label: label, detail: "" }; }
        var explicit = Object.assign({}, sw, {
            projection: { explicitAction: true },
            recipes: { activate: [["run-action", { action: "off" }]] }
        });
        var explicitEnter = RecipeResolver.effectiveRecipe(explicit, "activate");
        var failed = executor.executeRecipe([["set-control", { value: 10 }], ["close"]], slider);
        var profile = port.adjust({ kind: "slider", target: "power-profile", value: 0, step: 1 }, 1);
        return { name: "ControlInteractions", results: [
            check(keys.h.recipe[0].kind === "adjust-control" && keys.h.recipe[0].args.delta === -1, "slider-decrease-wins-over-mute"),
            check(keys.l.recipe[0].kind === "adjust-control" && keys.l.recipe[0].args.delta === 1, "slider-increase-wins-over-mute"),
            check(keys.m.recipe[0].kind === "toggle-control", "slider-mute-remains-available"),
            check(switchKeys.h.recipe[0].args.prefer[0] === "off", "switch-off"),
            check(switchKeys.l.recipe[0].args.prefer[0] === "on", "switch-on"),
            check(enter.length === 1 && enter[0].kind === "toggle-control", "switch-enter-keeps-open"),
            check(explicitEnter.length === 1 && explicitEnter[0].args.action === "off", "explicit-query-action-not-toggle"),
            check(executor.resolveAction(sw, { prefer: ["off"] }).id === "off", "explicit-off-not-toggle"),
            check(executor.resolveAction(sw, { prefer: ["on"] }).id === "on", "explicit-on-not-toggle"),
            check(executor.resolveAction(sw, { prefer: ["missing"] }) === null, "missing-action-does-not-toggle"),
            check(!failed.success && !failed.close, "failed-command-does-not-close"),
            check(profile.success && profile.value === 2, "profile-adjusts-from-live-service-value"),
            check(port.adjust({ kind: "slider", target: "brightness", step: 5 }, -1).value === 40, "brightness-aligns-to-step")
        ] };
    }
}
