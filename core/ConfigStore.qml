import QtQuick
import Quickshell
import Quickshell.Io
import "Bindings.js" as Bindings

Item {
    id: root

    property string path: Quickshell.env("HOME") + "/.config/omarchy/bar-scroll.json"
    property var config: null
    property string rawText: ""
    property string loadError: ""
    property string saveError: ""
    property int revision: 0
    property bool ready: false
    readonly property bool writing: pendingText !== ""
    property string pendingText: ""

    function pretty(value) {
        return JSON.stringify(value, null, 2) + "\n";
    }

    function acceptDisk(text, defaultValue, errorMessage) {
        let next = defaultValue;
        let error = errorMessage;
        if (text !== null) {
            try {
                next = Bindings.parse(text);
            } catch (problem) {
                error = problem.message;
            }
        }
        const displayed = text === null ? (next ? pretty(next) : "") : text;
        const changed = !ready || rawText !== displayed || loadError !== error;
        rawText = displayed;
        loadError = error;
        if (next && (!config || JSON.stringify(config) !== JSON.stringify(next)))
            config = next;
        // The panel reads the full snapshot from the revision change signal.
        if (changed)
            revision++;
        ready = true;
    }

    function save(text, expectedRevision) {
        if (!ready || writing)
            return false;
        if (expectedRevision !== revision) {
            saveError = "Settings changed on disk. Reload before saving.";
            return false;
        }
        try {
            pendingText = pretty(Bindings.parse(text));
        } catch (error) {
            saveError = error.message;
            return false;
        }
        saveError = "";
        file.setText(pendingText);
        return true;
    }

    FileView {
        id: file
        path: root.path
        atomicWrites: true
        watchChanges: true
        printErrors: false

        onFileChanged: reload()
        onLoaded: root.acceptDisk(text(), null, "")
        onLoadFailed: function(error) {
            if (error === FileViewError.FileNotFound && !root.writing)
                root.acceptDisk(null, Bindings.defaults(), "");
            else if (error !== FileViewError.FileNotFound)
                root.acceptDisk(null, null, FileViewError.toString(error));
        }
        onSaved: {
            root.acceptDisk(root.pendingText, null, "");
            root.pendingText = "";
            reload();
        }
        onSaveFailed: function(error) {
            root.saveError = FileViewError.toString(error);
            root.pendingText = "";
        }
    }
}
