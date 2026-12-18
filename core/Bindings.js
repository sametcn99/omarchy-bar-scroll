const modifiers = ["ctrl", "shift", "alt", "super"];
const scopes = ["empty", "fallback", "override"];
const axes = ["vertical", "horizontal"];
const directions = ["both", "positive", "negative"];
const regions = ["any", "left", "center", "right"];
const maxBindings = 32;
const actionTypes = ["volume", "brightness", "microphone", "keyboard-light", "workspace",
    "window", "media", "media-seek", "command", "sequence"];
const variableStep = ["volume", "brightness", "microphone", "media-seek"];
const maxLength = 65536;

function defaults() {
    return {
        version: 1,
        enabled: true,
        scope: "empty",
        reverseScroll: false,
        touchpad: false,
        allowCommands: false,
        bindings: [{
            gesture: { axis: "vertical", modifiers: [], direction: "both", region: "any", monitor: "any" },
            action: { type: "volume", step: 5 }
        }]
    };
}

function object(value, fields, path) {
    if (!value || typeof value !== "object" || Array.isArray(value))
        throw new Error(path + " must be an object");
    for (const key of Object.keys(value)) {
        if (!fields.includes(key))
            throw new Error(path + "." + key + " is unknown");
    }
}

function choice(value, allowed, path) {
    if (!allowed.includes(value))
        throw new Error(path + " must be one of " + allowed.join(", "));
    return value;
}

function boolean(value, path) {
    if (typeof value !== "boolean")
        throw new Error(path + " must be true or false");
    return value;
}

function integer(value, min, max, path) {
    if (!Number.isInteger(value) || value < min || value > max)
        throw new Error(path + " must be an integer from " + min + " to " + max);
    return value;
}

function argv(value, path) {
    if (!Array.isArray(value) || value.length < 1 || value.length > 16
            || value.some(arg => typeof arg !== "string" || arg.length > 512 || /\x00/.test(arg))
            || !value[0].trim())
        throw new Error(path + " must be a program and up to 15 arguments");
    return value.slice();
}

function actionTemplate(type, previous) {
    if (type === "brightness")
        return { type, step: previous.step || 5, minimum: previous.minimum === 0 ? 0 : 1 };
    if (variableStep.includes(type))
        return { type, step: previous.step || 5 };
    if (type === "command")
        return { type, positive: ["true"], negative: ["true"] };
    if (type === "sequence")
        return { type, actions: [{ type: "volume", step: 5 }, { type: "media" }] };
    return { type };
}

function validateAction(value, path, direction, allowSequence = true) {
    const type = choice(value && value.type, actionTypes, path + ".type");
    if (type === "brightness") {
        object(value, ["type", "step", "minimum"], path);
        const minimum = value.minimum === undefined ? 1 : integer(value.minimum, 0, 1, path + ".minimum");
        return { type, step: integer(value.step, 1, 20, path + ".step"), minimum };
    }
    if (variableStep.includes(type)) {
        object(value, ["type", "step"], path);
        return { type, step: integer(value.step, 1, 20, path + ".step") };
    }
    if (type === "command") {
        object(value, ["type", "positive", "negative"], path);
        const action = { type };
        if (direction !== "negative" || value.positive !== undefined)
            action.positive = argv(value.positive, path + ".positive");
        if (direction !== "positive" || value.negative !== undefined)
            action.negative = argv(value.negative, path + ".negative");
        return action;
    }
    if (type === "sequence") {
        object(value, ["type", "actions"], path);
        if (!allowSequence || !Array.isArray(value.actions) || value.actions.length < 2 || value.actions.length > 4)
            throw new Error(path + " must contain two to four non-nested actions");
        return {
            type,
            actions: value.actions.map((action, index) =>
                validateAction(action, path + ".actions[" + index + "]", direction, false))
        };
    }
    object(value, ["type"], path);
    return { type };
}

function usesProgram(action) {
    return action.type === "command" || (action.type === "sequence" && action.actions.some(usesProgram));
}

