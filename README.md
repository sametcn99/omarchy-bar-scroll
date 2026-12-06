# Omarchy Bar Scroll

Assign actions to mouse-wheel gestures on the built-in Omarchy bar. The default binding adjusts volume in the empty parts of the bar. Bar Scroll adds no visible indicator and runs in the existing Omarchy shell.

[Project website](https://sametcn99.github.io/omarchy-bar-scroll/) · Interactive demo, installation, and downloads · [Uninstall](#uninstall)

![Bar Scroll settings with a list of saved gestures and an Add gesture button](docs/screenshots/gesture-list.png)

## Install

Bar Scroll targets the built-in bar in **Omarchy 4.6.0** with Quickshell 0.3.2.

Install the plugin and add **Bar Scroll Settings** under **Setup → Plugins** in one step.

```sh
omarchy plugin add https://github.com/sametcn99/omarchy-bar-scroll.git --enable &&
  ~/.config/omarchy/plugins/sametcn99.bar-scroll/scripts/install-menu.py
```

If the plugin is already installed, run the menu script on its own. For an older checkout, run `omarchy plugin update sametcn99.bar-scroll` first.

```sh
~/.config/omarchy/plugins/sametcn99.bar-scroll/scripts/install-menu.py
```

The script adds the shortcut to `~/.config/omarchy/extensions/omarchy-menu.jsonc`, keeps existing items and comments, and backs up the existing menu file. Running it again keeps the same shortcut. Open **Super + Space → Setup → Plugins → Bar Scroll Settings**, or call the panel directly.

```sh
omarchy-shell shell summon sametcn99.bar-scroll '{}'
```

Choose a scroll area in the settings panel. **Empty bar space** reserves widget areas. **Entire bar, widgets first** handles wheel events that reach the bar without being accepted by a widget. **Entire bar, override widgets** tries your matching gesture first. The bar's normal mouse clicks and drags are still delivered.

Use the same summon command in an optional Hyprland keybinding. The plugin has no default keybinding.

## Settings

Select **Add gesture** or choose a saved gesture to open its editor. **Save gesture** applies the change and returns to the list. **Back**, **Cancel**, and **Esc** discard the uncommitted gesture edit.

![Bar Scroll gesture editor with a Shift and vertical wheel gesture for screen brightness](docs/screenshots/gesture-editor.png)

The settings file is `~/.config/omarchy/bar-scroll.json`. Changes take effect after validation. A malformed update leaves the last valid settings active. If the first load is malformed, gestures wait for a valid file.

Bindings match the selected axis and the exact set of modifiers. A screen-specific match outranks a region-specific match, which outranks a direction-specific match. The three regions divide the bar's long edge into thirds. Monitor names are the names shown by `hyprctl monitors`.

The panel supports output volume, microphone level, screen and keyboard backlight, workspace and window switching, MPRIS track switching and seeking, configured programs, and sequences of actions. Brightness and workspace actions target the screen where the gesture occurred. Desktop shortcuts that Hyprland consumes before delivery take precedence.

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

If you installed the menu shortcut, open `~/.config/omarchy/extensions/omarchy-menu.jsonc` and remove the entire `setup.plugin.bar-scroll-settings` entry. Adjust its separating comma as needed and keep the other entries. If the installer created the file and the shortcut is its only entry, you can delete the file.

### Remove settings and leftover files

After uninstalling and removing the menu shortcut, permanently delete your saved gestures.

```sh
rm -f -- "$HOME/.config/omarchy/bar-scroll.json"
```

- If the menu installer created a backup, it printed the path under `~/.config/omarchy/extensions/` with a name matching `omarchy-menu.jsonc.*.bak`. Check and delete the specific backup from Bar Scroll’s installer when you no longer need it.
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
