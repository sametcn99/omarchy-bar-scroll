#!/usr/bin/env bash
set -euo pipefail

cd "$BAR_SCROLL_TEST_DIR"
config="$HOME/.config/omarchy/bar-scroll.json"
plugin=sametcn99.bar-scroll
qt_pid=""
media_pid=""
windows_pid=""
control_pid=""
pipewire_pid=""
wireplumber_pid=""
pulse_pid=""

Hyprland --config "$BAR_SCROLL_TEST_DIR/hyprland.lua" > compositor.log 2>&1 &
compositor_pid=$!
trap 'for process in "$qt_pid" "$media_pid" "$windows_pid" "$control_pid" "$pulse_pid" "$wireplumber_pid" "$pipewire_pid" "$compositor_pid"; do
    if [[ -n $process ]]; then kill "$process" 2>/dev/null || true; fi
done' EXIT

socket_ready() {
    for socket in "$XDG_RUNTIME_DIR"/wayland-*; do
        if [[ -S $socket ]]; then
            WAYLAND_DISPLAY=$socket
            return 0
        fi
    done
    return 1
}

await() {
    for _ in {1..45}; do
        if "$@"; then return; fi
        sleep 0.2
    done
    printf 'Timed out: %s\n' "$*" >&2
    if declare -f status >/dev/null; then
        status >&2 || true
        fixture >&2 || true
        ipc shell listShellConfig | jq -c '.bar.position' >&2 || true
    fi
    if declare -f keyboard >/dev/null; then
        keyboard >&2 || true
    fi
    hyprctl -j cursorpos >&2 || true
    hyprctl -j layers | jq -c '[.. | objects | select(.namespace? == "omarchy-bar")]' >&2 || true
    hyprctl -j monitors | jq -c '[.[] | {name, width, height, activeWorkspace}]' >&2 || true
    return 1
}

await socket_ready
export WAYLAND_DISPLAY
export HYPRLAND_INSTANCE_SIGNATURE QT_QUICK_BACKEND=software
instance_ready() {
    HYPRLAND_INSTANCE_SIGNATURE=$(hyprctl -j instances 2>/dev/null | jq -er '.[0].instance' 2>/dev/null)
}
await instance_ready
start_shell() {
    quickshell -p "$OMARCHY_PATH/shell" >> shell.log 2>&1 &
    qt_pid=$!
}
stop_shell() {
    kill "$qt_pid"
    wait "$qt_pid" || true
    qt_pid=""
}
start_shell

ipc() { quickshell ipc -p "$OMARCHY_PATH/shell" call "$@"; }
status() { ipc "$plugin" status; }
fixture() { ipc test.bar-scroll-fixture status; }
keyboard() { ipc test.bar-scroll-keyboard status; }
focused() { keyboard | jq -e --arg name "$1" '.focus == $name and .focusInView' >/dev/null; }
choice_open() { keyboard | jq -e '.choiceOpen' >/dev/null; }
window_shown() {
    hyprctl -j layers | jq -e '.. | objects | select(.namespace? == "omarchy-bar-scroll-settings")' >/dev/null
}
adapter_attached() { status 2>/dev/null | jq -e '.enabled and (.screens | length > 0)' >/dev/null 2>&1; }
count_actions() { status | jq -e --argjson count "$1" '.completed == $count and .actionError == ""' >/dev/null; }
fixture_ready() { fixture | jq -e '.point != null' >/dev/null; }
fixture_count() {
    fixture | jq -e --argjson wheels "$1" --argjson clicks "$2" '(.wheels == $wheels) and (.clicks == $clicks)' >/dev/null
}
write_config() {
    local before
    before=$(status | jq -r '.configRevision')
    mv -- "$config.tmp" "$config"
    await revision_advanced "$before"
}
revision_advanced() { status | jq -e --argjson before "$1" '.configRevision > $before' >/dev/null; }

set_action() {
    local action=$1
    jq -n --argjson action "$action" '{
        version: 1, enabled: true, scope: "empty", allowCommands: true,
        bindings: [{gesture: {axis: "vertical", modifiers: []}, action: $action}]
    }' > "$config.tmp"
    write_config
}

set_config() {
    local scope=$1 axis=$2
    jq -n --arg scope "$scope" --arg axis "$axis" '{
        version: 1, enabled: true, scope: $scope,
        bindings: [{gesture: {axis: $axis, modifiers: []}, action: {type: "volume", step: 7}}]
    }' > "$config.tmp"
    write_config
}

