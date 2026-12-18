# Omarchy Bar Scroll

Assign actions to mouse-wheel gestures on the built-in Omarchy bar. The default binding adjusts volume in the empty parts of the bar. Bar Scroll adds no visible indicator and runs in the existing Omarchy shell.

[Omarchy Plugin Marketplace](https://omarchyplugins.com/plugin.html?id=sametcn99.bar-scroll) · [Project website, interactive demo and downloads](https://sametcn99.github.io/omarchy-bar-scroll/) · [Uninstall](#uninstall)

![Bar Scroll settings with a list of saved gestures and an Add gesture button](docs/screenshots/gesture-list.png)

## Install

Bar Scroll targets the built-in bar in **Omarchy 4.6.0** with Quickshell 0.3.2. Microphone gestures use `wpctl` from WirePlumber, and track gestures require an MPRIS-compatible player.

Install and enable the plugin.

```sh
omarchy plugin add https://github.com/sametcn99/omarchy-bar-scroll.git --enable
```

### Add the menu shortcuts

If `~/.config/omarchy/extensions/omarchy-menu.jsonc` is missing, you can create it with both shortcuts by running the optional installer with Python 3 available. For an older checkout, run `omarchy plugin update sametcn99.bar-scroll` first.

```sh
~/.config/omarchy/plugins/sametcn99.bar-scroll/scripts/install-menu.py
```

If the file already exists, add only the missing entries from the example inside its outer braces. If the file uses an `"items"` object, add them inside that object. Keep existing entries and comments, and separate entries with commas. Omarchy's default user menu file already includes a commented example.

```json
{
  "setup.plugin.bar-scroll-settings": {
    "label": "Bar Scroll Settings",
    "description": "Configure mouse-wheel gestures",
    "action": "omarchy-shell shell summon sametcn99.bar-scroll '{}'"
  },
  "learn.bar-scroll-gestures": {
    "label": "Bar Scroll Gestures",
    "description": "See the current mouse-wheel shortcuts for the bar",
    "action": "omarchy-shell shell summon sametcn99.bar-scroll '{\"view\":\"shortcuts\"}'"
  }
}
```

If your extension file is empty or contains only comments, paste the whole object after any comments.

### Open the settings panel

Press **Super + Space** and choose **Setup → Plugins → Bar Scroll Settings** if you added the menu shortcut, or open the panel directly.

```sh
omarchy-shell shell summon sametcn99.bar-scroll '{}'
```

Choose a scroll area in the settings panel. **Empty bar space** reserves widget areas. **Entire bar, widgets first** handles wheel events that reach the bar without being accepted by a widget. **Entire bar, override widgets** tries your matching gesture first. The bar's normal mouse clicks and drags are still delivered.

Use the same summon command in an optional Hyprland keybinding. The plugin has no default keybinding.

## Settings

Select **Add gesture** or choose a saved gesture to open its editor. **Save gesture** applies the change and returns to the list. **Back**, **Cancel**, and **Esc** discard the uncommitted gesture edit.

Use **↑ / ↓** to move between rows and **← / →** to move across a row. Press **Enter** or **Space** to activate a button or open a selector. In a selector, use the arrow keys to highlight an option and **Enter** to select it. In a text field, press **Enter** to edit and **Esc** to return to navigation. **Ctrl+S** saves from the gesture form or JSON editor. Confirmation screens focus the cancel option first.

**Learn → Bar Scroll Gestures** shows the current gesture list next to Omarchy’s **Keybindings** menu entry. It reads the active settings, so additions, edits, and removals appear automatically.

When you save a new or edited gesture, Bar Scroll checks Hyprland’s live shortcut list for the same wheel direction and modifier keys. It shows matching system shortcuts before writing the change. Choose **Cancel** to return to the editor or **Save anyway** to keep your gesture. A system shortcut may still intercept that scroll. The **Edit JSON** panel also checks new or changed gestures when you save.

![Bar Scroll gesture editor with a Shift and vertical wheel gesture for screen brightness](docs/screenshots/gesture-editor.png)

The settings file is `~/.config/omarchy/bar-scroll.json`. Changes take effect after validation. A malformed update leaves the last valid settings active. If the first load is malformed, gestures wait for a valid file.

Bindings match the selected axis and the exact set of modifiers. A screen-specific match outranks a region-specific match, which outranks a direction-specific match. The three regions divide the bar's long edge into thirds. Monitor names are the names shown by `hyprctl monitors`.

The panel supports output volume, microphone level, screen and keyboard backlight, workspace and window switching, MPRIS track switching and seeking, configured programs, and sequences of actions. Brightness and workspace actions target the screen where the gesture occurred. Desktop shortcuts that Hyprland consumes before delivery take precedence.

Screen brightness stops at **1%** by default, including rapid wheel movements. To allow zero for a specific gesture, edit it, select **Screen brightness → Minimum brightness → 0%**, then save. Some screens go completely dark at zero. Scroll up on the same bar to raise brightness again. Monitor firmware and Omarchy may enforce a higher minimum.

Configured programs require **Allow configured programs to run**. In **Edit JSON**, set each direction to an array with the executable followed by its arguments. For example, `"positive": ["playerctl", "next"]`. Arguments are passed directly to the program.

The [settings reference](docs/settings.md) covers the JSON fields, action parameters, and examples. **Edit JSON** can copy or paste configurations through the clipboard. **Save** or **Ctrl+S** applies a valid configuration.

![Bar Scroll JSON editor showing screen brightness and volume bindings](docs/screenshots/json-editor.png)

Check the attachment and action status from the terminal.

```sh
omarchy-shell sametcn99.bar-scroll status
```

## Uninstall

### Keep your gesture settings

Run the Omarchy removal command in a terminal and confirm the prompt. Your saved gestures stay in `~/.config/omarchy/bar-scroll.json` for a future reinstall.

```sh
omarchy plugin remove sametcn99.bar-scroll
```

If you added the menu shortcuts, open `~/.config/omarchy/extensions/omarchy-menu.jsonc` and remove the Bar Scroll entries you added under `setup.plugin.bar-scroll-settings` and `learn.bar-scroll-gestures`. Adjust their separating commas as needed and keep the other entries. If the installer created the file and it contains only Bar Scroll shortcuts, you can delete the file.

### Remove settings and leftover files

After uninstalling and removing the menu shortcuts, permanently delete your saved gestures.

```sh
rm -f -- "$HOME/.config/omarchy/bar-scroll.json"
```

- Older menu installers may have created a backup named `omarchy-menu.jsonc.*.bak`. Delete a specific backup once you no longer need it.
- If you installed the files manually without Git, Omarchy may report a backup directory under `~/.config/omarchy/plugins/` named `.sametcn99.bar-scroll.bak.*`. Delete the directory reported by the removal command.
- If you added a Hyprland keybinding for Bar Scroll, remove the binding you added from your Hyprland configuration.

## Development

```sh
omarchy plugin validate .
python3 tests/test_install_menu.py
node --test tests/*.test.js
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests
```

The [Wayland smoke test](docs/testing.md) runs a nested Hyprland session and uses the stock Omarchy bar to exercise the plugin end to end.

`adapter/` owns the built-in bar's visual scene integration. `core/` owns config validation, wheel normalization, and action scheduling. The panel and adapter share the plugin's own service. Recheck the native scene integration when adding support for another Omarchy release.
