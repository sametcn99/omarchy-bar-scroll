import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Wayland
import qs.Commons as Commons
import qs.Ui as Ui
import "core/Bindings.js" as Bindings
import "settings" as Settings

Item {
    id: root

    property var shell: null
    property var manifest: null
    property var service: null
    readonly property var store: service ? service.store : null
    property bool opened: false
    property bool advanced: false
    property bool dirty: false
    property bool waitingForSave: false
    property int revision: -1
    property int selected: 0
    property var draft: Bindings.defaults()
    readonly property var binding: draft.bindings[selected] || null
    property string message: ""
    property bool failed: false

    function open(payload) {
        opened = true;
        reload();
        let requested = null;
        try {
            requested = JSON.parse(payload || "{}");
        } catch (error) {
            // A malformed IPC payload still opens the standard view.
        }
        if (requested && requested.view === "json")
            advanced = true;
        Qt.callLater(function() { (root.advanced ? json : title).forceActiveFocus(); });
    }

    function close() {
        opened = false;
    }

    function dismiss() {
        if (shell && manifest)
            shell.hide(manifest.id);
        else
            close();
    }

    function reload() {
        if (!store || !store.ready)
            return;
        revision = store.revision;
        draft = store.config || Bindings.defaults();
        selected = Math.max(0, Math.min(selected, draft.bindings.length - 1));
        advanced = !!store.loadError && !!store.rawText;
        json.text = store.rawText || store.pretty(draft);
        dirty = false;
        message = store.loadError;
        failed = !!message;
    }

    function replace(next) {
        draft = next;
        dirty = true;
        message = "";
        failed = false;
    }

    function setOption(name, value) {
        const next = Object.assign({}, draft);
        next[name] = value;
        replace(next);
    }

    function updateBinding(next) {
        const bindings = draft.bindings.slice();
        bindings[selected] = next;
        setOption("bindings", bindings);
    }

    function updateGesture(name, value) {
        const gesture = Object.assign({}, binding.gesture);
        gesture[name] = value;
        updateBinding({ gesture, action: binding.action });
    }

    function toggleModifier(key) {
        const before = binding.gesture.modifiers;
        updateGesture("modifiers", before.includes(key) ? before.filter(value => value !== key) : before.concat(key));
    }

    function updateAction(type) {
        updateBinding({ gesture: binding.gesture, action: Bindings.actionTemplate(type, binding.action) });
    }

    function addBinding() {
        const next = Bindings.newBinding(draft.bindings);
        if (!next)
            return;
        setOption("bindings", draft.bindings.concat(next));
        selected = draft.bindings.length - 1;
    }

    function removeBinding() {
        setOption("bindings", draft.bindings.filter((_, index) => index !== selected));
        selected = Math.max(0, Math.min(selected, draft.bindings.length - 1));
    }

    function selectEditor() {
        if (!advanced) {
            json.text = store.pretty(draft);
            advanced = true;
            json.forceActiveFocus();
            return;
        }
        try {
            const value = Bindings.parse(json.text);
            if (dirty)
                replace(value);
            selected = Math.max(0, Math.min(selected, draft.bindings.length - 1));
            advanced = false;
        } catch (error) {
            message = error.message;
            failed = true;
        }
    }

    function copyJson() {
        const start = json.selectionStart;
        const end = json.selectionEnd;
        json.selectAll();
        json.copy();
        json.select(start, end);
    }

    function pasteJson() {
        json.forceActiveFocus();
        json.selectAll();
        json.paste();
    }

    function setDefaults() {
        replace(Bindings.defaults());
        selected = 0;
        if (advanced)
            json.text = store.pretty(draft);
    }

    function save() {
        if (!store || waitingForSave)
            return;
        waitingForSave = true;
        if (!store.save(advanced ? json.text : store.pretty(draft), revision)) {
            waitingForSave = false;
            message = store.saveError;
            failed = true;
        }
    }

    function choices(keys) {
        return keys.map(value => ({ value, label: translations.t(value) }));
    }

    function gestureName(rule) {
        return (rule.gesture.modifiers.map(key => key.toUpperCase()).concat(translations.t(rule.gesture.axis))).join(" + ")
            + " · " + translations.t(rule.action.type);
    }

    Commons.Translations {
        id: translations
        directory: Qt.resolvedUrl("i18n")
    }

    onStoreChanged: if (opened && !dirty) reload()

    Connections {
        target: root.store
        function onReadyChanged() {
            if (root.opened && !root.dirty)
                root.reload();
        }
        function onRevisionChanged() {
            if (root.opened && !root.dirty && !root.waitingForSave)
                root.reload();
        }
        function onWritingChanged() {
            if (!root.waitingForSave || root.store.writing)
                return;
            root.waitingForSave = false;
            if (root.store.saveError) {
                root.message = root.store.saveError;
                root.failed = true;
            } else {
                root.reload();
                root.message = translations.t("saved");
            }
        }
    }

    Ui.OverlayWindow {
        id: overlay
        shown: root.opened
        WlrLayershell.namespace: "omarchy-bar-scroll-settings"

        Shortcut {
            sequences: [StandardKey.Save]
            enabled: root.opened && root.dirty && !root.waitingForSave
            onActivated: root.save()
        }

        Rectangle {
            anchors.fill: parent
            color: "#66000000"
            TapHandler { onTapped: root.dismiss() }
        }

        Ui.BorderSurface {
            id: card
            anchors.centerIn: parent
            width: Math.min(parent.width - Commons.Style.space(32), Commons.Style.space(640))
            height: Math.min(parent.height - Commons.Style.space(32), Commons.Style.space(660))
            color: Commons.Color.popups.background
            radius: Commons.Style.cornerRadius
            borderSpec: Commons.Border.localOrSurfaceSpec("popups", "border", Commons.Color.popups.border, Commons.Style.normalBorderWidth)

            // Own the hit area inside the card so the scrim only dismisses outside it.
            MouseArea { anchors.fill: parent; onClicked: function(mouse) { mouse.accepted = true; } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Commons.Style.space(20)
                spacing: Commons.Style.space(12)
                Keys.onEscapePressed: root.dismiss()

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        id: title
                        Layout.fillWidth: true
                        text: translations.t("title")
                        textFormat: Text.PlainText
                        color: Commons.Color.popups.text
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.title
                        font.bold: true
                        Keys.onEscapePressed: root.dismiss()
                    }

                    Ui.Button {
                        text: translations.t("close")
                        focusable: true
                        onClicked: root.dismiss()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.caption
                    text: !root.store || !root.store.ready ? translations.t("loading")
                        : Object.keys(root.service.screens).length > 0
                            ? translations.t("screenStatus").arg(Object.keys(root.service.screens).sort().join(", "))
                            : translations.t("screenUnavailable")
                    wrapMode: Text.Wrap
                }

                Settings.BindingForm {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !root.advanced && !!root.store && root.store.ready
                    controller: root
                    strings: translations
                }

                Controls.ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.advanced
                    clip: true

                    Controls.TextArea {
                        id: json
                        textFormat: TextEdit.PlainText
                        color: Commons.Color.popups.text
                        selectionColor: Commons.Color.accent
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.body
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        onTextChanged: if (activeFocus) root.dirty = true
                        background: Rectangle {
                            color: Commons.Color.background
                            radius: Commons.Style.cornerRadius
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.message || (root.service ? root.service.actionError : "")
                    textFormat: Text.PlainText
                    color: root.failed || (!root.message && root.service && root.service.actionError)
                        ? Commons.Color.urgent : Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.caption
                    wrapMode: Text.Wrap
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Commons.Style.space(6)
                    enabled: !!root.store && root.store.ready && !root.waitingForSave

                    Ui.Button {
                        text: translations.t(root.advanced ? "form" : "advanced")
                        focusable: true
                        onClicked: root.selectEditor()
                    }
                    Ui.Button {
                        visible: root.advanced
                        text: translations.t("copyJson")
                        focusable: true
                        onClicked: root.copyJson()
                    }
                    Ui.Button {
                        visible: root.advanced
                        text: translations.t("pasteJson")
                        focusable: true
                        enabled: json.canPaste
                        onClicked: root.pasteJson()
                    }
                    Ui.Button {
                        text: translations.t("reload")
                        focusable: true
                        onClicked: root.reload()
                    }
                    Ui.Button {
                        text: translations.t("defaults")
                        focusable: true
                        onClicked: root.setDefaults()
                    }
                    Ui.Button {
                        text: translations.t("save")
                        active: true
                        focusable: true
                        enabled: root.dirty
                        onClicked: root.save()
                    }
                }
            }
        }
    }
}
