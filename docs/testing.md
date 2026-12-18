# Testing

GitHub Actions validates the manifest against the Omarchy 4.6.0 validator and runs the menu installer, JavaScript, Qt wheel delivery, and headless Quickshell tests.

Run the same checks locally from the repository root.

```sh
omarchy plugin validate .
python3 tests/test_install_menu.py
node --test tests/*.test.js
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests
```

The headless tests launch Quickshell with a temporary runtime directory. They check settings file replacement, revision consistency, stale and overlapping saves, write failure recovery, queue limits, cancellation, and process termination.

Run `tests/smoke/run.sh` from an Omarchy Wayland session to check the real bar, menu, settings overlay, and action execution. It launches a nested Hyprland compositor in a Bubblewrap sandbox with a temporary home and session bus. The test requires Bubblewrap, a C compiler, Wayland headers and scanner, libxkbcommon, `curl`, `jq`, `wtype`, Python with D-Bus and GLib bindings, and the standard PipeWire tools. It downloads the pinned virtual pointer and keyboard protocols before launching the sandbox. Set `BAR_SCROLL_KEEP_SMOKE=1` to retain logs and `BAR_SCROLL_SCREENSHOT=1` to capture the panel with `grim`.

The smoke tests exercise pointer delivery on four native bar edges, gesture creation, editing, cancellation and removal, JSON saves, menu IPC, ten attach and detach cycles of a second bar in one shell, workspace and window switching, an isolated MPRIS player, action sequence order, and volume adjustment on a virtual PipeWire sink. Screen and keyboard backlight behavior depends on the hardware that Omarchy detects.

The Node tests check both brightness limits for all starting percentages, step sizes and burst lengths. The Quickshell fixture uses a fake Omarchy executable to verify monitor routing, merged writes, failed reads, and cancellation. The nested session tests the editor and wheel commands with simulated brightness so the host panel stays at its original level.

The offscreen WheelMount tests cover both destruction orders, switching between bars, and removing a window under the pointer. The bar content item must own the wheel surface. Changing only its visual parent can leave the widget holding items attached to a deleted window.