function validateBinding(value, index) {
    const path = "bindings[" + index + "]";
    object(value, ["gesture", "action"], path);
    const input = value.gesture;
    object(input, ["axis", "modifiers", "direction", "region", "monitor"], path + ".gesture");
    const keys = input.modifiers;
    if (!Array.isArray(keys) || keys.length > modifiers.length
            || keys.some(key => !modifiers.includes(key)) || new Set(keys).size !== keys.length)
        throw new Error(path + ".gesture.modifiers must contain unique supported modifiers");
    const monitor = input.monitor === undefined ? "any" : input.monitor;
    if (typeof monitor !== "string" || !/^[A-Za-z0-9][A-Za-z0-9_.:-]{0,63}$/.test(monitor))
        throw new Error(path + ".gesture.monitor must be a connector name or any");

    const gesture = {
        axis: choice(input.axis, axes, path + ".gesture.axis"),
        modifiers: modifiers.filter(key => keys.includes(key)),
        direction: choice(input.direction ?? "both", directions, path + ".gesture.direction"),
        region: choice(input.region ?? "any", regions, path + ".gesture.region"),
        monitor
    };
    return { gesture, action: validateAction(value.action, path + ".action", gesture.direction) };
}

function validate(value) {
    object(value, ["version", "enabled", "scope", "reverseScroll", "touchpad", "allowCommands", "bindings"], "Settings");
    if (value.version !== 1)
        throw new Error("Unsupported settings version");
    if (!Array.isArray(value.bindings) || value.bindings.length > maxBindings)
        throw new Error("Settings must have at most " + maxBindings + " bindings");

    const bindings = value.bindings.map(validateBinding);
    const keys = bindings.map(binding => JSON.stringify(binding.gesture));
    if (new Set(keys).size !== keys.length)
        throw new Error("Two bindings use the same gesture");

    return {
        version: 1,
        enabled: boolean(value.enabled, "enabled"),
        scope: choice(value.scope, scopes, "scope"),
        reverseScroll: boolean(value.reverseScroll ?? false, "reverseScroll"),
        touchpad: boolean(value.touchpad ?? false, "touchpad"),
        allowCommands: boolean(value.allowCommands ?? false, "allowCommands"),
        bindings
    };
}

function parse(text) {
    if (text.length > maxLength)
        throw new Error("Settings exceed 64 KiB");
    return validate(JSON.parse(text));
}

function newBinding(existing) {
    const sample = defaults().bindings[0];
    const used = new Set(existing.map(binding => JSON.stringify(binding.gesture)));
    for (const axis of axes) {
        for (let bits = 0; bits < 2 ** modifiers.length; bits++) {
            const keys = modifiers.filter((_, index) => bits & (1 << index));
            const gesture = Object.assign({}, sample.gesture, { axis, modifiers: keys });
            if (!used.has(JSON.stringify(gesture)))
                return { gesture, action: sample.action };
        }
    }
    return null;
}

function match(config, gesture) {
    if (!config.enabled)
        return null;
    let best = null;
    let rank = -1;
    for (const [index, binding] of config.bindings.entries()) {
        const rule = binding.gesture;
        if ((!config.allowCommands && usesProgram(binding.action))
                || rule.axis !== gesture.axis
                || rule.modifiers.join(",") !== gesture.modifiers.join(",")
                || (rule.direction !== "both" && rule.direction !== gesture.direction)
                || (rule.region !== "any" && rule.region !== gesture.region)
                || (rule.monitor !== "any" && rule.monitor !== gesture.monitor))
            continue;
        const specificity = (rule.monitor !== "any" ? 4 : 0) + (rule.region !== "any" ? 2 : 0)
            + (rule.direction !== "both" ? 1 : 0);
        if (specificity > rank) {
            rank = specificity;
            best = { index, action: binding.action };
        }
    }
    return best;
}

if (typeof module !== "undefined")
    module.exports = { modifiers, scopes, axes, directions, regions, maxBindings, actionTypes, actionTemplate, defaults, parse, validate, newBinding, match };
