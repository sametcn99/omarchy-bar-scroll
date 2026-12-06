import QtQuick
import Quickshell.Hyprland
import Quickshell.Services.Mpris

QtObject {
    function address(toplevel) {
        const raw = toplevel ? String(toplevel.address) : "";
        const hex = raw.replace(/^0x/i, "");
        return /^[0-9a-f]+$/i.test(hex) ? "0x" + hex : "";
    }

    function workspace(monitor, positive) {
        const active = monitor.activeWorkspace ? monitor.activeWorkspace.id : -1;
        if (active < 1 || !/^[A-Za-z0-9][A-Za-z0-9_.:-]{0,63}$/.test(monitor.name))
            return "Bar monitor has no regular workspace";
        // Omarchy 4.6 organizes each output into ten slots. Its own dispatcher
        // resolves the connector to its workspace block.
        const position = (active - 1) % 10 + 1;
        const next = Math.max(1, Math.min(10, position + (positive ? 1 : -1)));
        if (next !== position)
            Hyprland.dispatch("o.workspaces.focus(" + next + ", " + JSON.stringify(monitor.name) + ")");
        return "";
    }

    function window(monitor, positive) {
        const workspace = monitor.activeWorkspace;
        if (!workspace)
            return "Bar monitor has no active workspace";
        const addresses = Hyprland.toplevels.values
            .filter(toplevel => toplevel.monitor === monitor && toplevel.workspace === workspace)
            .map(address).filter(value => value).sort();
        if (!addresses.length)
            return "No windows on this monitor's active workspace";
        const index = addresses.indexOf(address(Hyprland.activeToplevel));
        const offset = index === -1 ? (positive ? 0 : addresses.length - 1)
            : (index + addresses.length + (positive ? 1 : -1)) % addresses.length;
        if (offset !== index)
            Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + addresses[offset] + "\" })");
        return "";
    }

    function media(action, positive, steps) {
        const seek = action.type === "media-seek";
        const candidates = Mpris.players.values.filter(player => player.canControl
            && (seek ? player.canSeek : positive ? player.canGoNext : player.canGoPrevious));
        const player = candidates.find(entry => entry.isPlaying) || candidates[0];
        if (!player)
            return "No compatible media player";
        if (seek)
            player.seek(action.step * steps * (positive ? 1 : -1));
        else if (positive)
            player.next();
        else
            player.previous();
        return "";
    }

    function run(job) {
        const positive = job.direction === "positive";
        if (job.action.type === "media" || job.action.type === "media-seek")
            return media(job.action, positive, job.steps);

        const monitor = Hyprland.monitors.values.find(entry => entry.name === job.monitor);
        if (!monitor)
            return "Bar monitor is unavailable";
        if (job.action.type === "workspace")
            return workspace(monitor, positive);
        if (job.action.type === "window")
            return window(monitor, positive);
        return "Action unavailable";
    }
}
