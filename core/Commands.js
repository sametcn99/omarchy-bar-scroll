function commandFor(action, direction, steps, monitor) {
    const positive = direction === "positive";
    const amount = steps * action.step;
    switch (action.type) {
    case "volume":
        return ["omarchy", "audio", "output", "volume", (positive ? "+" : "-") + Math.min(100, amount)];
    case "brightness":
        if (!monitor)
            return null;
        return ["omarchy", "brightness", "display", "--monitor", monitor,
            positive ? "+" + amount + "%" : amount + "%-"];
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

if (typeof module !== "undefined")
    module.exports = { commandFor };
