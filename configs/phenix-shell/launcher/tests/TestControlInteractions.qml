import QtQml
import "../logic/"

QtObject {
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
        return { name: "ControlInteractions", results: [
            check(keys.h.recipe[0].kind === "adjust-control" && keys.h.recipe[0].args.delta === -1, "slider-decrease-wins-over-mute"),
            check(keys.l.recipe[0].kind === "adjust-control" && keys.l.recipe[0].args.delta === 1, "slider-increase-wins-over-mute"),
            check(keys.m.recipe[0].kind === "toggle-control", "slider-mute-remains-available"),
            check(switchKeys.h.recipe[0].args.prefer[0] === "off", "switch-off"),
            check(switchKeys.l.recipe[0].args.prefer[0] === "on", "switch-on"),
            check(enter.length === 1 && enter[0].kind === "toggle-control", "switch-enter-keeps-open")
        ] };
    }
}
