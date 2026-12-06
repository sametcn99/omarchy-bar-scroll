import QtQuick
import qs.Ui as Ui

Ui.BarWidget {
    id: fixture

    implicitWidth: 104
    implicitHeight: barSize
    readonly property var service: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null

    property var attachedService: null

    onServiceChanged: {
        if (attachedService)
            attachedService.detach(fixture);
        attachedService = service;
        if (attachedService)
            attachedService.attach(fixture);
    }
    Component.onDestruction: if (attachedService) attachedService.detach(fixture)

    Ui.WidgetButton {
        bar: fixture.bar
        width: fixture.width
        height: fixture.height
        text: "Wheel test"
        onPressed: if (fixture.service) fixture.service.clicks++
        onWheelMoved: function(delta) {
            if (fixture.service && delta)
                fixture.service.wheels++;
        }
    }
}
