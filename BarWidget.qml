import QtQuick
import qs.Ui as OmarchyUi
import "adapter" as Adapter
import "adapter/BarScene.js" as BarScene

OmarchyUi.BarWidget {
    id: root

    visible: false

    readonly property var slot: {
        // Reading the attached window makes this binding run when a Loader
        // moves the widget from the pool to its screen.
        const window = root.Window.window;
        return window && !root.inTraySection ? BarScene.findSlot(root.parent) : null;
    }
    readonly property var surface: slot ? slot.window : null
    readonly property var content: surface && "dragActive" in surface && "settle" in surface
        ? surface.contentItem : null
    readonly property string screenName: surface && surface.screen ? surface.screen.name : ""

    Adapter.WheelSurface {
        parent: root.content
        suspended: !root.surface || root.surface.dragActive || root.surface.underFullscreen
            || root.surface.settle !== ""
        handleWheel: function(event) {
            console.info("Bar Scroll wheel", root.screenName, event.angleDelta.x, event.angleDelta.y, event.modifiers);
            return true;
        }
    }
}
