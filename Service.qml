import QtQuick
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import "core" as Core

Item {
    id: root

    property var manifest: null
    readonly property alias store: configStore
    readonly property alias config: configStore.config
    readonly property alias actionError: executor.lastError
    property var screens: ({})

    function attach(screen) {
        const next = Object.assign({}, screens);
        next[screen] = (next[screen] || 0) + 1;
        screens = next;
    }

    function detach(screen) {
        const next = Object.assign({}, screens);
        if (next[screen] > 1)
            next[screen]--;
        else
            delete next[screen];
        screens = next;
    }

    function submit(binding, direction, steps, monitor) {
        if (steps > 0)
            executor.enqueue(binding.action, direction, steps, monitor, binding.index);
    }

    function discardPending() {
        executor.discardPending();
    }

    function runNative(job) {
        if (job.action.type === "workspace") {
            const monitor = Hyprland.monitors.values.find(entry => entry.name === job.monitor);
            const active = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1;
            if (active < 1 || !/^[A-Za-z0-9][A-Za-z0-9_.:-]{0,63}$/.test(job.monitor))
                return "Bar monitor is unavailable";
            const position = (active - 1) % 10 + 1;
            const next = Math.max(1, Math.min(10, position + (job.direction === "positive" ? 1 : -1)));
            if (next !== position)
                Hyprland.dispatch("o.workspaces.focus(" + next + ", " + JSON.stringify(job.monitor) + ")");
            return "";
        }

        if (job.action.type === "media") {
            const positive = job.direction === "positive";
            const playable = Mpris.players.values.filter(player => player.canControl
                && (positive ? player.canGoNext : player.canGoPrevious));
            const player = playable.find(entry => entry.isPlaying) || playable[0];
            if (!player)
                return "No compatible media player";
            if (positive)
                player.next();
            else
                player.previous();
            return "";
        }

        return "Action unavailable";
    }

    onConfigChanged: discardPending()

    Core.ConfigStore { id: configStore }

    Core.ActionExecutor {
        id: executor
        runNative: root.runNative
    }

    IpcHandler {
        target: "sametcn99.bar-scroll"

        function status(): string {
            return JSON.stringify({
                enabled: root.config ? root.config.enabled : false,
                screens: Object.keys(root.screens).sort(),
                configError: configStore.loadError,
                actionError: executor.lastError,
                completed: executor.completed
            });
        }
    }
}
