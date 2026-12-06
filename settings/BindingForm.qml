import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.Commons as Commons
import qs.Ui as Ui
import "../core/Bindings.js" as Bindings

Controls.ScrollView {
    id: form

    required property var controller
    required property var strings
    contentWidth: availableWidth
    clip: true

    ColumnLayout {
        width: form.availableWidth
        spacing: Commons.Style.space(8)

        ColumnLayout {
            Layout.fillWidth: true
            visible: !!form.controller.editingBinding

            Text {
                text: strings.t("modifiers")
                textFormat: Text.PlainText
                color: Commons.Color.popups.text
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.body
            }

            Flow {
                Layout.fillWidth: true
                spacing: Commons.Style.space(6)

                Repeater {
                    model: Bindings.modifiers

                    Ui.Button {
                        required property string modelData
                        text: modelData.toUpperCase()
                        selected: form.controller.editingBinding ? form.controller.editingBinding.gesture.modifiers.includes(modelData) : false
                        focusable: true
                        bordered: true
                        onClicked: form.controller.toggleModifier(modelData)
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: form.availableWidth >= Commons.Style.space(380) ? 2 : 1
            visible: !!form.controller.editingBinding

            Repeater {
                model: [
                    { field: "axis", label: "axis", options: Bindings.axes },
                    { field: "direction", label: "direction", options: Bindings.directions },
                    { field: "region", label: "region", options: Bindings.regions },
                    { field: "monitor", label: "monitor", options: Array.from(new Set(["any", form.controller.editingBinding ? form.controller.editingBinding.gesture.monitor : "any"]
                        .concat(form.controller.service ? Object.keys(form.controller.service.screens).sort() : []))) }
                ]

                Ui.Dropdown {
                    required property var modelData
                    Layout.fillWidth: true
                    label: strings.t(modelData.label)
                    options: modelData.options.map(value => ({
                        value, label: modelData.field === "monitor" && value !== "any" ? value : strings.t(value) }))
                    value: form.controller.editingBinding ? form.controller.editingBinding.gesture[modelData.field] : ""
                    onChanged: function(value) { form.controller.updateGesture(modelData.field, value); }
                }
            }

            Ui.Dropdown {
                Layout.fillWidth: true
                label: strings.t("action")
                options: form.controller.choices(Bindings.actionTypes)
                value: form.controller.editingBinding ? form.controller.editingBinding.action.type : ""
                onChanged: function(value) { form.controller.updateAction(value); }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: !!form.controller.editingBinding && form.controller.editingBinding.action.step !== undefined

                Text {
                    text: strings.t(form.controller.editingBinding && form.controller.editingBinding.action.type === "media-seek" ? "seconds" : "step")
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.body
                }

                Ui.TextField {
                    id: stepField
                    readonly property string stepText: form.controller.editingBinding
                        ? String(form.controller.editingBinding.action.step || "") : ""

                    Layout.fillWidth: true
                    text: stepText
                    validator: IntValidator { bottom: 1; top: 20 }
                    onTextEdited: {
                        if (acceptableInput)
                            form.controller.updateActionParameters({ type: form.controller.editingBinding.action.type, step: Number(text) });
                    }
                    onEditingFinished: text = Qt.binding(function() { return stepField.stepText; })
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: !!form.controller.editingBinding && ["command", "sequence"].includes(form.controller.editingBinding.action.type)
            text: strings.t(form.controller.editingBinding && form.controller.editingBinding.action.type === "sequence" ? "sequenceJson" : "useJson")
            textFormat: Text.PlainText
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.caption
        }

    }
}
