import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons
import qs.Ui as Ui
import "core/Bindings.js" as Bindings
import "core/ShortcutConflicts.js" as ShortcutConflicts
import "settings" as Settings
import "settings/ArrowNavigation.js" as ArrowNavigation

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
    readonly property bool inShortcuts: page === "shortcuts"
    property bool dirty: false
    property bool waitingForSave: false
    property var pendingShortcutSave: null
    property string shortcutWarning: ""
    property Item shortcutReturnFocus: null
    property Item openChoice: null
    readonly property bool confirmingShortcutSave: shortcutWarning !== ""
    property int revision: -1
    property var draft: Bindings.defaults()
    property int editingIndex: -1
    property var editingBinding: null
    property bool removingGesture: false
    property bool discardingJson: false
    property bool dirtyBeforeJson: false
    readonly property bool confirming: removingGesture || discardingJson || confirmingShortcutSave
    property string message: ""
    property bool failed: false

    function open(payload) {
        opened = true;
        clearGestureEditor();
        clearShortcutCheck();
        discardingJson = false;
        dirtyBeforeJson = false;
        let requested = null;
        try {
            requested = JSON.parse(payload || "{}");
        } catch (error) {
            // A malformed IPC payload still opens the standard view.
        }
        if (requested && requested.view === "shortcuts") {
            showPage("shortcuts");
            return;
        }
        page = "gestures";
        reload();
        showPage(requested && requested.view === "json" ? "json" : page);
    }

    function showPage(next, target = null, gestureIndex = -1) {
        page = next;
        Qt.callLater(function() {
            if (!root.opened || root.page !== next || root.confirming)
                return;
            if (target && target.visible && target.enabled)
                target.forceActiveFocus(Qt.TabFocusReason);
            else if (root.inEditor)
                bindingForm.focusFirst();
            else if (root.inJson)
                json.forceActiveFocus(Qt.TabFocusReason);
            else if (!gestureList.focusGesture(gestureIndex))
                backButton.forceActiveFocus(Qt.TabFocusReason);
        });
    }

    function choicePopupChanged(choice) {
        if (choice.popupOpen)
            openChoice = choice;
        else if (openChoice === choice)
            openChoice = null;
    }

    function focusPosition(item) {
        for (let section = item; section && section !== controls; section = section.parent) {
            if (section.navigationSection === undefined)
                continue;
            const bounds = item.focusBounds || item;
            const position = bounds.mapToItem(controls, 0, 0);
            return { item, group: section.navigationSection, x: position.x, y: position.y,
                width: bounds.width, height: bounds.height };
        }
        return null;
    }

    function navigate(event) {
        if (openChoice || waitingForSave || event.modifiers !== Qt.NoModifier)
            return false;
        const dx = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : 0;
        const dy = event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_Down ? 1 : 0;
        if (!(dx || dy))
            return false;
        const focus = card.Window.window?.activeFocusItem;
        if (!focus || focus.editingText)
            return false;
        const current = focusPosition(focus);
        if (!current)
            return false;

        const positions = [];
        const visited = new Set([focus]);
        for (let item = focus.nextItemInFocusChain(true); item && !visited.has(item); item = item.nextItemInFocusChain(true)) {
            visited.add(item);
            if (!item.visible || !item.enabled)
                continue;
            const position = focusPosition(item);
            if (position)
                positions.push(position);
        }

        const next = ArrowNavigation.nearest(current, positions, dx, dy);
        if (next)
            next.item.forceActiveFocus(dy < 0 || dx < 0 ? Qt.BacktabFocusReason : Qt.TabFocusReason);
        event.accepted = true;
        return true;
    }

    function startsTextEditing(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.MetaModifier))
            return [Qt.Key_A, Qt.Key_V, Qt.Key_X].includes(event.key);
        return !(event.modifiers & Qt.AltModifier) && event.text !== "" && event.text.charCodeAt(0) >= 32;
    }

    function focusConfirmation() {
        Qt.callLater(function() {
            if (root.confirming)
                cancelPrompt.forceActiveFocus(Qt.TabFocusReason);
        });
    }

    function goBack() {
        if (waitingForSave)
            return;
        if (openChoice) {
            openChoice.closePopup();
            return;
        }
        if (pendingShortcutSave) {
            const target = shortcutReturnFocus;
            clearShortcutCheck();
            showPage(page, target);
            return;
        }
        if (discardingJson) {
            discardingJson = false;
            showPage("json");
            return;
        }
        if (inEditor) {
            if (removingGesture) {
                removingGesture = false;
                message = "";
                failed = false;
                showPage("editor", removeButton);
                return;
            }
            const index = editingIndex;
            clearGestureEditor();
            showPage("gestures", null, index);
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
        if (openChoice)
            openChoice.closePopup();
        clearShortcutCheck();
        discardingJson = false;
        opened = false;
    }

    function dismiss() {
        if (shell && manifest)
            shell.hide(manifest.id);
        else
            close();
    }

    function reload() {
        if (inShortcuts || !store || !store.ready)
            return;
        revision = store.revision;
        draft = store.config || Bindings.defaults();
        if (store.loadError && store.rawText && !inJson)
            showPage("json");
        json.text = store.rawText || store.pretty(draft);
        dirty = false;
        dirtyBeforeJson = false;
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
        dirtyBeforeJson = dirty;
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
            showPage("gestures", editJsonButton);
        } catch (error) {
            message = error.message;
            failed = true;
            discardingJson = true;
            focusConfirmation();
        }
    }

    function confirmPrompt() {
        if (confirmingShortcutSave)
            saveAfterShortcutCheck();
        else if (removingGesture)
            save();
        else if (discardingJson) {
            discardingJson = false;
            dirty = dirtyBeforeJson;
            message = store ? store.loadError : "";
            failed = !!message;
            showPage("gestures", editJsonButton);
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
        json.editingText = true;
        json.selectAll();
        json.paste();
    }

    function setDefaults() {
        const defaults = Bindings.defaults();
        if (inJson) {
            json.text = store.pretty(defaults);
            dirty = true;
            message = "";
            failed = false;
            json.forceActiveFocus(Qt.TabFocusReason);
        } else {
            replace(defaults);
        }
    }

    function save() {
        if (inShortcuts || discardingJson || openChoice || !store || !store.ready
                || waitingForSave || pendingShortcutSave || shortcutCheck.running)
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

        let candidate;
        try {
            candidate = Bindings.parse(text);
        } catch (error) {
            message = error.message;
            failed = true;
            return;
        }
        const saved = store.config || Bindings.defaults();
        const gestures = inEditor && !removingGesture
            ? [candidate.bindings[editingIndex < 0 ? candidate.bindings.length - 1 : editingIndex].gesture]
            : ShortcutConflicts.changedGestures(saved, candidate);
        if (gestures.length === 0) {
            writeSettings(text, revision);
            return;
        }

        shortcutReturnFocus = card.Window.window?.activeFocusItem || null;
        pendingShortcutSave = { text, revision, gestures, reverseScroll: candidate.reverseScroll };
        shortcutCheck.running = true;
    }

    function writeSettings(text, expectedRevision) {
        waitingForSave = true;
        if (!store || !store.save(text, expectedRevision)) {
            waitingForSave = false;
            message = store ? store.saveError : translations.t("loading");
            failed = true;
            if (confirming)
                focusConfirmation();
        }
    }

    function clearShortcutCheck() {
        pendingShortcutSave = null;
        shortcutWarning = "";
        shortcutReturnFocus = null;
    }

    function saveAfterShortcutCheck() {
        const save = pendingShortcutSave;
        const target = shortcutReturnFocus;
        clearShortcutCheck();
        if (save) {
            showPage(page, target);
            writeSettings(save.text, save.revision);
        }
    }

    function finishShortcutCheck(exitCode, exitStatus) {
        if (!pendingShortcutSave)
            return;
        let conflicts;
        try {
            if (exitCode !== 0 || exitStatus !== 0)
                throw new Error("Hyprland bind listing failed");
            const binds = ShortcutConflicts.parseBinds(shortcutOutput.text);
            conflicts = ShortcutConflicts.findConflicts(binds, pendingShortcutSave.gestures,
                pendingShortcutSave.reverseScroll);
        } catch (error) {
            shortcutWarning = translations.t("shortcutCheckFailed");
        }
        if (conflicts && conflicts.length === 0) {
            saveAfterShortcutCheck();
            return;
        }
        if (conflicts) {
            const matches = new Set(conflicts.map(shortcutName));
            shortcutWarning = translations.t("shortcutConflictDetail") + "\n\n• " + [...matches].join("\n• ");
        }
        focusConfirmation();
    }

    function shortcutName(binding) {
        const keys = binding.ignoreMods
            ? [translations.t("shortcutAnyModifiers")]
            : ShortcutConflicts.modifiersForMask(binding.mask);
        const label = keys.concat(translations.t(binding.key)).join(" + ");
        const description = binding.description ? " · " + binding.description.slice(0, 160) : "";
        const submap = binding.submap ? " · " + translations.t("shortcutSubmap").arg(binding.submap.slice(0, 80)) : "";
        return label + description + submap;
    }

    Process {
        id: shortcutCheck
        command: ["timeout", "2s", "hyprctl", "binds"]
        stdout: StdioCollector { id: shortcutOutput }
        onExited: function(exitCode, exitStatus) { root.finishShortcutCheck(exitCode, exitStatus); }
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
                if (root.confirming)
                    root.focusConfirmation();
            } else {
                const previousDraft = root.inEditor && root.dirty ? root.draft : null;
                const savedIndex = root.inEditor
                    ? (root.editingIndex < 0 ? root.store.config.bindings.length - 1 : root.editingIndex)
                    : -1;
                const target = root.inJson ? editJsonButton : null;
                root.clearGestureEditor();
                root.showPage("gestures", target, savedIndex);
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
            enabled: root.opened && !root.inShortcuts && (root.inEditor || root.dirty)
                && !root.waitingForSave && !root.pendingShortcutSave && !root.confirming && !root.openChoice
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
            LayoutMirroring.enabled: Commons.I18n.rightToLeft
            LayoutMirroring.childrenInherit: true

            // Own the hit area inside the card so the scrim only dismisses outside it.
            MouseArea { anchors.fill: parent; onClicked: function(mouse) { mouse.accepted = true; } }

            ColumnLayout {
                id: controls
                anchors.fill: parent
                anchors.margins: Commons.Style.space(20)
                spacing: Commons.Style.space(12)
                Keys.onEscapePressed: root.goBack()
                Keys.onPressed: function(event) { root.navigate(event); }

                RowLayout {
                    readonly property int navigationSection: 0
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: translations.t(root.confirmingShortcutSave ? "shortcutReview"
                            : root.discardingJson ? "discardJsonTitle"
                            : root.removingGesture ? "remove"
                            : root.inEditor ? (root.editingIndex < 0 ? "add" : "edit")
                            : root.inJson ? "jsonEditor" : root.inShortcuts ? "shortcutTitle" : "title")
                        textFormat: Text.PlainText
                        color: Commons.Color.popups.text
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.title
                        font.bold: true
                        Accessible.role: Accessible.Heading
                    }

                    Settings.Button {
                        id: backButton
                        visible: !root.confirming
                        text: translations.t(root.page === "gestures" || root.inShortcuts ? "close" : "back")
                        enabled: !root.waitingForSave
                        onClicked: root.goBack()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.confirming
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.caption
                    text: !root.store || !root.store.ready ? translations.t("loading")
                        : root.inShortcuts && root.store.config && !root.store.config.enabled
                            ? translations.t("shortcutsDisabled")
                        : Object.keys(root.service.screens).length > 0
                            ? translations.t("screenStatus").arg(Object.keys(root.service.screens).sort().join(", "))
                            : translations.t("screenUnavailable")
                    wrapMode: Text.Wrap
                }

                Settings.GestureList {
                    id: gestureList
                    readonly property int navigationSection: 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: (root.page === "gestures" || root.inShortcuts) && !root.confirming
                        && !!root.store && root.store.ready
                    enabled: !root.waitingForSave
                    controller: root
                    strings: translations
                    readOnly: root.inShortcuts
                    bindings: readOnly ? (root.store && root.store.config ? root.store.config.bindings : [])
                        : root.draft.bindings
                    onNavigationRequested: event => root.navigate(event)
                }

                Settings.BindingForm {
                    id: bindingForm
                    readonly property int navigationSection: 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.inEditor && !root.confirming
                    enabled: !root.waitingForSave && !root.pendingShortcutSave
                    controller: root
                    strings: translations
                    onNavigationRequested: event => root.navigate(event)
                }

                Controls.ScrollView {
                    readonly property int navigationSection: 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.inJson && !root.confirming
                    enabled: !root.waitingForSave && !root.pendingShortcutSave
                    clip: true

                    Controls.TextArea {
                        id: json
                        property bool editingText: false
                        activeFocusOnTab: true
                        Accessible.name: translations.t("jsonEditor")
                        Accessible.description: translations.t("textNavigationHint")
                        readOnly: !editingText
                        textFormat: TextEdit.PlainText
                        color: Commons.Color.popups.text
                        selectionColor: Commons.Color.accent
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.body
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        Keys.onPressed: function(event) {
                            if (!editingText && root.navigate(event))
                                return;
                            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                const forward = event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier);
                                const next = nextItemInFocusChain(forward);
                                if (next && next !== json)
                                    next.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
                                event.accepted = true;
                            } else if (editingText && event.key === Qt.Key_Escape) {
                                editingText = false;
                                event.accepted = true;
                            } else if (!editingText) {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    editingText = true;
                                    event.accepted = true;
                                } else if (root.startsTextEditing(event)) {
                                    editingText = true;
                                }
                            }
                        }
                        onActiveFocusChanged: if (!activeFocus) editingText = false
                        TapHandler { onPressedChanged: if (pressed) json.editingText = true }
                        onTextChanged: if (activeFocus) root.dirty = true
                        background: Rectangle {
                            color: Commons.Color.background
                            border.color: Commons.Color.accent
                            border.width: json.activeFocus ? 1 : 0
                            radius: Commons.Style.cornerRadius
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.inJson && !root.confirming
                    text: translations.t("textNavigationHint")
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.caption
                    wrapMode: Text.Wrap
                }

                Text {
                    Layout.fillWidth: true
                    visible: text !== "" && !root.confirming
                    text: root.inShortcuts ? (root.store ? root.store.loadError : "")
                        : root.pendingShortcutSave ? translations.t("shortcutChecking")
                        : root.message || (root.page === "gestures" && root.service ? root.service.actionError : "")
                    textFormat: Text.PlainText
                    color: (root.inShortcuts && text !== "") || root.failed
                        || (!root.message && root.service && root.service.actionError)
                        ? Commons.Color.urgent : Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.caption
                    wrapMode: Text.Wrap
                }

                Flow {
                    readonly property int navigationSection: 2
                    Layout.fillWidth: true
                    spacing: Commons.Style.space(6)
                    visible: !root.inShortcuts && !root.confirming
                    enabled: !!root.store && root.store.ready && !root.waitingForSave && !root.pendingShortcutSave

                    Settings.Button {
                        id: editJsonButton
                        visible: root.page === "gestures"
                        text: translations.t("advanced")
                        onClicked: root.openJson()
                    }
                    Settings.Button {
                        visible: root.inJson
                        text: translations.t("copyJson")
                        onClicked: root.copyJson()
                    }
                    Settings.Button {
                        visible: root.inJson
                        text: translations.t("pasteJson")
                        enabled: json.canPaste
                        onClicked: root.pasteJson()
                    }
                    Settings.Button {
                        visible: !root.inEditor
                        text: translations.t("reload")
                        onClicked: root.reload()
                    }
                    Settings.Button {
                        visible: !root.inEditor
                        text: translations.t("defaults")
                        onClicked: root.setDefaults()
                    }
                    Settings.Button {
                        visible: root.inEditor
                        text: translations.t("cancel")
                        onClicked: root.goBack()
                    }
                    Settings.Button {
                        id: removeButton
                        visible: root.inEditor && root.editingIndex >= 0
                        text: translations.t("remove")
                        onClicked: {
                            root.removingGesture = true;
                            root.message = "";
                            root.failed = false;
                            root.focusConfirmation();
                        }
                    }
                    Settings.Button {
                        text: translations.t(root.inEditor ? "saveGesture" : "save")
                        active: true
                        enabled: root.inEditor || root.dirty
                        onClicked: root.save()
                    }
                }

                Settings.FocusScrollView {
                    readonly property int navigationSection: 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.confirming
                    keyboardScrollable: true
                    Accessible.name: promptText.text
                    onNavigationRequested: event => root.navigate(event)

                    Text {
                        id: promptText
                        width: parent.width
                        text: root.confirmingShortcutSave ? root.shortcutWarning
                            : root.discardingJson ? translations.t("discardJsonPrompt") + "\n\n" + root.message
                            : root.removingGesture && root.editingBinding
                                ? translations.t("removePrompt").arg(root.gestureName(root.editingBinding))
                                    + (root.failed ? "\n\n" + root.message : "")
                                : ""
                        textFormat: Text.PlainText
                        color: Commons.Color.popups.text
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.body
                        wrapMode: Text.Wrap
                    }
                }

                Flow {
                    readonly property int navigationSection: 2
                    Layout.fillWidth: true
                    spacing: Commons.Style.space(6)
                    visible: root.confirming
                    enabled: !root.waitingForSave

                    Settings.Button {
                        id: cancelPrompt
                        text: translations.t(root.discardingJson ? "keepEditing" : "cancel")
                        Accessible.description: promptText.text
                        onClicked: root.goBack()
                    }
                    Settings.Button {
                        text: translations.t(root.confirmingShortcutSave ? "shortcutSaveAnyway"
                            : root.discardingJson ? "discardJson" : "remove")
                        onClicked: root.confirmPrompt()
                    }
                }
            }
        }
    }
}
