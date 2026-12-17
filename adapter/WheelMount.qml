import QtQuick

// The bar must own the input surface in both the QObject and visual trees.
// A widget-owned item reparented to contentItem can outlive the bar window.
QtObject {
    id: mount

    required property Item target
    required property var handleWheel
    property string scope: "empty"
    property bool touchpad: false
    property bool suspended: false

    property Item surface: null
    property bool ready: false
    readonly property Component factory: Component {
        WheelSurface {
            scope: mount.scope
            touchpad: mount.touchpad
            suspended: mount.suspended
            handleWheel: mount.handleWheel
        }
    }

    function release() {
        if (!surface)
            return;
        // destroy() is deferred. Stop delivery immediately on a bar switch.
        surface.enabled = false;
        surface.destroy();
        surface = null;
    }

    function synchronize() {
        if (!ready)
            return;
        release();
        if (target)
            surface = factory.createObject(target);
    }

    onTargetChanged: synchronize()
    Component.onCompleted: {
        ready = true;
        synchronize();
    }
    Component.onDestruction: {
        ready = false;
        release();
    }
}
