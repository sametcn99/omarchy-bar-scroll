const test = require("node:test");
const assert = require("node:assert/strict");
const bindings = require("../core/Bindings");
const gestures = require("../core/Gestures");
const shortcuts = require("../core/ShortcutConflicts");
const arrows = require("../settings/ArrowNavigation");
const { commandFor, brightnessTarget } = require("../core/Commands");

const defaultGesture = bindings.defaults().bindings[0].gesture;
const volume = { type: "volume", step: 5 };
const input = { axis: "vertical", direction: "positive", modifiers: [], region: "left", monitor: "DP-1" };

function configWith(rules) {
    const config = bindings.defaults();
    config.bindings = rules.map(([gesture, action = volume]) => ({
        gesture: Object.assign({}, defaultGesture, gesture), action
    }));
    return bindings.validate(config);
}

test("arrow navigation follows columns and scrollable sections", () => {
    const close = { group: 0, x: 260, y: 0, width: 64, height: 32 };
    const axis = { group: 1, x: 0, y: 48, width: 150, height: 44 };
    const direction = { group: 1, x: 174, y: 52, width: 150, height: 40 };
    const region = { group: 1, x: 0, y: 145, width: 150, height: 40 };
    const monitor = { group: 1, x: 174, y: 145, width: 150, height: 40 };
    const shortcutOffscreen = { group: 1, x: 0, y: 580, width: 324, height: 35 };
    const save = { group: 2, x: 174, y: 200, width: 108, height: 32 };
    const controls = [close, axis, direction, region, monitor, shortcutOffscreen, save];

    assert.equal(arrows.nearest(axis, controls, 1, 0), direction);
    assert.equal(arrows.nearest(axis, controls, 0, 1), region);
    assert.equal(arrows.nearest(monitor, controls, 0, -1), direction);
    assert.equal(arrows.nearest(axis, controls, 0, -1), close);
    assert.equal(arrows.nearest(monitor, controls, 0, 1), shortcutOffscreen);
    assert.equal(arrows.nearest(shortcutOffscreen, controls, 0, 1), save);
    assert.equal(arrows.nearest(save, controls, 0, -1), shortcutOffscreen);
    assert.equal(arrows.nearest(direction, controls, 1, 0), null);
});

test("Hyprland wheel conflicts respect direction, reverse scrolling, and modifier flags", () => {
    const listing = [
        "bind\n\tmodmask: 1\n\tkey: SHIFT + mouse_up\n\tdescription: System wheel up",
        "bind\n\tmodmask: 4\n\tkey: mouse_down\n\tdescription: Unrelated modifier",
        "bind\n\tflags: non_consuming, ignore_mods\n\tmodmask: 64\n\tkey: mouse_down\n\tsubmap: resize",
        "bind\n\tmodmask: 1\n\tkey: mouse_right",
        "bind\n\tmodmask: 1\n\tkey: XF86AudioRaiseVolume"
    ].join("\n\n");
    const records = shortcuts.parseBinds(listing);
    const shiftUp = { ...defaultGesture, modifiers: ["shift"], direction: "positive" };
    const conflicts = (gesture, reverse = false) => shortcuts.findConflicts(records, [gesture], reverse);

    assert.equal(records.length, 4);
    assert.deepEqual(conflicts(shiftUp).map(bind => bind.description), ["System wheel up"]);
    assert.deepEqual(conflicts(shiftUp, true).map(bind => bind.submap), ["resize"]);
    assert.deepEqual(conflicts({ ...shiftUp, direction: "both" }).map(bind => bind.key), ["mouse_up", "mouse_down"]);
    assert.deepEqual(conflicts({ ...shiftUp, axis: "horizontal" }).map(bind => bind.key), ["mouse_right"]);
    assert.deepEqual(conflicts({ ...shiftUp, axis: "horizontal" }, true), []);
    assert.deepEqual(shortcuts.modifiersForMask(77), ["SHIFT", "CTRL", "ALT", "SUPER"]);
    assert.deepEqual(shortcuts.parseBinds(""), []);
    assert.throws(() => shortcuts.parseBinds("Hyprland socket error"), /Unexpected/);
});

test("gesture updates check edited bindings and one-way reversal without checking removals", () => {
    const original = configWith([[{}], [{ modifiers: ["shift"], direction: "positive" }]]);
    const updated = configWith([[{}, { type: "volume", step: 10 }], [{ modifiers: ["alt"], axis: "horizontal" }]]);
    assert.deepEqual(shortcuts.changedGestures(original, updated), updated.bindings.map(binding => binding.gesture));
    assert.deepEqual(shortcuts.changedGestures(original, { ...original, bindings: [] }), []);
    assert.deepEqual(shortcuts.changedGestures(original, { ...original, reverseScroll: true }),
        [original.bindings[1].gesture]);
});

test("version one defaults round-trip and prior optional fields are filled", () => {
    const defaults = bindings.defaults();
    assert.deepEqual(bindings.parse(JSON.stringify(defaults)), defaults);
    delete defaults.touchpad;
    delete defaults.bindings[0].gesture.direction;
    assert.deepEqual(bindings.validate(defaults), bindings.defaults());
});

