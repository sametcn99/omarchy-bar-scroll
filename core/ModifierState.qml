import QtQuick
import Quickshell.Hyprland

Item {
    id: root

    required property bool tracking
    readonly property int mask: currentMask
    readonly property bool active: tracking && Hyprland.usingLua
    readonly property string owner: Date.now() + "-" + Math.random().toString(36).slice(2)
    property int currentMask: -1

    // Hyprland sends Wayland keyboard modifiers to the keyboard-focused client.
    // Publish only the four modifier bits so wheel matching also works without focus.
    function start() {
        Hyprland.dispatch(`(function()
            if not hl.is_key_down then return hl.dsp.no_op() end
            local previous = sametcn99_bar_scroll_modifiers
            if previous and previous.owner == "${owner}" then
                return previous.snapshot(true)
            end
            if previous then previous.stop() end

            local pending, last_mask
            local function snapshot(force)
                local mask = 0
                local keys = { "Control", "Shift", "Alt", "Super" }
                for index, key in ipairs(keys) do
                    if hl.is_key_down(key .. "_L") or hl.is_key_down(key .. "_R") then
                        mask = mask | (1 << (index - 1))
                    end
                end
                if not force and mask == last_mask then return hl.dsp.no_op() end
                last_mask = mask
                return hl.dsp.event("sametcn99.bar-scroll.modifiers,${owner}," .. mask)
            end

            local ok, subscription = pcall(hl.on, "input.keyboard.key", function(_, _, state)
                if pending or state == 2 then return end
                -- The key event fires before Hyprland updates its pressed keys.
                pending = hl.timer(function()
                    pending = nil
                    hl.dispatch(snapshot(false))
                end, { timeout = 1, type = "oneshot" })
            end)
            if not ok or not subscription then return hl.dsp.no_op() end

            sametcn99_bar_scroll_modifiers = {
                owner = "${owner}",
                snapshot = snapshot,
                stop = function()
                    subscription:remove()
                    if pending then pending:set_enabled(false) end
                    sametcn99_bar_scroll_modifiers = nil
                end,
            }
            return snapshot(true)
        end)()`);
    }

    function stop() {
        if (!Hyprland.usingLua)
            return;
        Hyprland.dispatch(`(function()
            local current = sametcn99_bar_scroll_modifiers
            if current and current.owner == "${owner}" then current.stop() end
            return hl.dsp.no_op()
        end)()`);
    }

    onActiveChanged: {
        currentMask = -1;
        if (active)
            start();
        else
            stop();
    }
    Component.onCompleted: { if (active) start(); }
    Component.onDestruction: { if (active) stop(); }

    Connections {
        target: Hyprland
        enabled: root.active

        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                root.currentMask = -1;
                root.start();
            } else if (event.name === "custom") {
                const [name, owner, digits] = event.data.split(",");
                if (name === "sametcn99.bar-scroll.modifiers" && owner === root.owner
                        && /^(?:[0-9]|1[0-5])$/.test(digits))
                    root.currentMask = Number(digits);
            }
        }
    }
}
