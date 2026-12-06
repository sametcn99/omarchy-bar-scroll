function nearest(current, candidates, dx, dy) {
    const vertical = dy !== 0;
    const sign = vertical ? dy : dx;
    let best = null;
    let bestRank = null;
    const center = (item, axis) => item[axis] + item[axis === "x" ? "width" : "height"] / 2;

    for (const item of candidates) {
        if (item === current)
            continue;
        const groupDistance = (item.group - current.group) * sign;
        if (groupDistance < 0 || (!vertical && groupDistance !== 0))
            continue;

        const axis = vertical ? "y" : "x";
        const crossAxis = vertical ? "x" : "y";
        const size = vertical ? "height" : "width";
        const crossSize = vertical ? "width" : "height";
        const distance = (center(item, axis) - center(current, axis)) * sign;
        const overlap = Math.min(current[crossAxis] + current[crossSize], item[crossAxis] + item[crossSize])
            - Math.max(current[crossAxis], item[crossAxis]);
        if (groupDistance === 0) {
            if (distance <= 0 || (!vertical && overlap <= 0))
                continue;
            // Columns can have slightly different control heights. Moving up
            // or down should skip other controls in the same visual row.
            if (vertical && distance < Math.min(current[size], item[size]) / 2)
                continue;
        }

        // Keep moving through an entire scrollable section before crossing
        // into the next one. Its offscreen rows still have logical positions.
        const primary = groupDistance === 0 ? distance : center(item, axis) * sign;
        const cross = Math.abs(center(item, crossAxis) - center(current, crossAxis));
        const rank = [groupDistance, Math.round(primary / 4), overlap > 0 ? 0 : 1, cross];
        if (bestRank) {
            const firstDifference = rank.findIndex((value, index) => value !== bestRank[index]);
            if (firstDifference < 0 || rank[firstDifference] > bestRank[firstDifference])
                continue;
        }
        best = item;
        bestRank = rank;
    }
    return best;
}

if (typeof module !== "undefined")
    module.exports = { nearest };