bar_layer() {
    hyprctl -j layers | jq -ce '[.. | objects | select(.namespace? == "omarchy-bar" and .w > 0 and .h > 0)] | first'
}
bar_rect() { bar_layer | jq -er '[.x, .y, .w, .h] | @tsv'; }
point() {
    local x=$1 y=$2 event=$3 width height
    read -r width height < <(hyprctl -j monitors | jq -r '.[0] | [.width, .height] | @tsv')
    ./pointer "$((width / 2))" "$((height / 2))" "$width" "$height" move
    ./pointer "$x" "$y" "$width" "$height" "$event"
}
point_gap() {
    local x y width height
    read -r x y width height < <(bar_rect)
    point "$((x + width / 2))" "$((y + height / 2))" "$1"
}
point_fixture() {
    local x y width height widget_x widget_y
    await fixture_ready
    read -r x y width height < <(bar_rect)
    read -r widget_x widget_y < <(fixture | jq -er '.point | [.x, .y] | @tsv')
    # A fresh popup can displace the layer's origin or resize its window.
    if (( widget_x >= width )); then widget_x=$((width - 1)); fi
    if (( widget_y >= height )); then widget_y=$((height - 1)); fi
    point "$((x + widget_x))" "$((y + widget_y))" "$1"
}
await adapter_attached
await fixture_ready
await bar_layer >/dev/null
point_gap vertical
await count_actions 1
grep -Fx 'audio output volume +5' actions.log
point_fixture vertical
await fixture_count 1 0
count_actions 1
point_fixture click
await fixture_count 1 1
printf 'PASS wheel and click delivery in the stock bar\n'

omarchy-shell shell summon "$plugin" '{}'
await window_shown
omarchy-shell shell hide "$plugin"
menu_installer="$HOME/.config/omarchy/plugins/$plugin/scripts/install-menu.py"
menu_config="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
cp -- "$menu_config" "$BAR_SCROLL_TEST_DIR/existing-menu.jsonc"
"$menu_installer"
cmp -- "$menu_config" "$BAR_SCROLL_TEST_DIR/existing-menu.jsonc"
mv -- "$menu_config" "$BAR_SCROLL_TEST_DIR/menu-fixture.jsonc"
"$menu_installer"
"$menu_installer"
test "$(grep -Fc '"setup.plugin.bar-scroll-settings"' "$menu_config")" -eq 1
test "$(grep -Fc '"learn.bar-scroll-gestures"' "$menu_config")" -eq 1
menu_shortcut_opens() {
    omarchy menu summon setup.plugin.bar-scroll-settings >/dev/null && window_shown
}
await menu_shortcut_opens
if [[ -n ${BAR_SCROLL_SCREENSHOT:-} ]]; then
    sleep 0.5
    grim "$BAR_SCROLL_TEST_DIR/settings.png"
fi
omarchy-shell shell hide "$plugin"
learn_shortcut_opens() {
    omarchy menu summon learn.bar-scroll-gestures >/dev/null && window_shown
}
await learn_shortcut_opens
omarchy-shell shell hide "$plugin"
printf 'PASS direct IPC, existing menu preservation, and both native menu shortcuts\n'

set_config fallback vertical
point_fixture vertical
await fixture_count 2 1
count_actions 1
point_gap vertical
await count_actions 2
tail -1 actions.log | grep -Fx 'audio output volume +7'

set_config override vertical
point_fixture vertical
await count_actions 3
fixture_count 2 1
set_config empty horizontal
point_gap horizontal
await count_actions 4
printf 'PASS fallback, override, horizontal wheel and live update\n'

printf '{' > "$config"
sleep 0.35
point_gap horizontal
await count_actions 5
status | jq -e '.configError != ""' >/dev/null
printf 'PASS invalid settings preserve the last valid update\n'

set_config empty vertical
point_gap finger
sleep 0.25
count_actions 5
jq '.touchpad = true' "$config" > "$config.tmp"
mv -- "$config.tmp" "$config"
sleep 0.35
point_gap finger
await count_actions 6
point_gap vertical
await count_actions 7
tail -1 actions.log | grep -Fx 'audio output volume +7'
printf 'PASS touchpad-style axis input follows the setting and preserves wheel units\n'

