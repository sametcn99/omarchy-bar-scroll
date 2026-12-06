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

        Ui.Toggle {
            Layout.fillWidth: true
            label: strings.t("enabled")
            checked: form.controller.draft.enabled
            onClicked: form.controller.setOption("enabled", !checked)
        }

        Ui.Dropdown {
            Layout.fillWidth: true
            label: strings.t("scope")
            options: form.controller.choices(Bindings.scopes)
            value: form.controller.draft.scope
            onChanged: function(value) { form.controller.setOption("scope", value); }
        }

        GridLayout {
            id: bindingSelector
            Layout.fillWidth: true
            columns: form.availableWidth >= Commons.Style.space(475) ? 3 : 2

            Ui.Dropdown {
                Layout.fillWidth: true
                Layout.columnSpan: bindingSelector.columns === 2 ? 2 : 1
                label: strings.t("binding")
                options: form.controller.draft.bindings.length ? form.controller.draft.bindings.map((rule, index) => ({
                    value: String(index), label: form.controller.gestureName(rule) })) : [strings.t("none")]
                value: form.controller.draft.bindings.length ? String(form.controller.selected) : strings.t("none")
                enabled: form.controller.draft.bindings.length > 0
                onChanged: function(value) { form.controller.selected = Number(value); }
            }
            Ui.Button {
                text: strings.t("add")
                focusable: true
                enabled: form.controller.draft.bindings.length < Bindings.maxBindings
                onClicked: form.controller.addBinding()
            }
            Ui.Button {
                text: strings.t("remove")
                enabled: !!form.controller.binding
                focusable: true
                onClicked: form.controller.removeBinding()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: !!form.controller.binding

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
                        selected: form.controller.binding ? form.controller.binding.gesture.modifiers.includes(modelData) : false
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
            visible: !!form.controller.binding

            Repeater {
                model: [
                    { field: "axis", label: "axis", options: Bindings.axes },
                    { field: "direction", label: "direction", options: Bindings.directions },
                    { field: "region", label: "region", options: Bindings.regions },
                    { field: "monitor", label: "monitor", options: Array.from(new Set(["any", form.controller.binding ? form.controller.binding.gesture.monitor : "any"]
                        .concat(form.controller.service ? Object.keys(form.controller.service.screens).sort() : []))) }
                ]

                Ui.Dropdown {
                    required property var modelData
                    Layout.fillWidth: true
                    label: strings.t(modelData.label)
                    options: modelData.options.map(value => ({
                        value, label: modelData.field === "monitor" && value !== "any" ? value : strings.t(value) }))
                    value: form.controller.binding ? form.controller.binding.gesture[modelData.field] : ""
                    onChanged: function(value) { form.controller.updateGesture(modelData.field, value); }
                }
            }

            Ui.Dropdown {
                Layout.fillWidth: true
                label: strings.t("action")
                options: form.controller.choices(Bindings.actionTypes)
                value: form.controller.binding ? form.controller.binding.action.type : ""
                onChanged: function(value) { form.controller.updateAction(value); }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: !!form.controller.binding && form.controller.binding.action.step !== undefined

                Text {
                    text: strings.t(form.controller.binding && form.controller.binding.action.type === "media-seek" ? "seconds" : "step")
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.body
                }

                Ui.TextField {
                    Layout.fillWidth: true
                    text: form.controller.binding ? String(form.controller.binding.action.step || "") : ""
                    validator: IntValidator { bottom: 1; top: 20 }
                    onTextEdited: {
                        if (acceptableInput)
                            form.controller.updateBinding({ gesture: form.controller.binding.gesture,
                                action: { type: form.controller.binding.action.type, step: Number(text) } });
                    }
                    onEditingFinished: text = form.controller.binding ? String(form.controller.binding.action.step || "") : ""
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: !!form.controller.binding && ["command", "sequence"].includes(form.controller.binding.action.type)
            text: strings.t(form.controller.binding && form.controller.binding.action.type === "sequence" ? "sequenceJson" : "useJson")
            textFormat: Text.PlainText
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.caption
        }

        Repeater {
            model: ["touchpad", "reverseScroll", "allowCommands"]

            Ui.Toggle {
                required property string modelData
                Layout.fillWidth: true
                label: strings.t(modelData === "reverseScroll" ? "reverse"
                    : modelData === "allowCommands" ? "commands" : modelData)
                checked: form.controller.draft[modelData]
                onClicked: form.controller.setOption(modelData, !checked)
            }
        }
    }
}
