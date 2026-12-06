import QtQuick
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import qs.Commons as Commons
import qs.Ui as Ui

ColumnLayout {
    id: choice

    required property string label
    required property var options
    required property string value
    readonly property bool popupOpen: combo.popup.visible
    signal changed(string value)
    signal navigationRequested(var event)

    function closePopup() { combo.popup.close(); }

    spacing: Commons.Style.spacing.labelGap

    Text {
        Layout.fillWidth: true
        text: choice.label
        textFormat: Text.PlainText
        color: Commons.Color.popups.text
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.caption
        font.bold: true
        wrapMode: Text.Wrap
        Accessible.ignored: true
    }

    Basic.ComboBox {
        id: combo
        readonly property Item focusBounds: choice
        readonly property color foreground: Commons.Color.popups.text
        property bool openOnReturn: false

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        model: choice.options
        textRole: "label"
        valueRole: "value"
        currentValue: choice.value
        focusPolicy: Qt.StrongFocus
        Accessible.name: choice.label
        onActivated: choice.changed(valueAt(currentIndex))

        Keys.onPressed: function(event) {
            if (!popup.visible && event.modifiers === Qt.NoModifier
                    && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key)) {
                choice.navigationRequested(event);
                event.accepted = true;
                return;
            }
            if (!popup.visible && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                openOnReturn = true;
                event.accepted = true;
            }
        }
        Keys.onReleased: function(event) {
            if (openOnReturn && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                if (!event.isAutoRepeat) {
                    openOnReturn = false;
                    popup.open();
                }
                event.accepted = true;
            }
        }
        onActiveFocusChanged: if (!activeFocus) openOnReturn = false

        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.body
        palette.text: foreground
        palette.buttonText: foreground
        palette.dark: foreground
        palette.window: Commons.Color.popups.background
        palette.mid: Commons.Color.popups.border
        palette.highlight: Commons.Style.hoverFillFor(foreground, Commons.Color.accent)
        palette.highlightedText: Commons.Style.hoverStateColor(foreground, Commons.Color.accent)

        background: Ui.BorderSurface {
            implicitHeight: Commons.Style.spacing.controlHeight
            radius: Commons.Style.cornerRadius
            color: Commons.Style.controlFill(combo.activeFocus, combo.hovered, combo.foreground, Commons.Color.accent)
            borderSpec: Commons.Border.controlSpec(combo.activeFocus ? "focus" : combo.hovered ? "hover-cursor" : "normal",
                combo.foreground, Commons.Color.accent)
        }
    }
}
