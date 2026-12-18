const { after, before, test } = require("node:test");
const assert = require("node:assert/strict");
const { execFile, spawn } = require("node:child_process");
const { createWriteStream } = require("node:fs");
const fs = require("node:fs/promises");
const { tmpdir } = require("node:os");
const { join } = require("node:path");
const { setTimeout: delay } = require("node:timers/promises");
const { promisify } = require("node:util");
const { defaults } = require("../core/Bindings");

const exec = promisify(execFile);
const fixture = join(__dirname, "runtime");
let shell;
let directory;
let configPath;
let environment;
let host;
let hostExit;
let log;

function settings(step) {
    const config = defaults();
    config.bindings[0].action.step = step;
    return JSON.stringify(config);
}

async function ipc(method, ...args) {
    const { stdout } = await exec("quickshell", ["ipc", "-p", shell, "call", "--", "test", method, ...args], {
        env: environment,
        timeout: 2000
    });
    try {
        return JSON.parse(stdout);
    } catch (error) {
        throw new Error(`Invalid IPC response for ${method}: ${stdout.trim()}`, { cause: error });
    }
}

async function waitFor(read, predicate, description, timeout = 3500) {
    const deadline = Date.now() + timeout;
    let actual;
    do {
        actual = await read();
        if (predicate(actual))
            return actual;
        await delay(35);
    } while (Date.now() < deadline);
    assert.fail(`${description}; last value: ${JSON.stringify(actual)}`);
}

async function replaceConfig(text) {
    const next = configPath + ".new";
    await fs.writeFile(next, text);
    await fs.rename(next, configPath);
}

async function readLines(path) {
    try {
        return (await fs.readFile(path, "utf8")).trimEnd().split("\n");
    } catch (error) {
        if (error.code === "ENOENT")
            return [];
        throw error;
    }
}

function job(action, index, steps = 1, direction = "positive", monitor = "DP-1") {
    return { action, index, steps, direction, monitor };
}

function command(logPath, marker, gate = "") {
    return {
        type: "command",
        positive: [process.execPath, join(fixture, "action.js"), logPath, marker, gate]
    };
}

function processExists(pid) {
    try {
        process.kill(pid, 0);
        return true;
    } catch (error) {
        if (error.code === "ESRCH")
            return false;
        throw error;
    }
}

async function enqueue(...jobs) {
    return ipc("enqueue", JSON.stringify({ entries: jobs }));
}

async function save(revision, ...texts) {
    return ipc("save", JSON.stringify({ texts, revision }));
}

before(async () => {
    directory = await fs.mkdtemp(join(tmpdir(), "bar-scroll-runtime-"));
    shell = join(directory, "shell.qml");
    await fs.copyFile(join(fixture, "shell.qml"), shell);
    await fs.cp(join(__dirname, "../core"), join(directory, "core"), { recursive: true });
    configPath = join(directory, "settings.json");
    await fs.writeFile(configPath, "{");
    const runtime = join(directory, "run");
    await fs.mkdir(runtime, { mode: 0o700 });
    await fs.writeFile(join(directory, "omarchy"), `#!/bin/sh
set -eu
cd "$BAR_SCROLL_FIXTURE"
echo "$*" >> brightness.log
if [ "$#" -eq 4 ]; then
    if [ -e pause ]; then sleep 0.35; fi
    cat "$4.level"
else
    echo "$5" | tr -d '%' > "$4.level"
fi
`, { mode: 0o755 });
    environment = {
        ...process.env,
        PATH: directory + ":" + process.env.PATH,
        BAR_SCROLL_FIXTURE: directory,
        QT_QPA_PLATFORM: "offscreen",
        QT_QUICK_BACKEND: "software",
        XDG_RUNTIME_DIR: runtime,
        BAR_SCROLL_TEST_CONFIG: configPath
    };
    delete environment.WAYLAND_DISPLAY;

    log = createWriteStream(join(directory, "quickshell.log"));
    host = spawn("quickshell", ["--no-color", "-p", shell], {
        env: environment,
        detached: true,
        stdio: ["ignore", "pipe", "pipe"]
    });
    hostExit = new Promise(resolve => {
        host.once("error", error => resolve(error.message));
        host.once("close", code => resolve(code));
    });
    host.stdout.pipe(log, { end: false });
    host.stderr.pipe(log, { end: false });

    try {
        await waitFor(async () => {
            if (host.exitCode !== null)
                throw new Error("Quickshell exited with status " + host.exitCode);
            try {
                return await ipc("config");
            } catch (error) {
                return error.message;
            }
        }, result => result.current?.ready, "Quickshell settings fixture became ready", 6500);
    } catch (error) {
        const output = await fs.readFile(join(directory, "quickshell.log"), "utf8").catch(() => "");
        throw new Error(error.message + "\n" + output, { cause: error });
    }
});

after(async () => {
    if (host?.pid && host.exitCode === null && host.signalCode === null)
        process.kill(-host.pid, "SIGTERM");
    await hostExit;
    if (log)
        await new Promise(resolve => log.end(resolve));
    if (directory)
        await fs.rm(directory, { recursive: true, force: true });
});

