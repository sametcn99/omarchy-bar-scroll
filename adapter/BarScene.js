function isWidgetSlot(item) {
    return item && "widgetKey" in item && "widgetRoom" in item
        && "activeItem" in item && "window" in item;
}

function findSlot(item) {
    for (let current = item; current; current = current.parent) {
        if (isWidgetSlot(current))
            return current;
    }
    return null;
}

function widgetAt(item, origin, x, y) {
    for (const child of item.children) {
        if (!child.visible)
            continue;

        const local = child.mapFromItem(origin, x, y);
        if (child.clip && !child.contains(local))
            continue;

        if (isWidgetSlot(child) && child.activeItem && child.activeItem.visible) {
            const area = child.widgetRoom;
            const position = area.mapFromItem(origin, x, y);
            if (area.contains(position))
                return child;
        }

        const nested = widgetAt(child, origin, x, y);
        if (nested)
            return nested;
    }
    return null;
}

if (typeof module !== "undefined")
    module.exports = { findSlot, widgetAt };
