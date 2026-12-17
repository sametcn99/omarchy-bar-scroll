import QtQuick
import "BarScene.js" as BarScene

Item {
    id: wheelArea

    required property var handleWheel
    property string scope: "empty"
    property bool touchpad: false
    property bool suspended: false

    anchors.fill: parent
    enabled: parent !== null && !suspended
    z: scope === "fallback" ? -1 : 100

    function deliver(event, smooth) {
        const available = event.buttons === Qt.NoButton
            && (scope !== "empty" || !BarScene.widgetAt(parent, wheelArea, event.x, event.y));
        event.accepted = available && handleWheel(event, smooth);
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: undefined
        enabled: wheelArea.enabled && wheelArea.touchpad
        onWheel: function(event) { wheelArea.deliver(event, true); }
    }

    // The upper area accepts physical wheels first. Qt passes touchpad
    // gestures to the lower area without changing physical wheel units.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: undefined
        scrollGestureEnabled: false
        enabled: wheelArea.enabled
        onWheel: function(event) { wheelArea.deliver(event, false); }
    }
}
