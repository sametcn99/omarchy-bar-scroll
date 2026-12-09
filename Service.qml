import QtQuick
import Quickshell.Io
import "core" as Core

Item {
    id: root

    property var manifest: null
    readonly property alias store: configStore
    readonly property alias config: configStore.config
    readonly property alias actionError: executor.lastError
    readonly property alias modifierMask: modifierState.mask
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

    onConfigChanged: discardPending()
    Component.onCompleted: Core.ServiceLink.current = root
    Component.onDestruction: {
        if (Core.ServiceLink.current === root)
            Core.ServiceLink.current = null;
    }

    Core.ConfigStore { id: configStore }
    Core.NativeActions { id: nativeActions }
    Core.ModifierState {
        id: modifierState
        tracking: !!root.config && root.config.enabled && Object.keys(root.screens).length > 0
            && root.config.bindings.some(binding => binding.gesture.modifiers.length > 0)
    }

    Core.ActionExecutor {
        id: executor
        runNative: nativeActions.run
    }

    IpcHandler {
        target: "sametcn99.bar-scroll"

        function status(): string {
            return JSON.stringify({
                enabled: root.config ? root.config.enabled : false,
                screens: Object.keys(root.screens).sort(),
                compositorModifiers: modifierState.mask >= 0,
                configError: configStore.loadError,
                configRevision: configStore.revision,
                actionError: executor.lastError,
                completed: executor.completed
            });
        }
    }
}
