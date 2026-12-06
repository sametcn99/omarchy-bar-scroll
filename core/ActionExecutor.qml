import QtQuick
import Quickshell.Io
import "Commands.js" as Commands

Item {
    id: root

    required property var runNative
    property var current: null
    property var pending: []
    property var sequence: []
    property bool interrupted: false
    property string lastError: ""
    property int completed: 0
    property bool timedOut: false
    readonly property int limit: 4

    function enqueue(action, direction, steps, monitor, index) {
        const job = { action, direction, steps, monitor, index };
        const queue = pending.slice();
        const last = queue[queue.length - 1];
        if (last && last.index === index && last.monitor === monitor && last.direction === direction
                && ["volume", "brightness", "microphone", "media-seek"].includes(action.type)) {
            queue[queue.length - 1] = Object.assign({}, last, { steps: Math.min(8, last.steps + steps) });
        } else if (queue.length < limit) {
            queue.push(job);
        }
        pending = queue;
        if (!current && !cooldown.running)
            takeNext();
    }

    function takeNext() {
        if (current)
            return;
        if (!sequence.length) {
            if (!pending.length)
                return;
            const job = pending[0];
            pending = pending.slice(1);
            const actions = job.action.type === "sequence" ? job.action.actions : [job.action];
            sequence = actions.map(action => Object.assign({}, job, { action }));
            interrupted = false;
        }
        current = sequence[0];
        sequence = sequence.slice(1);
        timedOut = false;
        const command = Commands.commandFor(current.action, current.direction, current.steps, current.monitor);
        if (command) {
            process.command = command;
            process.running = true;
            deadline.restart();
        } else {
            finish(runNative(current));
        }
    }

    function finish(error) {
        deadline.stop();
        killDeadline.stop();
        lastError = error;
        if (error)
            sequence = [];
        else if (sequence.length === 0 && !interrupted)
            completed++;
        cooldown.restart();
        current = null;
    }

    function discardPending() {
        if (sequence.length > 0) {
            interrupted = true;
            sequence = [];
        }
        pending = [];
    }

    Process {
        id: process

        onExited: function(exitCode, exitStatus) {
            if (!root.current)
                return;
            const error = root.timedOut ? "Action timed out"
                : exitCode !== 0 || exitStatus !== 0 ? "Action failed (exit " + exitCode + ")" : "";
            root.finish(error);
        }

        onRunningChanged: {
            if (!running) {
                Qt.callLater(function() {
                    if (!process.running && root.current)
                        root.finish(root.timedOut ? "Action timed out" : "Action could not start");
                });
            }
        }
    }

    Timer {
        id: cooldown
        interval: 85
        onTriggered: root.takeNext()
    }

    Timer {
        id: deadline
        interval: 8000
        onTriggered: {
            if (!process.running) {
                root.finish("Action could not start");
                return;
            }
            root.timedOut = true;
            process.running = false;
            killDeadline.start();
        }
    }

    Timer {
        id: killDeadline
        interval: 1000
        onTriggered: if (process.running) process.signal(9)
    }
}
