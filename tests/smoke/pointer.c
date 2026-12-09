#include <linux/input-event-codes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wayland-client.h>

#include "pointer-client.h"

static struct zwlr_virtual_pointer_manager_v1 *manager;

static void add_global(void *data, struct wl_registry *registry, uint32_t name,
                       const char *interface, uint32_t version) {
    (void)data;
    if (strcmp(interface, zwlr_virtual_pointer_manager_v1_interface.name) == 0) {
        manager = wl_registry_bind(registry, name, &zwlr_virtual_pointer_manager_v1_interface,
                                   version < 2 ? version : 2);
    }
}

static void remove_global(void *data, struct wl_registry *registry, uint32_t name) {
    (void)data;
    (void)registry;
    (void)name;
}

static const struct wl_registry_listener listener = {add_global, remove_global};

int main(int argc, char **argv) {
    if (argc != 6) {
        fprintf(stderr, "Usage: %s X Y WIDTH HEIGHT vertical|vertical-down|horizontal|finger|click|move\n", argv[0]);
        return 2;
    }
    const char *action = argv[5];
    struct wl_display *display = wl_display_connect(NULL);
    if (!display)
        return 3;

    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &listener, NULL);
    if (wl_display_roundtrip(display) < 0 || !manager) {
        fprintf(stderr, "The test compositor does not expose a virtual pointer\n");
        return 4;
    }

    struct zwlr_virtual_pointer_v1 *pointer =
        zwlr_virtual_pointer_manager_v1_create_virtual_pointer(manager, NULL);
    zwlr_virtual_pointer_v1_motion_absolute(pointer, 1, atoi(argv[1]), atoi(argv[2]),
                                            atoi(argv[3]), atoi(argv[4]));
    zwlr_virtual_pointer_v1_frame(pointer);
    wl_display_roundtrip(display);

    if (strcmp(action, "move") == 0) {
        // The initial absolute motion is the entire gesture.
    } else if (strcmp(action, "click") == 0) {
        zwlr_virtual_pointer_v1_button(pointer, 2, BTN_LEFT, WL_POINTER_BUTTON_STATE_PRESSED);
        zwlr_virtual_pointer_v1_frame(pointer);
        zwlr_virtual_pointer_v1_button(pointer, 3, BTN_LEFT, WL_POINTER_BUTTON_STATE_RELEASED);
    } else if (strcmp(action, "finger") == 0) {
        zwlr_virtual_pointer_v1_axis(pointer, 2, WL_POINTER_AXIS_VERTICAL_SCROLL, wl_fixed_from_int(-55));
        zwlr_virtual_pointer_v1_axis_source(pointer, WL_POINTER_AXIS_SOURCE_FINGER);
        zwlr_virtual_pointer_v1_frame(pointer);
        zwlr_virtual_pointer_v1_axis_stop(pointer, 3, WL_POINTER_AXIS_VERTICAL_SCROLL);
    } else {
        const uint32_t axis = strcmp(action, "horizontal") == 0
            ? WL_POINTER_AXIS_HORIZONTAL_SCROLL : WL_POINTER_AXIS_VERTICAL_SCROLL;
        const int direction = strcmp(action, "vertical-down") == 0 ? 1 : -1;
        zwlr_virtual_pointer_v1_axis_discrete(pointer, 2, axis, wl_fixed_from_int(direction * 15), direction);
        zwlr_virtual_pointer_v1_axis_source(pointer, WL_POINTER_AXIS_SOURCE_WHEEL);
    }
    zwlr_virtual_pointer_v1_frame(pointer);
    const int result = wl_display_roundtrip(display);
    zwlr_virtual_pointer_v1_destroy(pointer);
    zwlr_virtual_pointer_manager_v1_destroy(manager);
    wl_registry_destroy(registry);
    wl_display_disconnect(display);
    return result < 0 ? 1 : 0;
}
