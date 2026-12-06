import QtQuick
import QtQuick.Layouts
import qs.Commons as Commons
import qs.Ui as Ui
import "../core/Bindings.js" as Bindings

FocusScrollView {
    id: list

    required property var controller
    required property var strings
    required property var bindings
    property bool readOnly: false
    keyboardScrollable: readOnly
    Accessible.name: strings.t("gestures")

    function focusGesture(index) {
        if (!visible)
            return false;
        if (readOnly) {
            forceActiveFocus(Qt.TabFocusReason);
            return true;
        }
        const entry = rows.itemAt(Math.min(index < 0 && !addButton.enabled ? 0 : index, rows.count - 1));
        const target = entry ? entry.editButton : addButton;
        if (!target.enabled)
            return false;
        target.forceActiveFocus(Qt.TabFocusReason);
        return true;
    }

    ColumnLayout {
        width: list.availableWidth
        spacing: Commons.Style.space(8)

        RowLayout {
            Layout.fillWidth: true
            visible: !list.readOnly

            Text {
                Layout.fillWidth: true
                text: list.strings.t("gestures")
                textFormat: Text.PlainText
                color: Commons.Color.popups.text
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.subtitle
                font.bold: true
            }

            Button {
                id: addButton
                text: list.strings.t("add")
                active: true
                enabled: list.bindings.length < Bindings.maxBindings
                onClicked: list.controller.openGesture(-1)
            }
        }

        Text {
            Layout.fillWidth: true
            visible: list.bindings.length === 0
            text: list.strings.t("none")
            textFormat: Text.PlainText
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.body
        }

        Repeater {
            id: rows
            model: list.bindings

            ColumnLayout {
                id: entry
                required property int index
                required property var modelData
                readonly property alias editButton: editGesture
                readonly property string details: list.controller.gestureDetails(modelData)

                Layout.fillWidth: true
                spacing: Commons.Style.space(4)

                Button {
                    id: editGesture
                    readonly property Item focusBounds: entry
                    Layout.fillWidth: true
                    visible: !list.readOnly
                    text: list.controller.gestureName(entry.modelData)
                    tooltipText: list.strings.t("edit")
                    leftAlign: true
                    bordered: true
                    Accessible.description: entry.details
                    onClicked: list.controller.openGesture(entry.index)
                }

                Text {
                    Layout.fillWidth: true
                    visible: list.readOnly
                    text: list.controller.gestureName(entry.modelData)
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.body
                    font.bold: true
                    wrapMode: Text.Wrap
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: list.readOnly ? 0 : Commons.Style.spacing.controlPaddingX
                    visible: entry.details !== ""
                    text: entry.details
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.caption
                    wrapMode: Text.Wrap
                }
            }
        }

        Text {
            Layout.topMargin: Commons.Style.space(8)
            visible: !list.readOnly
            text: list.strings.t("general")
            textFormat: Text.PlainText
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.subtitle
            font.bold: true
        }

        Ui.Toggle {
            id: enabledToggle
            Layout.fillWidth: true
            visible: !list.readOnly
            label: list.strings.t("enabled")
            checked: list.controller.draft.enabled
            Accessible.role: Accessible.CheckBox
            Accessible.name: label
            Accessible.checkable: true
            Accessible.checked: checked
            Accessible.onToggleAction: enabledToggle.clicked()
            onClicked: list.controller.setOption("enabled", !checked)
        }

        Choice {
            id: scopeChoice
            Layout.fillWidth: true
            visible: !list.readOnly
            label: list.strings.t("scope")
            options: list.controller.choices(Bindings.scopes)
            value: list.controller.draft.scope
            onChanged: function(value) { list.controller.setOption("scope", value); }
            onPopupOpenChanged: list.controller.choicePopupChanged(scopeChoice)
            onNavigationRequested: event => list.controller.navigate(event)
        }

        Repeater {
            model: [
                { field: "touchpad", label: "touchpad" },
                { field: "reverseScroll", label: "reverse" },
                { field: "allowCommands", label: "commands" }
            ]

            Ui.Toggle {
                id: toggle
                required property var modelData
                Layout.fillWidth: true
                visible: !list.readOnly
                label: list.strings.t(modelData.label)
                checked: list.controller.draft[modelData.field]
                Accessible.role: Accessible.CheckBox
                Accessible.name: label
                Accessible.checkable: true
                Accessible.checked: checked
                Accessible.onToggleAction: toggle.clicked()
                onClicked: list.controller.setOption(modelData.field, !checked)
            }
        }
    }
}
