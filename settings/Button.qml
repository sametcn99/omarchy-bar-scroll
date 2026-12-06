import QtQuick
import qs.Ui as Ui

Ui.Button {
    id: button
    focusable: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: if (button.enabled) button.clicked()
}
