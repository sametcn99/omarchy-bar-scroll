const angleUnit = 120;
const pixelUnit = 35;
const maxSteps = 8;
const resetAfterMs = 240;

function dominant(point) {
    const x = point.x;
    const y = point.y;
    if (x === 0 && y === 0)
        return null;
    return Math.abs(y) >= Math.abs(x)
        ? { axis: "vertical", delta: y } : { axis: "horizontal", delta: x };
}

function sample(angle, pixels, usePixels, reverse) {
    const pixel = usePixels ? dominant(pixels) : null;
    const primary = pixel || dominant(angle);
    if (!primary)
        return null;
    const delta = reverse ? -primary.delta : primary.delta;
    return { axis: primary.axis, direction: delta > 0 ? "positive" : "negative",
        delta: Math.abs(delta), unit: pixel ? pixelUnit : angleUnit };
}

function collect(previous, sample, key, now) {
    const carry = previous && previous.key === key && now - previous.time < resetAfterMs
        ? previous.carry : 0;
    const total = carry + sample.delta;
    return {
        steps: Math.min(maxSteps, Math.floor(total / sample.unit)),
        rest: { key, time: now, carry: total % sample.unit }
    };
}

if (typeof module !== "undefined")
    module.exports = { sample, collect };
