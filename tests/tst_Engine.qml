import QtQuick
import QtTest
import "../core/Bindings.js" as Bindings
import "../core/Gestures.js" as Gestures

TestCase {
    name: "EngineInQml"

    function test_qmlRuntime() {
        const config = Bindings.parse(JSON.stringify(Bindings.defaults()));
        const sample = Gestures.sample(Qt.point(0, 120), Qt.point(0, 0), false, false);
        const binding = Bindings.match(config, {
            axis: sample.axis, direction: sample.direction, modifiers: [], monitor: "DP-1", region: "center"
        });
        compare(binding.action.type, "volume");
        compare(Gestures.collect(null, sample, "volume", 0).steps, 1);
        compare(Bindings.newBinding(config.bindings).gesture.modifiers, ["ctrl"]);
    }
}
