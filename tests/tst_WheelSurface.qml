import QtQuick
import QtTest
import "../adapter" as Adapter

Item {
    width: 300
    height: 80

    Item {
        id: nativeBar
        anchors.fill: parent

        Item {
            width: 80
            height: 80
            property string widgetKey: "test-widget"
            property Item widgetRoom: target
            property Item activeItem: target
            property var window: null

            MouseArea {
                id: target
                anchors.fill: parent
                onClicked: tests.clicks++
                onWheel: function(event) {
                    tests.widgetEvents++;
                    event.accepted = tests.widgetAccepts;
                }
            }
        }

        Item {
            id: clipParent
            x: 90
            width: 25
            height: 80
            clip: true

            Item {
                x: 30
                width: 30
                height: 80
                property string widgetKey: "overflow-widget"
                property Item widgetRoom: this
                property Item activeItem: this
                property var window: null
            }
        }

        Adapter.WheelSurface {
            id: adapter
            handleWheel: function(event, smooth) {
                tests.gestures++;
                tests.smooth = smooth;
                tests.modifiers = event.modifiers;
                return tests.accept;
            }
        }
    }

    TestCase {
        id: tests
        name: "WheelSurface"
        when: windowShown

        property int gestures
        property int widgetEvents
        property int clicks
        property int modifiers
        property bool accept
        property bool widgetAccepts
        property bool smooth

        function init() {
            gestures = 0;
            widgetEvents = 0;
            clicks = 0;
            modifiers = 0;
            accept = true;
            widgetAccepts = true;
            smooth = false;
            target.visible = true;
            clipParent.clip = true;
            adapter.scope = "empty";
            adapter.touchpad = false;
            adapter.suspended = false;
        }

        function test_emptyScopeAndModifier() {
            mouseWheel(nativeBar, 180, 30, 0, 120, Qt.NoButton, Qt.ControlModifier);
            compare(gestures, 1);
            compare(modifiers, Qt.ControlModifier);
            mouseWheel(nativeBar, 20, 30, 0, 120);
            compare(gestures, 1);
            compare(widgetEvents, 1);
        }

        function test_fallback() {
            adapter.scope = "fallback";
            mouseWheel(nativeBar, 20, 30, 0, 120);
            mouseWheel(nativeBar, 180, 30, 0, -120);
            compare(widgetEvents, 1);
            compare(gestures, 1);
        }

        function test_overrideOnlyConsumesHandledWheel() {
            adapter.scope = "override";
            mouseWheel(nativeBar, 20, 30, 0, 120);
            compare(gestures, 1);
            compare(widgetEvents, 0);
            accept = false;
            mouseWheel(nativeBar, 20, 30, 0, 120);
            compare(widgetEvents, 1);
        }

        function test_fallbackRunsAfterAWidgetDeclines() {
            adapter.scope = "fallback";
            widgetAccepts = false;
            mouseWheel(nativeBar, 20, 30, 0, 120);
            compare(widgetEvents, 1);
            compare(gestures, 1);
        }

        function test_hiddenAndClippedWidgetsLeaveEmptySpace() {
            target.visible = false;
            mouseWheel(nativeBar, 20, 30, 0, 120);
            mouseWheel(nativeBar, 130, 30, 0, 120);
            compare(gestures, 2);
            compare(widgetEvents, 0);

            clipParent.clip = false;
            mouseWheel(nativeBar, 130, 30, 0, 120);
            compare(gestures, 2);
        }

        function test_physicalWheelUsesOnePathWithTouchpadEnabled() {
            adapter.touchpad = true;
            mouseWheel(nativeBar, 180, 30, 0, 120);
            compare(gestures, 1);
            compare(smooth, false);
        }

        function test_wheelWhilePressedPassesThroughOverride() {
            adapter.scope = "override";
            mouseWheel(nativeBar, 20, 30, 0, 120, Qt.LeftButton);
            compare(gestures, 0);
            compare(widgetEvents, 1);
        }

        function test_clickAndSuspend() {
            adapter.scope = "override";
            mouseClick(nativeBar, 20, 30);
            compare(clicks, 1);
            adapter.suspended = true;
            mouseWheel(nativeBar, 20, 30, 0, 120);
            compare(gestures, 0);
            compare(widgetEvents, 1);
        }
    }
}
