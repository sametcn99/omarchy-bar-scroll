import QtQuick
import qs.Ui as OmarchyUi
import "adapter" as Adapter
import "adapter/BarScene.js" as BarScene
import "core" as Core
import "core/Bindings.js" as Bindings
import "core/Gestures.js" as Gestures

OmarchyUi.BarWidget {
    id: root

    visible: false

    readonly property var slot: {
        // Reevaluate when the native Loader moves the widget onto its screen.
        const window = root.Window.window;
        return window && !root.inTraySection ? BarScene.findSlot(root.parent) : null;
    }
    readonly property var surface: slot ? slot.window : null
    readonly property var content: surface && "dragActive" in surface && "settle" in surface
        ? surface.contentItem : null
    readonly property string screenName: content && surface.screen ? surface.screen.name : ""
    readonly property var service: Core.ServiceLink.current
    readonly property var config: service ? service.config : null
    readonly property bool locked: !!bar && bar.sessionLocked
    property var registeredService: null
    property string registeredScreen: ""
    property var remainder: null

    function synchronize() {
        if (registeredService === service && registeredScreen === screenName)
            return;
        unregister();
        if (service && screenName) {
            service.attach(screenName);
            registeredService = service;
            registeredScreen = screenName;
        }
    }

    function unregister() {
        if (registeredService && registeredScreen)
            registeredService.detach(registeredScreen);
        registeredService = null;
        registeredScreen = "";
    }

    function handle(event, smooth) {
        const mask = event.modifiers;
        // Qt Wayland transposes Alt+wheel before exposing it to QML.
        const transpose = !!(mask & Qt.AltModifier);
        const sample = Gestures.sample(event.angleDelta, event.pixelDelta, smooth, config.reverseScroll, transpose);
        if (!sample)
            return false;

        const qtKeys = [Qt.ControlModifier, Qt.ShiftModifier, Qt.AltModifier, Qt.MetaModifier];
        const compositorMask = service.modifierMask;
        const keys = Bindings.modifiers.filter((_, index) => compositorMask >= 0
            ? !!(compositorMask & (1 << index))
            : !!(mask & qtKeys[index]));

        const along = bar.vertical ? event.y / content.height : event.x / content.width;
        const region = along < 1 / 3 ? "left" : along < 2 / 3 ? "center" : "right";
        const rule = Bindings.match(config, { axis: sample.axis, direction: sample.direction,
            modifiers: keys, monitor: screenName, region });
        if (!rule) {
            remainder = null;
            return false;
        }

        const key = [rule.index, sample.direction, sample.unit].join(":");
        const result = Gestures.collect(remainder, sample, key, Date.now());
        remainder = result.rest;
        service.submit(rule, sample.direction, result.steps, screenName);
        return true;
    }

    onScreenNameChanged: synchronize()
    onServiceChanged: synchronize()
    onConfigChanged: remainder = null
    onLockedChanged: {
        remainder = null;
        if (locked && service)
            service.discardPending();
    }
    Component.onDestruction: unregister()

    Adapter.WheelSurface {
        parent: root.content
        scope: root.config ? root.config.scope : "empty"
        touchpad: !!root.config && root.config.touchpad
        suspended: !root.config || !root.config.enabled || root.locked || !root.surface
            || root.surface.dragActive || root.surface.underFullscreen || root.surface.settle !== ""
        handleWheel: root.handle
    }
}
