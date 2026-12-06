import QtQuick
import Quickshell
import Quickshell.Io
import "core" as Core

ShellRoot {
    id: shell

    property var snapshotAtRevision: null
    property var nativeJobs: []

    function configState() {
        const store = configLoader.item;
        return {
            ready: store.ready,
            config: store.config,
            revision: store.revision,
            rawText: store.rawText,
            loadError: store.loadError,
            saveError: store.saveError,
            writing: store.writing
        };
    }

    function actionState() {
        const executor = actionLoader.item;
        return {
            current: executor.current,
            pending: executor.pending,
            remaining: executor.sequence.length,
            completed: executor.completed,
            error: executor.lastError,
            nativeJobs: shell.nativeJobs
        };
    }

    Loader {
        id: configLoader
        sourceComponent: Core.ConfigStore {
            path: Quickshell.env("BAR_SCROLL_TEST_CONFIG")
        }
    }

    Connections {
        target: configLoader.item
        function onRevisionChanged() {
            shell.snapshotAtRevision = shell.configState();
        }
    }

    Loader {
        id: actionLoader
        sourceComponent: Core.ActionExecutor {
            runNative: function(job) {
                shell.nativeJobs = shell.nativeJobs.concat(job);
                return job.action.type === "rejected" ? "Fixture rejected action" : "";
            }
        }
    }

    IpcHandler {
        target: "test"

        function config(): string {
            return JSON.stringify({
                current: shell.configState(),
                observed: shell.snapshotAtRevision
            });
        }

        function resetConfig(): string {
            configLoader.active = false;
            shell.snapshotAtRevision = null;
            configLoader.active = true;
            return JSON.stringify(shell.configState());
        }

        function save(request: string): string {
            const { texts, revision } = JSON.parse(request);
            const results = texts.map(text => configLoader.item.save(text, revision));
            return JSON.stringify({ results, state: shell.configState() });
        }

        function actions(): string {
            return JSON.stringify(shell.actionState());
        }

        function enqueue(jobs: string): string {
            for (const job of JSON.parse(jobs).entries)
                actionLoader.item.enqueue(job.action, job.direction, job.steps, job.monitor, job.index);
            return JSON.stringify(shell.actionState());
        }

        function discard(): string {
            actionLoader.item.discardPending();
            return JSON.stringify(shell.actionState());
        }

        function resetActions(): string {
            actionLoader.active = false;
            shell.nativeJobs = [];
            actionLoader.active = true;
            return JSON.stringify(shell.actionState());
        }
    }
}
