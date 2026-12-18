# Settings reference

Bar Scroll uses `~/.config/omarchy/bar-scroll.json`. The panel and manual file edits take effect when the configuration passes validation. The settings file stays on disk after uninstall.

## Configuration

| Key | Values |
| --- | --- |
| `version` | `1` |
| `enabled` | `true` or `false` |
| `scope` | `empty` skips occupied widget areas, `fallback` runs after widgets, `override` tries the gesture before widgets |
| `reverseScroll` | Reverse the action direction after reading the system scroll direction. Defaults to `false`. |
| `touchpad` | Handle touchpad scrolling in addition to a physical wheel. Defaults to `false`. |
| `allowCommands` | Execute configured programs, including inside sequences. Defaults to `false`. |
| `bindings` | Up to 32 gesture and action objects. An empty array disables gesture matches. |

A gesture requires `axis` (`horizontal` or `vertical`) and a `modifiers` array containing any of `ctrl`, `shift`, `alt`, and `super`. Use `[]` for an unmodified wheel. It also accepts `direction` (`both`, `positive`, or `negative`), `region` (`any`, `left`, `center`, or `right`), and `monitor` (`any` or a connector name from `hyprctl monitors`). Their defaults are `both`, `any`, and `any`.

A positive direction is up or right. The regions are three equal spans from left to right on a horizontal bar and from top to bottom on a vertical bar. Match priority is screen, then region, then direction. Duplicate gestures are rejected after modifier ordering is normalized.

## Actions

| Type | Parameters and behavior |
| --- | --- |
| `volume` | `step` from 1 to 20 percent. Uses Omarchy's output routing, 100% cap, and OSD. |
| `brightness` | `step` from 1 to 20 percent. Optional `minimum` accepts the number `1` (default) or `0`. Omarchy targets the bar's screen. |
| `microphone` | `step` from 1 to 20 percent. Adjusts the default PipeWire source with WirePlumber. |
| `keyboard-light` | Uses the device's native backlight steps through Omarchy. |
| `workspace` | Moves one slot in the bar screen's Omarchy workspace block. Stops at the ends. |
| `window` | Cycles through windows in the screen's current regular workspace. Wraps at the ends. |
| `media` | Previous or next track. Prefers a playing MPRIS player that supports the requested operation. |
| `media-seek` | `step` from 1 to 20 seconds. Seeks within the selected MPRIS player. |
| `command` | `positive` and `negative` argument arrays. Direction-specific bindings only require the corresponding array. |
| `sequence` | `actions` contains two to four non-nested action objects. Runs in order and stops on a reported error. |

Keeping gestures on empty bar space is the default. With `override`, a matching gesture owns the wheel event even if the device has to accumulate a fractional step first. Hyprland shortcuts can consume some modifiers before the bar receives them, including Omarchy's default Super+wheel bindings.

### Minimum display brightness

Each brightness action has its own minimum, including actions in sequences. Existing settings with no `minimum` stop at 1%. Select **Minimum brightness → 0%** in the gesture editor or set the action to `{"type":"brightness","step":5,"minimum":0}` to allow a fully dark screen. Scroll up to recover. Some displays have a hardware floor, and Omarchy's DDC backend can clamp the request to 1%.

Downward wheel events read the current level on the bar's monitor. A burst uses the same steps as separate ticks, including one point at a time at or below 5% with the default step. Bar Scroll sends a single absolute target for each batch. It skips writes at or below the limit and stops on a failed or invalid read. The setting leaves volume, keyboard backlight, and brightness keys unchanged.

## Example

```json
{
  "version": 1,
  "enabled": true,
  "scope": "empty",
  "bindings": [
    {
      "gesture": { "axis": "vertical", "modifiers": [] },
      "action": { "type": "volume", "step": 5 }
    },
    {
      "gesture": { "axis": "vertical", "modifiers": ["shift"], "monitor": "eDP-1" },
      "action": { "type": "brightness", "step": 5, "minimum": 1 }
    },
    {
      "gesture": { "axis": "horizontal", "modifiers": ["ctrl"], "region": "right" },
      "action": { "type": "media" }
    }
  ]
}
```

For a configured program, set `allowCommands` to `true` and use a value such as `{"type":"command","positive":["playerctl","next"],"negative":["playerctl","previous"]}`. Bar Scroll passes the arguments directly to the executable.

For quick access to the JSON editor, use `omarchy-shell shell summon sametcn99.bar-scroll '{"view":"json"}'`.
