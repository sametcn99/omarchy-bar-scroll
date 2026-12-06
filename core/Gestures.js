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

function sample(angle, pixels, smooth, reverse, transpose = false) {
    const degrees = transpose ? { x: angle.y, y: angle.x } : angle;
    const distance = transpose ? { x: pixels.y, y: pixels.x } : pixels;
    const mainAxis = dominant(degrees);
    const pixelAxis = smooth ? dominant(distance) : null;
    const primary = mainAxis || pixelAxis;
    if (!primary)
        return null;
    const pixelsOnAxis = pixelAxis ? (primary.axis === "vertical" ? distance.y : distance.x) : 0;
    const value = pixelsOnAxis || primary.delta;
    const delta = reverse ? -value : value;
    return { axis: primary.axis, direction: delta > 0 ? "positive" : "negative",
        delta: Math.abs(delta), unit: pixelsOnAxis ? pixelUnit : angleUnit };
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
