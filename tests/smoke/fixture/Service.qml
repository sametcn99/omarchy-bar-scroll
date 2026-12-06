import QtQuick
import Quickshell.Io

Item {
    id: fixture
    property int wheels: 0
    property int clicks: 0
    property var widgets: []

    function attach(widget) {
        widgets = widgets.concat(widget);
    }

    function detach(widget) {
        widgets = widgets.filter(item => item && item !== widget);
    }

    function widgetCenter() {
        const widget = widgets.find(item => item && item.visible && item.width > 0 && item.height > 0
            && item.Window.window);
        if (!widget)
            return null;
        const point = widget.mapToItem(null, widget.width / 2, widget.height / 2);
        return { x: Math.round(point.x), y: Math.round(point.y) };
    }

    IpcHandler {
        target: "test.bar-scroll-fixture"

        function status(): string {
            return JSON.stringify({ wheels: fixture.wheels, clicks: fixture.clicks, point: fixture.widgetCenter() });
        }
    }
}