test("duplicate gestures are rejected after modifier normalization", () => {
    assert.throws(() => configWith([
        [{ modifiers: ["ctrl", "shift"] }],
        [{ modifiers: ["shift", "ctrl"] }]
    ]), /same gesture/);
});

test("exact modifiers and device-independent selector priority", () => {
    const config = configWith([
        [{}],
        [{ direction: "positive" }],
        [{ region: "left" }],
        [{ monitor: "DP-1" }],
        [{ monitor: "DP-1", region: "left", direction: "positive" }],
        [{ modifiers: ["ctrl"] }]
    ]);
    assert.equal(bindings.match(config, input).index, 4);
    assert.equal(bindings.match(config, { ...input, monitor: "HDMI-A-1" }).index, 2);
    assert.equal(bindings.match(config, { ...input, region: "center", monitor: "HDMI-A-1" }).index, 1);
    assert.equal(bindings.match(config, { ...input, modifiers: ["ctrl"] }).index, 5);
    assert.equal(bindings.match(config, { ...input, modifiers: ["ctrl", "shift"] }), null);
});

test("disabled commands fall through, and argument vectors stay literal", () => {
    const cmd = { type: "command", positive: ["echo", "'a b' & `c`"] };
    const config = configWith([[{}, volume], [{ direction: "positive" }, cmd]]);
    assert.equal(bindings.match(config, input).action.type, "volume");
    config.allowCommands = true;
    const action = bindings.match(config, input).action;
    assert.deepEqual(commandFor(action, "positive", 1, "DP-1"), cmd.positive);
    config.enabled = false;
    assert.equal(bindings.match(config, input), null);
});

test("bad JSON and out-of-range values are rejected", () => {
    assert.throws(() => bindings.parse("["), SyntaxError);
    assert.throws(() => bindings.parse(" ".repeat(65537)), /64 KiB/);
    assert.throws(() => configWith([[{}, { type: "volume", step: 300 }]]), /1 to 20/);
    assert.throws(() => configWith([[{ monitor: "../bad" }]]), /connector/);
    assert.throws(() => configWith([[{ direction: "positive" }, { type: "command", positive: [""] }]]), /program/);
});

test("all 32 visual editor defaults are unique", () => {
    const rules = [];
    for (let i = 0; i < bindings.maxBindings; i++)
        rules.push(bindings.newBinding(rules));
    assert.equal(bindings.validate({ ...bindings.defaults(), bindings: rules }).bindings.length, 32);
    assert.equal(bindings.newBinding(rules), null);
});

test("smooth deltas accumulate without crossing axis, direction, or expiration", () => {
    const sample = gestures.sample({ x: 0, y: 20 }, { x: 1, y: 18 }, true, false);
    assert.deepEqual(sample, { axis: "vertical", direction: "positive", delta: 18, unit: 35 });
    const first = gestures.collect(null, sample, "a", 10);
    assert.equal(first.steps, 0);
    assert.equal(gestures.collect(first.rest, sample, "a", 15).steps, 1);
    assert.equal(gestures.collect(first.rest, sample, "b", 15).steps, 0);
    assert.equal(gestures.collect(first.rest, sample, "a", 300).steps, 0);
    assert.deepEqual(gestures.sample({ x: 120, y: 0 }, { x: 0, y: 0 }, false, true),
        { axis: "horizontal", direction: "negative", delta: 120, unit: 120 });
    assert.equal(gestures.sample({ x: 0, y: 0 }, { x: 0, y: 0 }, false, false), null);
});

test("hardware commands use the originating monitor and bounded volume", () => {
    assert.deepEqual(commandFor({ type: "brightness", step: 5 }, "negative", 1, "HDMI-A-1"),
        ["omarchy", "brightness", "display", "--monitor", "HDMI-A-1"]);
    assert.equal(commandFor({ type: "brightness", step: 5 }, "positive", 1, ""), null);
    assert.deepEqual(commandFor({ type: "volume", step: 20 }, "positive", 8, "HDMI-A-1"),
        ["omarchy", "audio", "output", "volume", "+100"]);
});

test("action sequences validate each item and honor command opt-in", () => {
    const action = {
        type: "sequence",
        actions: [{ type: "volume", step: 5 }, { type: "command", positive: ["echo", "ok"] }]
    };
    const config = configWith([[{ direction: "positive" }, action]]);
    assert.equal(bindings.match(config, input), null);
    config.allowCommands = true;
    assert.deepEqual(bindings.match(config, input).action, action);
    assert.throws(() => configWith([[{ direction: "positive" }, {
        type: "sequence", actions: [volume, action]
    }]]), /non-nested/);
});

test("Qt Wayland Alt axis normalization and physical wheel steps", () => {
    const sample = gestures.sample({ x: 120, y: 0 }, { x: 15, y: 0 }, false, false, true);
    assert.deepEqual(sample, { axis: "vertical", direction: "positive", delta: 120, unit: 120 });
    assert.equal(gestures.collect(null, sample, "alt", 0).steps, 1);
});

