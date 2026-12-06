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
    property string page: "gestures"
    readonly property bool inEditor: page === "editor"
    readonly property bool inJson: page === "json"
    property bool dirty: false
    property bool waitingForSave: false
    property int revision: -1
    property var draft: Bindings.defaults()
    property int editingIndex: -1
    property var editingBinding: null
    property bool removingGesture: false
    property string message: ""
    property bool failed: false

    function open(payload) {
        opened = true;
        clearGestureEditor();
        page = "gestures";
        reload();
        let requested = null;
        try {
            requested = JSON.parse(payload || "{}");
        } catch (error) {
            // A malformed IPC payload still opens the standard view.
        }
        showPage(requested && requested.view === "json" ? "json" : page);
    }

    function showPage(next) {
        page = next;
        Qt.callLater(function() { (root.inJson ? json : title).forceActiveFocus(); });
    }

    function goBack() {
        if (waitingForSave)
            return;
        if (inEditor) {
            if (removingGesture) {
                removingGesture = false;
                message = "";
                failed = false;
                title.forceActiveFocus();
                return;
            }
            clearGestureEditor();
            showPage("gestures");
            if (!dirty && store && revision !== store.revision)
                reload();
            else {
                message = "";
                failed = false;
            }
        } else if (inJson) {
            returnFromJson();
        } else {
            dismiss();
        }
    }

    function clearGestureEditor() {
        editingIndex = -1;
        editingBinding = null;
        removingGesture = false;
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
        if (store.loadError && store.rawText && !inJson)
            showPage("json");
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

    function updateGesture(name, value) {
        const gesture = Object.assign({}, editingBinding.gesture);
        gesture[name] = value;
        editingBinding = { gesture, action: editingBinding.action };
    }

    function updateActionParameters(action) {
        editingBinding = { gesture: editingBinding.gesture, action };
    }

    function toggleModifier(key) {
        const before = editingBinding.gesture.modifiers;
        updateGesture("modifiers", before.includes(key) ? before.filter(value => value !== key) : before.concat(key));
    }

    function updateAction(type) {
        updateActionParameters(Bindings.actionTemplate(type, editingBinding.action));
    }

    function openGesture(index) {
        const binding = index < 0 ? Bindings.newBinding(draft.bindings) : draft.bindings[index];
        if (!binding)
            return;
        editingIndex = index;
        editingBinding = binding;
        message = "";
        failed = false;
        showPage("editor");
    }

    function openJson() {
        json.text = store.pretty(draft);
        message = "";
        failed = false;
        showPage("json");
    }

    function returnFromJson() {
        try {
            const value = Bindings.parse(json.text);
            if (dirty)
                replace(value);
            showPage("gestures");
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
        if (inJson)
            json.text = store.pretty(draft);
    }

    function save() {
        if (!store || !store.ready || waitingForSave)
            return;
        let text;
        if (inEditor) {
            if (!editingBinding)
                return;
            const bindings = draft.bindings.slice();
            if (removingGesture)
                bindings.splice(editingIndex, 1);
            else if (editingIndex < 0)
                bindings.push(editingBinding);
            else
                bindings[editingIndex] = editingBinding;
            text = store.pretty(Object.assign({}, store.config || Bindings.defaults(), { bindings }));
        } else {
            text = inJson ? json.text : store.pretty(draft);
        }

        waitingForSave = true;
        if (!store.save(text, revision)) {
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

    function gestureDetails(rule) {
        const gesture = rule.gesture;
        const details = [];
        if (gesture.direction !== "both")
            details.push(translations.t(gesture.direction));
        if (gesture.region !== "any")
            details.push(translations.t(gesture.region));
        if (gesture.monitor !== "any")
            details.push(gesture.monitor);
        return details.join(" · ");
    }

    Commons.Translations {
        id: translations
        directory: Qt.resolvedUrl("i18n")
    }

    onStoreChanged: if (opened && !dirty && !inEditor) reload()

    Connections {
        target: root.store
        function onReadyChanged() {
            if (root.opened && !root.dirty && !root.inEditor)
                root.reload();
        }
        function onRevisionChanged() {
            if (root.opened && !root.dirty && !root.inEditor && !root.waitingForSave)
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
                const previousDraft = root.inEditor && root.dirty ? root.draft : null;
                root.clearGestureEditor();
                root.showPage("gestures");
                root.reload();
                if (previousDraft) {
                    // A gesture save does not apply pending general options.
                    const draft = Object.assign({}, previousDraft, { bindings: root.draft.bindings });
                    if (JSON.stringify(draft) !== JSON.stringify(root.draft))
                        root.replace(draft);
                }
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
            enabled: root.opened && (root.inEditor || root.dirty) && !root.waitingForSave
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
            height: Math.min(parent.height - Commons.Style.space(32), Commons.Style.space(root.inEditor ? 450 : 660))
            color: Commons.Color.popups.background
            radius: Commons.Style.cornerRadius
            borderSpec: Commons.Border.localOrSurfaceSpec("popups", "border", Commons.Color.popups.border, Commons.Style.normalBorderWidth)

            // Own the hit area inside the card so the scrim only dismisses outside it.
            MouseArea { anchors.fill: parent; onClicked: function(mouse) { mouse.accepted = true; } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Commons.Style.space(20)
                spacing: Commons.Style.space(12)
                Keys.onEscapePressed: root.goBack()

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        id: title
                        Layout.fillWidth: true
                        text: translations.t(root.inEditor
                            ? (root.editingIndex < 0 ? "add" : "edit")
                            : (root.inJson ? "jsonEditor" : "title"))
                        textFormat: Text.PlainText
                        color: Commons.Color.popups.text
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.title
                        font.bold: true
                        Keys.onEscapePressed: root.goBack()
                    }

                    Ui.Button {
                        text: translations.t(root.page === "gestures" ? "close" : "back")
                        focusable: true
                        enabled: !root.waitingForSave
                        onClicked: root.goBack()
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

                Settings.GestureList {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.page === "gestures" && !!root.store && root.store.ready
                    enabled: !root.waitingForSave
                    controller: root
                    strings: translations
                }

                Settings.BindingForm {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.inEditor && !root.removingGesture
                    enabled: !root.waitingForSave
                    controller: root
                    strings: translations
                }

                Text {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.inEditor && root.removingGesture
                    text: translations.t("removePrompt").arg(root.editingBinding ? root.gestureName(root.editingBinding) : "")
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.body
                    wrapMode: Text.Wrap
                }

                Controls.ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.inJson
                    enabled: !root.waitingForSave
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
                    text: root.message || (root.page === "gestures" && root.service ? root.service.actionError : "")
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
                        visible: root.page === "gestures"
                        text: translations.t("advanced")
                        focusable: true
                        onClicked: root.openJson()
                    }
                    Ui.Button {
                        visible: root.inJson
                        text: translations.t("copyJson")
                        focusable: true
                        onClicked: root.copyJson()
                    }
                    Ui.Button {
                        visible: root.inJson
                        text: translations.t("pasteJson")
                        focusable: true
                        enabled: json.canPaste
                        onClicked: root.pasteJson()
                    }
                    Ui.Button {
                        visible: !root.inEditor
                        text: translations.t("reload")
                        focusable: true
                        onClicked: root.reload()
                    }
                    Ui.Button {
                        visible: !root.inEditor
                        text: translations.t("defaults")
                        focusable: true
                        onClicked: root.setDefaults()
                    }
                    Ui.Button {
                        visible: root.inEditor
                        text: translations.t("cancel")
                        focusable: true
                        onClicked: root.goBack()
                    }
                    Ui.Button {
                        visible: root.inEditor && root.editingIndex >= 0 && !root.removingGesture
                        text: translations.t("remove")
                        focusable: true
                        onClicked: {
                            root.removingGesture = true;
                            root.message = "";
                            root.failed = false;
                            title.forceActiveFocus();
                        }
                    }
                    Ui.Button {
                        text: translations.t(root.inEditor
                            ? (root.removingGesture ? "remove" : "saveGesture")
                            : "save")
                        active: true
                        focusable: true
                        enabled: root.inEditor || root.dirty
                        onClicked: root.save()
                    }
                }
            }
        }
    }
}
