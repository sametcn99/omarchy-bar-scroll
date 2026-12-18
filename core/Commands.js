function commandFor(action, direction, steps, monitor) {
    const positive = direction === "positive";
    const amount = steps * action.step;
    switch (action.type) {
    case "volume":
        return ["omarchy", "audio", "output", "volume", (positive ? "+" : "-") + Math.min(100, amount)];
    case "brightness":
        if (!monitor)
            return null;
        // Downward jobs read the target screen first, then write an absolute value.
        return ["omarchy", "brightness", "display", "--monitor", monitor]
            .concat(positive ? ["+" + amount + "%"] : []);
    case "microphone":
        return ["wpctl", "set-volume", "--limit", "1.0", "@DEFAULT_AUDIO_SOURCE@",
            Math.min(100, amount) + (positive ? "%+" : "%-")];
    case "keyboard-light":
        return ["omarchy", "brightness", "keyboard", positive ? "up" : "down"];
    case "command":
        return action[direction];
    default:
        return null;
    }
}

function brightnessTarget(action, steps, output) {
    const value = output.trim();
    if (!/^(100|[1-9]?[0-9])$/.test(value))
        throw new Error("Invalid display brightness");
    const current = Number(value);
    const minimum = action.minimum === 0 ? 0 : 1;
    if (current <= minimum)
        return null;

    // Preserve Omarchy's finer 5% steps near black even for merged wheel events.
    let target = current;
    for (let i = 0; i < steps && target > minimum; i++)
        target -= action.step === 5 && target <= 5 ? 1 : action.step;
    return Math.max(minimum, target);
}

if (typeof module !== "undefined")
    module.exports = { commandFor, brightnessTarget };
