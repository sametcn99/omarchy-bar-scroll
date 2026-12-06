const modifierBits = { shift: 1, ctrl: 4, alt: 8, super: 64 };
const wheelKeys = {
    vertical: { positive: "mouse_up", negative: "mouse_down" },
    horizontal: { positive: "mouse_right", negative: "mouse_left" }
};
const wheelKeyPattern = /^(mouse_up|mouse_down|mouse_left|mouse_right)$/;

function parseBinds(text) {
    const records = text.split(/^bind[a-z]*\s*$/m);
    if (records[0].trim())
        throw new Error("Unexpected Hyprland bind listing");

    const wheelBinds = [];
    for (const record of records.slice(1)) {
        const fields = {};
        for (const line of record.split("\n")) {
            const field = /^\t(key|modmask|flags|description|submap): *(.*)$/.exec(line);
            if (field)
                fields[field[1]] = field[2].trim();
        }
        // Current Hyprland can include the modifier names in the key field.
        const key = (fields.key || "").split(" + ").pop().toLowerCase();
        if (!wheelKeyPattern.test(key) || !/^\d+$/.test(fields.modmask || ""))
            continue;
        const flags = (fields.flags || "").split(/,\s*/);
        wheelBinds.push({
            key,
            mask: Number(fields.modmask),
            ignoreMods: flags.includes("ignore_mods"),
            description: fields.description || "",
            submap: fields.submap || ""
        });
    }
    return wheelBinds;
}

function changedGestures(previous, candidate) {
    const saved = new Set(previous.bindings.map(binding => JSON.stringify(binding)));
    return candidate.bindings.filter(binding => !saved.has(JSON.stringify(binding))
        || (candidate.reverseScroll !== previous.reverseScroll && binding.gesture.direction !== "both"))
        .map(binding => binding.gesture);
}

function findConflicts(binds, gestures, reverseScroll) {
    const directions = gestures.map(gesture => {
        const axis = wheelKeys[gesture.axis];
        const mask = gesture.modifiers.reduce((value, name) => value | modifierBits[name], 0);
        if (gesture.direction === "both")
            return { mask, keys: [axis.positive, axis.negative] };
        const positive = (gesture.direction === "positive") !== reverseScroll;
        return { mask, keys: [positive ? axis.positive : axis.negative] };
    });
    return binds.filter(bind => directions.some(gesture => gesture.keys.includes(bind.key)
        && (bind.ignoreMods || bind.mask === gesture.mask)));
}

function modifiersForMask(mask) {
    return Object.keys(modifierBits).filter(name => mask & modifierBits[name]).map(name => name.toUpperCase());
}

if (typeof module !== "undefined")
    module.exports = { parseBinds, changedGestures, findConflicts, modifiersForMask };