test("microphone and keyboard actions use native commands", () => {
    assert.deepEqual(commandFor({ type: "microphone", step: 4 }, "negative", 2, ""),
        ["wpctl", "set-volume", "--limit", "1.0", "@DEFAULT_AUDIO_SOURCE@", "8%-"]);
    assert.deepEqual(commandFor({ type: "keyboard-light" }, "positive", 1, ""),
        ["omarchy", "brightness", "keyboard", "up"]);
});

test("each action offered by the editor has a valid default", () => {
    for (const type of bindings.actionTypes) {
        const action = bindings.actionTemplate(type, {});
        assert.deepEqual(configWith([[{}, action]]).bindings[0].action, action, type);
    }
    assert.deepEqual(bindings.actionTemplate("brightness", { type: "volume", step: 8 }),
        { type: "brightness", step: 8, minimum: 1 });
    assert.equal(commandFor({ type: "media" }, "negative", 1, "DP-1"), null);
});

test("program arguments require only the requested directions and reject oversized vectors", () => {
    const action = { type: "command", negative: ["printf", "%s\n", "value"], positive: ["true"] };
    const config = configWith([[{ direction: "negative" }, action]]);
    config.allowCommands = true;
    assert.equal(bindings.match(config, input), null);
    assert.deepEqual(commandFor(bindings.match(config, { ...input, direction: "negative" }).action,
        "negative", 1, "DP-1"), action.negative);
    assert.throws(() => configWith([[{}, { type: "command", negative: ["true"] }]]), /positive/);
    assert.throws(() => configWith([[{ direction: "negative" }, {
        type: "command", negative: ["true", ...Array(16).fill("arg")]
    }]]), /up to 15 arguments/);
});

test("malformed binding containers and options do not get coerced", () => {
    assert.throws(() => bindings.validate({ ...bindings.defaults(), enabled: 1 }), /true or false/);
    assert.throws(() => bindings.validate({ ...bindings.defaults(), bindings: {} }), /at most 32/);
    assert.throws(() => configWith([[{ modifiers: ["alt", "alt"] }]]), /unique supported modifiers/);
    const config = bindings.defaults();
    config.bindings[0].gesture.typo = true;
    assert.throws(() => bindings.validate(config), /typo is unknown/);
});

test("large wheel bursts cap the work and preserve only a fractional remainder", () => {
    const burst = gestures.collect(null, { delta: 1290, unit: 120 }, "wheel", 0);
    assert.equal(burst.steps, 8);
    assert.equal(burst.rest.carry, 90);
    const next = { delta: 30, unit: 120 };
    assert.equal(gestures.collect(burst.rest, next, "wheel", 239).steps, 1);
    assert.equal(gestures.collect(burst.rest, next, "wheel", 240).steps, 0);
});

test("brightness has a per-action 1% minimum unless explicitly set to zero", () => {
    const action = { type: "brightness", step: 5 };
    const configured = minimum => configWith([[{}, { ...action, minimum }]]).bindings[0].action;
    assert.equal(configured(undefined).minimum, 1);
    assert.equal(configured(0).minimum, 0);
    assert.equal(configured(1).minimum, 1);
    for (const minimum of [null, false, "0", -1, 0.5, 2])
        assert.throws(() => configured(minimum), /minimum/);
    assert.throws(() => configWith([[{}, { ...volume, minimum: 0 }]]), /unknown/);
    const sequence = { type: "sequence", actions: [action, { ...action, minimum: 0 }] };
    const saved = bindings.parse(JSON.stringify(configWith([[{}, sequence]])));
    assert.deepEqual(saved.bindings[0].action.actions.map(a => a.minimum), [1, 0]);
});

test("brightness bursts never overshoot and agree with single wheel ticks", () => {
    for (const minimum of [0, 1]) {
        for (let step = 1; step <= 20; step++) {
            const action = { type: "brightness", step, minimum };
            for (let start = 0; start <= 100; start++) {
                let expected = start;
                for (let steps = 1; steps <= 8; steps++) {
                    expected = brightnessTarget(action, 1, String(expected)) ?? expected;
                    const target = brightnessTarget(action, steps, String(start));
                    assert.equal(target ?? start, expected);
                    if (start <= minimum)
                        assert.equal(target, null);
                    else
                        assert.ok(target >= minimum && target < start);
                }
            }
        }
    }
    const action = { type: "brightness", step: 5 };
    assert.equal(brightnessTarget(action, 1, "5\n"), 4);
    assert.equal(brightnessTarget(action, 8, "7"), 1);
    assert.equal(brightnessTarget(action, 1, "1"), null);
    assert.equal(brightnessTarget({ ...action, minimum: 0 }, 1, "1"), 0);
    for (const bad of ["", " ", "no display", "-2", "1.5", "1%", "101", "2\n3"])
        assert.throws(() => brightnessTarget(action, 8, bad), /Invalid/);
    assert.deepEqual(commandFor(action, "positive", 1, "eDP-1"),
        ["omarchy", "brightness", "display", "--monitor", "eDP-1", "+5%"]);
});
