const { appendFileSync, existsSync, writeFileSync } = require("node:fs");

const [log, marker, gate] = process.argv.slice(2);

if (gate === "ignore-term") {
    process.on("SIGTERM", () => {});
    writeFileSync(log + ".pid", String(process.pid));
}
appendFileSync(log, marker + "\n");

if (gate) {
    const timer = setInterval(() => {
        if (gate !== "ignore-term" && existsSync(gate))
            clearInterval(timer);
    }, 30);
}