omarchy-shell shell summon "$plugin" '{"view":"json"}'
await window_shown
sleep 0.25
updated='{"version":1,"enabled":true,"scope":"empty","bindings":[{"gesture":{"axis":"vertical","modifiers":[]},"action":{"type":"volume","step":9}}]}'
wtype -M ctrl -k a -m ctrl "$updated" -M ctrl -k s -m ctrl
panel_saved() { jq -e '.bindings[0].action.step == 9' "$config" >/dev/null; }
await panel_saved
omarchy-shell shell hide "$plugin"
point_gap vertical
await count_actions 8
tail -1 actions.log | grep -Fx 'audio output volume +9'
printf 'PASS the settings panel persists a live change\n'

omarchy-shell shell summon "$plugin" '{}'
await window_shown
await focused 'Add gesture'
wtype -k Up
await focused 'Close'
wtype -k Down -k Return
await focused 'CTRL'
wtype -k Escape
await focused 'Add gesture'
jq -e '.bindings | length == 1' "$config" >/dev/null

wtype -k Return
await focused 'CTRL'
wtype -k Right
await focused 'SHIFT'
wtype -k Right
await focused 'ALT'
wtype -k Right
await focused 'SUPER'
wtype -k Down
await focused 'Axis'
wtype -k Return
await choice_open
wtype -k End -k Escape
await focused 'Axis'
keyboard | jq -e '.page == "editor" and (.choiceOpen | not) and .editorGesture.axis == "vertical"' >/dev/null
wtype -k space
await choice_open
wtype -k Down -k Return
await focused 'Axis'
keyboard | jq -e '.editorGesture.axis == "horizontal"' >/dev/null
wtype -k Return
await choice_open
wtype -k Up -k Return -k Right
await focused 'Direction'
keyboard | jq -e '(.choiceOpen | not) and .editorGesture.axis == "vertical"' >/dev/null
wtype -k Return
await choice_open
wtype -k Down -k Return
keyboard | jq -e '.editorGesture.direction == "positive"' >/dev/null
wtype -k Return
await choice_open
wtype -k Up -k Return -k Left -k Down
await focused 'Bar region'
wtype -k Return
await choice_open
wtype -k End -k Return
keyboard | jq -e '.editorGesture.region == "right"' >/dev/null
wtype -k Return
await choice_open
wtype -k Home -k Return -k Right
await focused 'Screen connector'
wtype -k Return
await choice_open
wtype -k End -k Return
keyboard | jq -e '.editorGesture.monitor != "any"' >/dev/null
wtype -k Return
await choice_open
wtype -k Home -k Return
await focused 'Screen connector'
wtype -k Down
await focused 'Step (%)'
wtype -k Left
await focused 'Action'
wtype -k Return
await choice_open
wtype -k Home -k Down -k Return
keyboard | jq -e '.editorAction.type == "brightness" and .editorAction.minimum == 1' >/dev/null
wtype -k Down
await focused 'Minimum brightness'
wtype -k Return
await choice_open
wtype -k End -k Return
keyboard | jq -e '.editorAction.minimum == 0' >/dev/null
wtype -k Up
await focused 'Action'
wtype -k Right
await focused 'Step (%)'
wtype -k Return 4 -k Escape
keyboard | jq -e '.editorAction.step == 4 and .editorAction.minimum == 0' >/dev/null
printf 'PASS brightness defaults to 1 percent and keeps explicit zero when editing the step\n'
wtype -k Left
await focused 'Action'
wtype -k Return
await choice_open
wtype -k End -k Return
keyboard | jq -e '.editorAction.type == "sequence"' >/dev/null
wtype -k Return
await choice_open
wtype -k Home -k Return -k Right
await focused 'Step (%)'
wtype -k Return 7 -k Left
await focused 'Step (%)'
keyboard | jq -e '.editingText' >/dev/null
wtype -k Escape
keyboard | jq -e '.editorAction.step == 7' >/dev/null
printf 'PASS keyboard navigation reaches and edits every field in both directions\n'

wtype -M ctrl -k s -m ctrl
await focused 'Cancel'
keyboard | jq -e '.confirming and (.warning | contains("Fixture scroll conflict"))' >/dev/null
sleep 0.4
jq -e '.bindings | length == 1' "$config" >/dev/null
if [[ -n ${BAR_SCROLL_SCREENSHOT:-} ]]; then
    grim "$BAR_SCROLL_TEST_DIR/conflict.png"