test("settings file lifecycle", async t => {
    await t.test("invalid startup state is inactive and a valid replacement publishes a complete snapshot", async () => {
        const { current: initial } = await ipc("config");
        assert.equal(initial.config, null);
        assert.ok(initial.loadError);

        await replaceConfig(settings(7));
        const { current, observed } = await waitFor(() => ipc("config"),
            state => state.current.config?.bindings[0].action.step === 7, "valid settings loaded");
        assert.equal(current.loadError, "");
        assert.equal(observed.revision, current.revision);
        assert.equal(observed.rawText, settings(7));
        assert.equal(observed.config.bindings[0].action.step, 7);
    });

    await t.test("invalid edits publish their error and keep the last valid settings", async () => {
        await replaceConfig(settings(8));
        const { current: valid } = await waitFor(() => ipc("config"),
            state => state.current.config?.bindings[0].action.step === 8, "known settings loaded");

        await replaceConfig("[");
        const { current, observed } = await waitFor(() => ipc("config"),
            state => !!state.current.loadError, "invalid settings reported");
        assert.equal(current.revision, valid.revision + 1);
        assert.deepEqual(current.config, valid.config);
        assert.equal(current.rawText, "[");
        assert.deepEqual(observed, current);
    });

    await t.test("a stale panel save preserves the external change", async () => {
        const { current: snapshot } = await ipc("config");
        await replaceConfig(settings(9));
        const { current } = await waitFor(() => ipc("config"),
            result => result.current.revision > snapshot.revision, "external change advanced revision");
        const rejected = await save(snapshot.revision, settings(11));
        assert.deepEqual(rejected.results, [false]);
        assert.match(rejected.state.saveError, /changed on disk/i);
        assert.equal(current.config.bindings[0].action.step, 9);
        assert.equal(await fs.readFile(configPath, "utf8"), settings(9));
    });

    await t.test("validation and concurrent saves preserve the first valid write", async () => {
        const { current: snapshot } = await ipc("config");
        const { results, state } = await save(snapshot.revision, "}", settings(12), settings(13));
        assert.deepEqual(results, [false, true, false]);
        assert.equal(state.writing, true);
        const { current, observed } = await waitFor(() => ipc("config"),
            result => !result.current.writing && result.current.config?.bindings[0].action.step === 12,
            "first valid save finished");
        assert.equal(current.saveError, "");
        assert.equal(current.revision, snapshot.revision + 1);
        assert.equal(JSON.parse(await fs.readFile(configPath, "utf8")).bindings[0].action.step, 12);
        assert.equal(observed.config.bindings[0].action.step, 12);
    });

    await t.test("a failed disk write preserves the live settings", async () => {
        await replaceConfig(settings(14));
        await waitFor(() => ipc("config"),
            state => state.current.config?.bindings[0].action.step === 14, "known settings loaded");
        const previousFile = join(directory, "previous.json");
        await fs.rename(configPath, previousFile);
        await fs.mkdir(configPath);
        const { current: blocked } = await waitFor(() => ipc("config"),
            result => !!result.current.loadError, "directory at settings path was reported");
        const { results } = await save(blocked.revision, settings(15));
        assert.deepEqual(results, [true]);
        const { current } = await waitFor(() => ipc("config"),
            result => !result.current.writing && !!result.current.saveError, "write failure reported");
        assert.equal(current.config.bindings[0].action.step, blocked.config.bindings[0].action.step);
        assert.ok((await fs.stat(configPath)).isDirectory());
        assert.equal(JSON.parse(await fs.readFile(previousFile, "utf8")).bindings[0].action.step, 14);
    });

    await t.test("a fresh load of a missing settings file uses defaults", async () => {
        await fs.rmdir(configPath);
        await ipc("resetConfig");
        const { current } = await waitFor(() => ipc("config"),
            result => result.current.loadError === "" && result.current.config?.bindings[0].action.step === 5,
            "missing settings restored defaults");
        assert.deepEqual(current.config, defaults());
    });
});

