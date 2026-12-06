# Changelog

## 1.0.1

- Open dedicated screens for adding and editing gestures. Saving returns to the gesture list.
- Add a menu installer that sets up **Setup → Plugins → Bar Scroll Settings** while preserving existing menu entries and comments.
- Refresh open settings with the correct values when the configuration changes on disk.
- Expand the regression tests for settings, process cleanup, wheel delivery, and the native menu. Update the README screenshots and installation commands.

## 1.0.0

- Add wheel gestures to the native Omarchy bar, including widget-first, empty-space, and override modes.
- Match physical wheels and optional touchpad gestures by axis, modifier, direction, region, and screen.
- Adjust output volume, microphone, and backlights, navigate workspaces and windows, control MPRIS players, or run a configured program or sequence.
- Edit and save live settings from the native panel or JSON. Open the panel through IPC or an optional native menu entry.
- Validate the plugin with GitHub Actions and exercise the native integration in an isolated Wayland session.