fi
wtype -k Return
await focused 'Step (%)'
wtype -M ctrl -k s -m ctrl
await focused 'Cancel'
wtype -k Right
await focused 'Save anyway'
wtype -k Return
gesture_added() {
    jq -e '.bindings | length == 2 and .[1].gesture.modifiers == ["ctrl"] and .[1].action.step == 7' "$config" >/dev/null
}
await gesture_added
await focused 'CTRL + Vertical · Output volume'
printf 'PASS a matching Hyprland shortcut requires confirmation before saving\n'

wtype -k Up -k Return
await focused 'CTRL'
wtype -k Right -k space -M ctrl -k s -m ctrl
gesture_edited() {
    jq -e '.bindings | length == 2 and .[0].gesture.modifiers == ["shift"]
        and .[0].action.step == 9 and .[1].gesture.modifiers == ["ctrl"]' "$config" >/dev/null
}
await gesture_edited
await focused 'SHIFT + Vertical · Output volume'

wtype -k Down -k Return
await focused 'CTRL'
wtype -k Down -k Down -k Down -k Right -k Down
await focused 'Save gesture'
wtype -k Left
await focused 'Remove gesture'
wtype -k Return
await focused 'Cancel'
wtype -M ctrl -k s -m ctrl
gesture_edited
wtype -k Escape
await focused 'Remove gesture'
gesture_edited
wtype -k Return
await focused 'Cancel'
wtype -k Right
await focused 'Remove gesture'
wtype -k Return
gesture_removed() {
    jq -e '.bindings | length == 1 and .[0].gesture.modifiers == ["shift"]' "$config" >/dev/null
}
await gesture_removed
await focused 'SHIFT + Vertical · Output volume'
omarchy-shell shell hide "$plugin"
printf 'PASS separate gesture screens add, edit, cancel, and remove gestures\n'

omarchy-shell shell summon "$plugin" '{"view":"json"}'
await window_shown
await focused 'JSON editor'
wtype -k Up
await focused 'Back'
wtype -k Down
await focused 'JSON editor'
wtype -k Down -k Left -k Left -k Left -k Left
await focused 'Copy JSON'
wtype -k Up -k Return
await focused 'JSON editor'
wtype -M ctrl -k a -m ctrl "{" -k Left
keyboard | jq -e '.editingText' >/dev/null
wtype -k Escape -k Escape
await focused 'Keep editing'
wtype -k Return
await focused 'JSON editor'
wtype -k Escape
await focused 'Keep editing'
wtype -k Right
await focused 'Discard JSON edits'
wtype -k Return
await focused 'Edit JSON'
gesture_removed
wtype -k Return
await focused 'JSON editor'
updated=$(jq -c '.bindings[0].gesture.modifiers = ["ctrl"]' "$config")
wtype -M ctrl -k a -m ctrl "$updated" -M ctrl -k s -m ctrl
sleep 0.4
gesture_removed
wtype -k Escape
await focused 'JSON editor'
wtype -M ctrl -k s -m ctrl
await focused 'Cancel'
wtype -k Right -k Return
json_gesture_saved() { jq -e '.bindings[0].gesture.modifiers == ["ctrl"]' "$config" >/dev/null; }
await json_gesture_saved
await focused 'Edit JSON'
omarchy-shell shell hide "$plugin"
printf 'PASS saving changed gestures from the JSON editor checks for conflicts\n'

await learn_shortcut_opens
if [[ -n ${BAR_SCROLL_SCREENSHOT:-} ]]; then
    sleep 0.5
    grim "$BAR_SCROLL_TEST_DIR/shortcuts-before.png"
fi
jq '.bindings[0].gesture.modifiers = ["shift"]' "$config" > "$config.tmp"
write_config
if [[ -n ${BAR_SCROLL_SCREENSHOT:-} ]]; then
    sleep 0.5
    grim "$BAR_SCROLL_TEST_DIR/shortcuts-after.png"
fi
omarchy-shell shell hide "$plugin"

saved_config=$(cat "$config")
jq '.bindings = [.bindings[0] as $rule | range(32) as $index
    | $rule | .gesture.monitor = "TEST-\($index)"]' "$config" > "$config.tmp"
