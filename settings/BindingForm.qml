import QtQuick
import QtQuick.Layouts
import qs.Commons as Commons
import qs.Ui as Ui
import "../core/Bindings.js" as Bindings

FocusScrollView {
    id: form

    required property var controller
    required property var strings

    function focusFirst() {
        modifierButtons.itemAt(0)?.forceActiveFocus(Qt.TabFocusReason);
    }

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
                    id: modifierButtons
                    model: Bindings.modifiers

                    Button {
                        required property string modelData
                        text: modelData.toUpperCase()
                        selected: form.controller.editingBinding ? form.controller.editingBinding.gesture.modifiers.includes(modelData) : false
                        bordered: true
                        Accessible.role: Accessible.CheckBox
                        Accessible.checkable: true
                        Accessible.checked: selected
                        Accessible.onToggleAction: form.controller.toggleModifier(modelData)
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

                Choice {
                    id: choice
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    label: strings.t(modelData.label)
                    options: modelData.options.map(value => ({
                        value, label: modelData.field === "monitor" && value !== "any" ? value : strings.t(value) }))
                    value: form.controller.editingBinding ? form.controller.editingBinding.gesture[modelData.field] : ""
                    onChanged: function(value) { form.controller.updateGesture(modelData.field, value); }
                    onPopupOpenChanged: form.controller.choicePopupChanged(choice)
                    onNavigationRequested: event => form.controller.navigate(event)
                }
            }

            Choice {
                id: actionChoice
                Layout.fillWidth: true
                label: strings.t("action")
                options: form.controller.choices(Bindings.actionTypes)
                value: form.controller.editingBinding ? form.controller.editingBinding.action.type : ""
                onChanged: function(value) { form.controller.updateAction(value); }
                onPopupOpenChanged: form.controller.choicePopupChanged(actionChoice)
                onNavigationRequested: event => form.controller.navigate(event)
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
                    readonly property Item focusBounds: parent
                    property bool editingText: false
                    readonly property string stepText: form.controller.editingBinding
                        ? String(form.controller.editingBinding.action.step || "") : ""

                    Layout.fillWidth: true
                    text: stepText
                    readOnly: !editingText
                    focusPolicy: Qt.StrongFocus
                    Accessible.name: form.strings.t(form.controller.editingBinding?.action.type === "media-seek" ? "seconds" : "step")
                    Accessible.description: form.strings.t("textNavigationHint")
                    validator: IntValidator { bottom: 1; top: 20 }
                    Keys.onPressed: function(event) {
                        if (!editingText && form.controller.navigate(event))
                            return;
                        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                        if (editingText && (event.key === Qt.Key_Escape || enter)) {
                            finishEditing();
                            event.accepted = true;
                        } else if (!editingText && (enter || form.controller.startsTextEditing(event))) {
                            editingText = true;
                            selectAll();
                            event.accepted = enter;
                        }
                    }
                    TapHandler { onPressedChanged: if (pressed) stepField.editingText = true }

                    function finishEditing() {
                        editingText = false;
                        deselect();
                        text = Qt.binding(function() { return stepField.stepText; });
                    }

                    onActiveFocusChanged: {
                        if (!activeFocus)
                            finishEditing();
                    }
                    onTextEdited: {
                        if (acceptableInput)
                            form.controller.updateActionParameters(Object.assign({}, form.controller.editingBinding.action, { step: Number(text) }));
                    }
                }
            }

            Choice {
                id: minimumChoice
                Layout.fillWidth: true
                visible: form.controller.editingBinding?.action.type === "brightness"
                label: form.strings.t("minimumBrightness")
                options: [{ value: "1", label: form.strings.t("minimumOne") },
                          { value: "0", label: form.strings.t("minimumZero") }]
                value: form.controller.editingBinding?.action.minimum === 0 ? "0" : "1"
                onChanged: value => form.controller.updateActionParameters(
                    Object.assign({}, form.controller.editingBinding.action, { minimum: Number(value) }))
                onPopupOpenChanged: form.controller.choicePopupChanged(minimumChoice)
                onNavigationRequested: event => form.controller.navigate(event)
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
