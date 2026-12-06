import QtQuick
import Quickshell.Io

Item {
    id: fixture
    property int wheels: 0
    property int clicks: 0

    IpcHandler {
        target: "test.bar-scroll-fixture"

        function status(): string {
            return JSON.stringify({ wheels: fixture.wheels, clicks: fixture.clicks });
        }
    }
}