write_config
omarchy-shell shell summon "$plugin" '{}'
await focused 'SHIFT + Vertical · Output volume'
down_keys=()
for index in {1..31}; do down_keys+=(-k Down); done
wtype "${down_keys[@]}"
last_gesture_focused() {
    keyboard | jq -e '.description == "TEST-31" and .scrolled and .focusInView' >/dev/null
}
await last_gesture_focused
wtype -k Down
await focused 'Enable gestures'
wtype -k space
keyboard | jq -e '.draftEnabled | not' >/dev/null
wtype -k Return -k Down
await focused 'Scroll area'
wtype -k Return
await choice_open
wtype -k End -k Return
await focused 'Scroll area'
keyboard | jq -e '.draftEnabled and .draftScope == "override"' >/dev/null
wtype -k Down
await focused 'Enable touchpad gestures'
wtype -k Down
await focused 'Reverse scroll directions'
wtype -k Down
await focused 'Allow configured programs to run'
wtype -k Down -k Left -k Left -k Left
await focused 'Edit JSON'
wtype -k Escape
await learn_shortcut_opens
await focused 'Gestures'
wtype -k End
shortcuts_scrolled() { keyboard | jq -e '.page == "shortcuts" and .scrolled' >/dev/null; }
await shortcuts_scrolled
wtype -k Home
keyboard | jq -e '.scrolled | not' >/dev/null
omarchy-shell shell hide "$plugin"
printf '%s\n' "$saved_config" > "$config.tmp"
write_config
printf 'PASS keyboard focus scrolls long lists and reaches the general settings\n'

workspace_number() { hyprctl -j activeworkspace | jq -r '.id'; }
initial_workspace=$(workspace_number)
set_action '{"type":"workspace"}'
point_gap vertical
await count_actions 9
workspace_changed() { [[ $(workspace_number) -eq $((initial_workspace + 1)) ]]; }
await workspace_changed

quickshell -p "$BAR_SCROLL_TEST_DIR/windows.qml" > windows.log 2>&1 &
windows_pid=$!
test_windows() {
    hyprctl -j clients | jq -e '[.[] | select(.title | startswith("Bar Scroll test"))] | length == 2' >/dev/null
}
await test_windows
selected_title=$(hyprctl -j activewindow | jq -r '.title')
set_action '{"type":"window"}'
point_gap vertical
await count_actions 10
window_changed() {
    local title
    title=$(hyprctl -j activewindow | jq -r '.title')
    [[ $title == "Bar Scroll test"* && $title != "$selected_title" ]]
}
await window_changed
printf 'PASS native workspace and window switching\n'

python3 media.py &
media_pid=$!
await test -f media.ready
set_action '{"type":"media"}'
point_gap vertical
await count_actions 11
await grep -Fx 'Next' media.log
set_action '{"type":"media-seek","step":8}'
point_gap vertical
await count_actions 12
await grep -Fx 'Seek 8000000' media.log
printf 'PASS MPRIS track switching and seeking\n'

set_action '{"type":"sequence","actions":[{"type":"command","positive":["record-argument","a;b"],"negative":["true"]},{"type":"volume","step":3}]}'
point_gap vertical
await count_actions 13
tail -2 actions.log | head -1 | grep -Fx 'program <a;b>'
tail -1 actions.log | grep -Fx 'audio output volume +3'
set_action '{"type":"sequence","actions":[{"type":"command","positive":["false"],"negative":["true"]},{"type":"volume","step":4}]}'
point_gap vertical
action_failed() { status | jq -e '.completed == 13 and (.actionError | contains("exit 1"))' >/dev/null; }
await action_failed
sleep 0.25
tail -1 actions.log | grep -Fx 'audio output volume +3'
printf 'PASS ordered actions and stop-on-error behavior\n'

pipewire > pipewire.log 2>&1 &
pipewire_pid=$!
wireplumber > wireplumber.log 2>&1 &
wireplumber_pid=$!
pipewire-pulse > pipewire-pulse.log 2>&1 &
pulse_pid=$!
pulse_ready() { pactl info >/dev/null 2>&1; }
await pulse_ready
pactl load-module module-null-sink sink_name=bar_scroll_test channels=2 channel_map=front-left,front-right
pactl set-default-sink bar_scroll_test
default_sink() { [[ $(pactl get-default-sink) == bar_scroll_test ]]; }
await default_sink
pactl set-sink-volume bar_scroll_test 40%
sink_volume() {
    pactl -f json list sinks | jq -e --arg volume "$1" 'any(.[]; .name == "bar_scroll_test"
        and .volume["front-left"].value_percent == $volume)' >/dev/null
}
await sink_volume 40%
touch real-audio
set_action '{"type":"volume","step":5}'
point_gap vertical
await count_actions 14
if ! await sink_volume 45%; then
    pactl get-sink-volume bar_scroll_test >&2
    exit 1
