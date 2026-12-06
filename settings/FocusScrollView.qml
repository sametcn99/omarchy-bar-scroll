import QtQuick
import QtQuick.Controls as Controls
import qs.Commons as Commons

Controls.ScrollView {
    id: view

    property bool keyboardScrollable: false
    signal navigationRequested(var event)
    contentWidth: availableWidth
    clip: true
    focusPolicy: keyboardScrollable ? Qt.TabFocus : Qt.NoFocus
    padding: keyboardScrollable ? Commons.Style.space(4) : 0
    Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff

    function scrollTo(y) {
        const flickable = contentItem;
        const top = flickable.originY;
        const bottom = top + Math.max(0, flickable.contentHeight - flickable.height);
        flickable.contentY = Math.max(top, Math.min(bottom, y));
    }

    function revealFocusedItem() {
        if (!visible || !contentItem || !Window.window)
            return;
        const focus = Window.window.activeFocusItem;
        const item = focus?.focusBounds || focus;
        const viewport = contentItem;
        // Popup delegates live in the window overlay, outside this scroll view.
        let parent = item;
        while (parent && parent !== viewport.contentItem)
            parent = parent.parent;
        if (!parent)
            return;

        const top = item.mapToItem(viewport.contentItem, 0, 0).y;
        const bottom = top + Math.min(item.height, viewport.height);
        if (top < viewport.contentY)
            scrollTo(top);
        else if (bottom > viewport.contentY + viewport.height)
            scrollTo(bottom - viewport.height);
    }

    onHeightChanged: Qt.callLater(view.revealFocusedItem)
    Connections {
        target: view.Window.window
        function onActiveFocusItemChanged() { Qt.callLater(view.revealFocusedItem); }
    }

    Keys.onPressed: function(event) {
        const pageKey = event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown;
        if (!pageKey && (!keyboardScrollable || Window.window.activeFocusItem !== view)) {
            navigationRequested(event);
            return;
        }
        const flickable = contentItem;
        const page = Math.max(1, flickable.height - Commons.Style.spacing.controlHeight);
        const step = Commons.Style.spacing.controlHeight;
        const next = {
            [Qt.Key_Up]: flickable.contentY - step,
            [Qt.Key_Down]: flickable.contentY + step,
            [Qt.Key_PageUp]: flickable.contentY - page,
            [Qt.Key_PageDown]: flickable.contentY + page,
            [Qt.Key_Home]: flickable.originY,
            [Qt.Key_End]: flickable.originY + flickable.contentHeight
        }[event.key];
        if (next !== undefined) {
            const previous = flickable.contentY;
            scrollTo(next);
            event.accepted = Math.abs(flickable.contentY - previous) > 0.5
                || (event.key !== Qt.Key_Up && event.key !== Qt.Key_Down);
        }
        if (!event.accepted)
            navigationRequested(event);
    }

    background: Rectangle {
        color: "transparent"
        radius: Commons.Style.cornerRadius
        border.color: Commons.Color.accent
        border.width: view.keyboardScrollable && view.activeFocus ? 1 : 0
    }
}
