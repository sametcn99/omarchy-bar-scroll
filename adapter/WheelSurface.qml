import QtQuick
import "BarScene.js" as BarScene

MouseArea {
    id: wheelArea

    required property var handleWheel
    property string scope: "empty"
    property bool touchpad: false
    property bool suspended: false

    anchors.fill: parent
    acceptedButtons: Qt.NoButton
    scrollGestureEnabled: touchpad
    enabled: parent !== null && !suspended
    z: scope === "fallback" ? -1 : 100

    onWheel: function(event) {
        const available = event.buttons === Qt.NoButton
            && (scope !== "empty" || !BarScene.widgetAt(parent, wheelArea, event.x, event.y));
        event.accepted = available && handleWheel(event);
    }
}