fi
printf 'PASS Omarchy volume command changes an isolated PipeWire sink\n'

configured_edge() {
    ipc shell listShellConfig | jq -e --arg edge "$1" '.bar.position == $edge' >/dev/null
}
bar_at() {
    local edge=$1 width height
    read -r width height < <(hyprctl -j monitors | jq -r '.[0] | [.width, .height] | @tsv')
    bar_layer | jq -e --arg edge "$edge" --argjson width "$width" --argjson height "$height" '
        if $edge == "top" then .w > .h and .y < ($height / 2)
        elif $edge == "bottom" then .w > .h and .y >= ($height / 2)
        elif $edge == "left" then .h > .w and .x < ($width / 2)
        else .h > .w and .x >= ($width / 2)
        end' >/dev/null
}
two_screens() { status | jq -e '(.screens | length) == 2' >/dev/null; }
one_screen() { status | jq -e '(.screens | length) == 1' >/dev/null; }
for cycle in {1..10}; do
    hyprctl output create headless BAR-SCROLL-TEST
    await two_screens
    hyprctl output remove BAR-SCROLL-TEST
    await one_screen
    kill -0 "$qt_pid"
done
printf 'PASS ten monitor attach/detach cycles in the same shell\n'

# Test the plugin against each stock layout starting from a freshly mounted
# bar. This keeps the wheel assertion independent of Omarchy's edge animation.
rm -- real-audio
for edge in bottom left right top; do
    omarchy bar position "$edge"
    stop_shell
    start_shell
    await adapter_attached
    await configured_edge "$edge"
    await bar_at "$edge"
    point_gap vertical
    await count_actions 1
done
printf 'PASS scrolling in all four native bar positions\n'

# Remove the conflict fixture after the editor has exercised it.
hyprctl eval 'hl.unbind("CTRL + mouse_up")'
jq -n '{
    version: 1, enabled: true, scope: "empty", touchpad: true,
    bindings: [
        {gesture: {axis: "vertical", modifiers: []}, action: {type: "volume", step: 7}},
        {gesture: {axis: "vertical", modifiers: ["ctrl"]}, action: {type: "brightness", step: 5}}
    ]
}' > "$config.tmp"
write_config
modifier_bridge_ready() { status | jq -e '.compositorModifiers' >/dev/null; }
await modifier_bridge_ready
hyprctl dispatch 'hl.dsp.focus({ window = "title:^Bar Scroll test A$" })'
test_window_focused() { hyprctl -j activewindow | jq -e '.title | startswith("Bar Scroll test ")' >/dev/null; }
await test_window_focused
monitor=$(status | jq -er '.screens[0]')

mkfifo control-input
./hold-control < control-input &
control_pid=$!
exec {control_input}>control-input
control_held() { [[ $(hyprctl repl 'hl.is_key_down("Control_L")') == true ]]; }
await control_held
point_gap vertical
await count_actions 2
tail -1 actions.log | grep -Fx "brightness display --monitor $monitor +5%"
point_gap finger
await count_actions 3
tail -1 actions.log | grep -Fx "brightness display --monitor $monitor +5%"
point_gap vertical-down
await count_actions 4
tail -1 actions.log | grep -Fx "brightness display --monitor $monitor 1%"
test_window_focused
printf '\n' >&"$control_input"
exec {control_input}>&-
wait "$control_pid"
control_pid=""
point_gap vertical
await count_actions 5
tail -1 actions.log | grep -Fx 'audio output volume +7'
printf 'PASS Ctrl scroll changes brightness with another client focused and volume resumes on release\n'

omarchy plugin remove "$plugin" --yes
ipc shell listPlugins | jq -e --arg id "$plugin" 'all(.[]; .id != $id)' >/dev/null
test -s "$config"
point_fixture vertical
await fixture_count 1 0
printf 'PASS uninstall preserves local settings and native widget services\n'
