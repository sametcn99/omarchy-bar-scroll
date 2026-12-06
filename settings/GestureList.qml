import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.Commons as Commons
import qs.Ui as Ui
import "../core/Bindings.js" as Bindings

Controls.ScrollView {
    id: list

    required property var controller
    required property var strings
    contentWidth: availableWidth
    clip: true

    ColumnLayout {
        width: list.availableWidth
        spacing: Commons.Style.space(8)

        RowLayout {
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true
                text: list.strings.t("gestures")
                textFormat: Text.PlainText
                color: Commons.Color.popups.text
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.subtitle
                font.bold: true
            }

            Ui.Button {
                text: list.strings.t("add")
                focusable: true
                active: true
                enabled: list.controller.draft.bindings.length < Bindings.maxBindings
                onClicked: list.controller.openGesture(-1)
            }
        }

        Text {
            Layout.fillWidth: true
            visible: list.controller.draft.bindings.length === 0
            text: list.strings.t("none")
            textFormat: Text.PlainText
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.body
        }

        Repeater {
            model: list.controller.draft.bindings

            ColumnLayout {
                id: entry
                required property int index
                required property var modelData
                readonly property string details: list.controller.gestureDetails(modelData)

                Layout.fillWidth: true
                spacing: Commons.Style.space(4)

                Ui.Button {
                    Layout.fillWidth: true
                    text: list.controller.gestureName(entry.modelData)
                    tooltipText: list.strings.t("edit")
                    leftAlign: true
                    bordered: true
                    focusable: true
                    onClicked: list.controller.openGesture(entry.index)
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: Commons.Style.spacing.controlPaddingX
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
            text: list.strings.t("general")
            textFormat: Text.PlainText
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.subtitle
            font.bold: true
        }

        Ui.Toggle {
            Layout.fillWidth: true
            label: list.strings.t("enabled")
            checked: list.controller.draft.enabled
            onClicked: list.controller.setOption("enabled", !checked)
        }

        Ui.Dropdown {
            Layout.fillWidth: true
            label: list.strings.t("scope")
            options: list.controller.choices(Bindings.scopes)
            value: list.controller.draft.scope
            onChanged: function(value) { list.controller.setOption("scope", value); }
        }

        Repeater {
            model: [
                { field: "touchpad", label: "touchpad" },
                { field: "reverseScroll", label: "reverse" },
                { field: "allowCommands", label: "commands" }
            ]

            Ui.Toggle {
                required property var modelData
                Layout.fillWidth: true
                label: list.strings.t(modelData.label)
                checked: list.controller.draft[modelData.field]
                onClicked: list.controller.setOption(modelData.field, !checked)
            }
        }
    }
}