test("action executor process lifecycle", async t => {
    await t.test("queue coalesces only the matching job and stays bounded", async () => {
        await ipc("resetActions");
        const logPath = join(directory, "queue.log");
        const gate = join(directory, "queue.release");
        const update = { type: "volume", step: 5 };
        const state = await enqueue(
            job(command(logPath, "running", gate), 0),
            job(update, 1, 5),
            job(update, 1, 5),
            job(update, 1, 1, "negative"),
            job(update, 1, 1, "negative", "DP-2"),
            job(update, 2, 1, "negative", "DP-2"),
            job(update, 3)
        );
        assert.equal(state.current.index, 0);
        assert.deepEqual(state.pending.map(item => [item.index, item.steps, item.direction, item.monitor]), [
            [1, 8, "positive", "DP-1"],
            [1, 1, "negative", "DP-1"],
            [1, 1, "negative", "DP-2"],
            [2, 1, "negative", "DP-2"]
        ]);
        await ipc("discard");
        await fs.writeFile(gate, "");
        const finished = await waitFor(() => ipc("actions"), result => result.completed === 1,
            "blocked process completed after its gate opened");
        assert.deepEqual(finished.pending, []);
        assert.deepEqual(await readLines(logPath), ["running"]);
    });

    await t.test("discard cancels the remainder of an in-flight sequence", async () => {
        await ipc("resetActions");
        const logPath = join(directory, "discard.log");
        const gate = join(directory, "discard.release");
        await enqueue(
            job({ type: "sequence", actions: [command(logPath, "first", gate), { type: "media" }] }, 0),
            job({ type: "workspace" }, 1));
        await waitFor(() => readLines(logPath), lines => lines.length === 1, "first action started");
        const discarded = await ipc("discard");
        assert.equal(discarded.remaining, 0);
        assert.deepEqual(discarded.pending, []);
        await fs.writeFile(gate, "");
        const finished = await waitFor(() => ipc("actions"), result => !result.current,
            "only the active action exited");
        assert.equal(finished.completed, 0);
        assert.deepEqual(finished.nativeJobs, []);
    });

    await t.test("a missing executable stops its sequence and the queue recovers", async () => {
        await ipc("resetActions");
        await enqueue(
            job({ type: "sequence", actions: [
                { type: "command", positive: [join(directory, "absent-program")] },
                { type: "media" }
            ] }, 0),
            job({ type: "workspace" }, 1));
        const result = await waitFor(() => ipc("actions"), state => state.completed === 1,
            "next queued action ran after a launch failure", 10_500);
        assert.deepEqual(result.nativeJobs.map(job => job.action.type), ["workspace"]);
        assert.equal(result.error, "");
    });

    await t.test("a rejected native action skips the rest of its sequence", async () => {
        await ipc("resetActions");
        await enqueue(job({ type: "sequence", actions: [{ type: "rejected" }, { type: "media" }] }, 0));
        const failed = await ipc("actions");
        assert.equal(failed.error, "Fixture rejected action");
        assert.equal(failed.completed, 0);
        assert.equal(failed.remaining, 0);

        await enqueue(job({ type: "workspace" }, 1));
        const recovered = await waitFor(() => ipc("actions"), state => state.completed === 1,
            "native executor reported success after a failed sequence");
        assert.deepEqual(recovered.nativeJobs.map(job => job.action.type), ["rejected", "workspace"]);
        assert.equal(recovered.error, "");
    });

    await t.test("a process ignoring SIGTERM is killed at its deadline", async () => {
        await ipc("resetActions");
        const logPath = join(directory, "timeout.log");
        await enqueue(job(command(logPath, "started", "ignore-term"), 0));
        await waitFor(() => readLines(logPath), lines => lines.length === 1, "long-running process started");
        const result = await waitFor(() => ipc("actions"), state => !!state.error && !state.current,
            "executor stopped the long-running process", 11_000);
        assert.equal(result.error, "Action timed out");
        assert.equal(result.completed, 0);
        const pid = Number(await fs.readFile(logPath + ".pid", "utf8"));
        assert.ok(Number.isSafeInteger(pid) && pid > 0);
        await waitFor(() => processExists(pid), exists => !exists, "timed-out process was reaped");
    });
});

test("brightness reader and writer share a queue slot and stay on the gesture monitor", async () => {
    await ipc("resetActions");
    const logPath = join(directory, "brightness.log");
    const level = join(directory, "eDP-1.level");
    const down = (minimum, steps = 1) =>
        job({ type: "brightness", step: 5, minimum }, 1, steps, "negative", "eDP-1");
    const read = "brightness display --monitor eDP-1";
    await fs.writeFile(level, "9\n");
    await enqueue(down(), down(undefined, 4), down(undefined, 4));
    await waitFor(() => ipc("actions"), r => r.completed === 2, "merged brightness reduction");
    assert.deepEqual(await readLines(logPath), [read, read + " 4%", read, read + " 1%"]);
    await enqueue(down());
    await waitFor(() => ipc("actions"), r => r.completed === 3, "no-op at minimum");
    assert.equal((await readLines(logPath)).length, 5);
    await enqueue(down(0));
    await waitFor(() => ipc("actions"), r => r.completed === 4, "explicit zero");
    assert.equal((await readLines(logPath)).at(-1), read + " 0%");
    await fs.writeFile(level, "invalid");
    await enqueue(down());
    await waitFor(() => ipc("actions"), r => r.error.includes("Invalid"), "reject bad level");
    assert.equal((await readLines(logPath)).at(-1), read);
    await fs.unlink(level);
    await enqueue(down());
    await waitFor(() => ipc("actions"), r => r.error.includes("exit"), "missing screen");
    assert.equal((await readLines(logPath)).length, 9);
    await fs.writeFile(level, "30");
    await fs.writeFile(join(directory, "pause"), "");
    await enqueue(down());
    await waitFor(() => readLines(logPath), lines => lines.length === 10, "read started");
    await ipc("discard");
    await waitFor(() => ipc("actions"), r => !r.current, "discard during read");
    assert.equal((await readLines(logPath)).length, 10);
    assert.equal(await fs.readFile(level, "utf8"), "30");
});
