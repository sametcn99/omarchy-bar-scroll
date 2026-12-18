# Changelog

## Unreleased

- Limit downward screen brightness gestures to 1% by default, even when fast scrolling merges several steps. Set **Minimum brightness** to 0% on a gesture to allow zero where supported.
- Read brightness on the gesture's monitor before decreasing it. Skip the write if the read fails or the display is already at or below the limit.

## 1.0.6

- Give each bar ownership of its wheel input surface so removing a monitor cannot leave a widget-owned overlay attached to a deleted window.
- Leave the cursor shape to the underlying widgets and stop delivering events immediately when switching bars.
- Add regression tests for both teardown orders, bar replacement and repeated display removal.

## 1.0.5

- Fix modifier gestures such as Ctrl + scroll for display brightness when another application has keyboard focus on Hyprland 0.57.
- Restore gesture detection on cloned Omarchy bars.

## 1.0.4

- Prevent the menu installer from overwriting an existing Omarchy menu file, including one created while the installer is running.
- Document how to add both shortcuts to an existing menu.

## 1.0.3

- Navigate settings, gesture forms, the JSON editor, and confirmation screens with the arrow keys. Move vertically between rows and horizontally across a row. Long lists scroll to keep the focused control visible.
- Open dropdowns with **Enter** or **Space**, move through options with the arrow keys, and close the dropdown with **Esc** before leaving the form.
- Start deletion and shortcut conflict confirmations on **Cancel**. Restore focus to the edited field or gesture after cancelling or saving.
- Press **Enter** to edit a number or JSON and **Esc** to return to arrow-key navigation. Invalid JSON edits can be discarded explicitly. Add regression coverage that navigates forms, confirmations, and long lists without Tab.

## 1.0.2

- Show saved gestures under **Learn → Bar Scroll Gestures** in the Omarchy menu. The list updates as gestures are added, edited, or removed.
- Check Hyprland wheel shortcuts when saving a gesture from the gesture editor or JSON panel. Review matching shortcuts and choose **Cancel** or **Save anyway**.
- Add the gesture list shortcut through the existing menu installer. After updating an existing installation, rerun `scripts/install-menu.py` from the installed plugin directory to add the new entry.
- Publish an English and Turkish project site with an interactive demo, screenshots, installation commands, downloads, and a complete uninstall guide. The README also covers uninstall and cleanup.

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
