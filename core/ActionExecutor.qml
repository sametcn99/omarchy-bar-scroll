pragma ComponentBehavior: Bound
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
    property var runningProcess: null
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
            const read = current.action.type === "brightness" && current.direction === "negative";
            deadline.restart();
            launch(read ? brightnessReader : process, command);
        } else {
            finish(runNative(current));
        }
    }

    function launch(child, command) {
        runningProcess = child;
        child.command = command;
        child.running = true;
    }

    function finish(error) {
        runningProcess = null;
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
        if (sequence.length > 0 || runningProcess === brightnessReader) {
            interrupted = true;
            sequence = [];
        }
        pending = [];
    }

    component ActionProcess: Process {
        id: child

        onExited: function(exitCode, exitStatus) {
            if (root.runningProcess !== child)
                return;
            if (root.timedOut || exitCode !== 0 || exitStatus !== 0) {
                root.finish(root.timedOut ? "Action timed out" : "Action failed (exit " + exitCode + ")");
                return;
            }
            if (child === brightnessReader && !root.interrupted) {
                let target;
                try {
                    target = Commands.brightnessTarget(root.current.action, root.current.steps, brightnessOutput.text);
                } catch (error) {
                    root.finish(error.message);
                    return;
                }
                if (target !== null) {
                    root.launch(process, brightnessReader.command.concat([target + "%"]));
                    return;
                }
            }
            root.finish("");
        }

        onRunningChanged: {
            if (!running) {
                Qt.callLater(function() {
                    if (root.runningProcess === child && !child.running)
                        root.finish(root.timedOut ? "Action timed out" : "Action could not start");
                });
            }
        }
    }

    ActionProcess {
        id: brightnessReader
        stdout: StdioCollector { id: brightnessOutput }
    }

    ActionProcess { id: process }

    Timer {
        id: cooldown
        interval: 85
        onTriggered: root.takeNext()
    }

    Timer {
        id: deadline
        interval: 8000
        onTriggered: {
            if (!root.runningProcess?.running) {
                root.finish("Action could not start");
                return;
            }
            root.timedOut = true;
            root.runningProcess.running = false;
            killDeadline.start();
        }
    }

    Timer {
        id: killDeadline
        interval: 1000
        onTriggered: if (root.runningProcess?.running) root.runningProcess.signal(9)
    }
}
