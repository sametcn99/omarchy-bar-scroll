import QtQuick
import QtTest
import "../adapter" as Adapter

Item {
    id: scene
    width: 300
    height: 80
    property int gestures: 0

    Component {
        id: barFactory
        Item { anchors.fill: parent }
    }

    Component {
        id: widgetFactory
        Adapter.WheelMount {
            handleWheel: function(event, smooth) {
                scene.gestures++;
                return true;
            }
        }
    }

    Component {
        id: windowFactory
        Window {
            width: 300
            height: 40
            visible: true
        }
    }

    TestCase {
        name: "WheelMount"
        when: windowShown

        function test_barDestroyedFirst() {
            const mount = createTemporaryObject(widgetFactory, scene, {target: null});
            for (let i = 0; i < 20; i++) {
                const bar = createTemporaryObject(barFactory, scene);
                mount.target = bar;
                compare(mount.surface.parent, bar);
                compare(bar.children.length, 1);
                mouseMove(bar, 100, 20);
                bar.destroy();
                tryCompare(mount, "target", null);
                tryCompare(mount, "surface", null);
            }
        }

        function test_windowRemovedUnderPointer() {
            const mount = createTemporaryObject(widgetFactory, scene, {target: null});
            for (let i = 0; i < 10; i++) {
                const window = createTemporaryObject(windowFactory, null);
                mount.target = window.contentItem;
                tryVerify(() => mount.surface.width === 300);
                mouseMove(window.contentItem, 150, 20);
                scene.gestures = 0;
                mouseWheel(window.contentItem, 150, 20, 0, 120);
                compare(scene.gestures, 1);
                window.destroy();
                tryCompare(mount, "target", null);
                tryCompare(mount, "surface", null);
            }
        }

        function test_widgetDestroyedFirst() {
            const bar = createTemporaryObject(barFactory, scene);
            const mount = createTemporaryObject(widgetFactory, scene, {target: bar});
            compare(bar.children.length, 1);
            mount.destroy();
            tryVerify(() => bar.children.length === 0);
        }

        function test_replaceWhileDelivering() {
            const first = createTemporaryObject(barFactory, scene);
            const second = createTemporaryObject(barFactory, scene);
            const mount = createTemporaryObject(widgetFactory, scene, {target: first});
            const old = mount.surface;
            mount.target = second;
            verify(!old.enabled);
            compare(mount.surface.parent, second);
            mount.suspended = true;
            scene.gestures = 0;
            mouseWheel(scene, 100, 20, 0, 120);
            compare(scene.gestures, 0);
            mount.suspended = false;
            mouseWheel(scene, 100, 20, 0, 120);
            compare(scene.gestures, 1);
            tryVerify(() => first.children.length === 0);
            mount.target = null;
            tryVerify(() => second.children.length === 0);
        }
    }
}
