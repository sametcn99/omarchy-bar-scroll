import QtQuick
import Quickshell.Io

Panel {
    id: probe

    IpcHandler {
        target: "test.bar-scroll-keyboard"

        function status(): string {
            const surface = probe.resources.find(object => object.shown !== undefined && object.contentItem);
            const window = surface?.contentItem.Window.window;
            const item = window?.activeFocusItem;
            let scroll = item ? item.parent : null;
            while (scroll && !(scroll.contentY !== undefined && scroll.contentItem))
                scroll = scroll.parent;
            const caret = item?.cursorRectangle;
            const y = scroll ? item.mapToItem(scroll, 0, caret ? caret.y : 0).y : 0;
            const height = caret ? caret.height : item?.height;
            const viewport = item?.keyboardScrollable ? item.contentItem : scroll;
            return JSON.stringify({
                page: probe.page,
                focus: item?.Accessible.name || "",
                description: item?.Accessible.description || "",
                editingText: !!item?.editingText,
                choiceOpen: !!probe.openChoice,
                scrolled: !!viewport && viewport.contentY > viewport.originY,
                focusInView: !scroll || (y >= -1 && y + height <= scroll.height + 1),
                confirming: probe.confirming,
                warning: probe.shortcutWarning,
                editorGesture: probe.editingBinding?.gesture || null,
                editorAction: probe.editingBinding?.action || null,
                draftEnabled: probe.draft.enabled,
                draftScope: probe.draft.scope
            });
        }
    }
}
