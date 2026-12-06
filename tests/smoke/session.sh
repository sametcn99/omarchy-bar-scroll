#!/usr/bin/env bash
set -euo pipefail

cd "$BAR_SCROLL_TEST_DIR"
config="$HOME/.config/omarchy/bar-scroll.json"
plugin=sametcn99.bar-scroll
qt_pid=""
media_pid=""
windows_pid=""
pipewire_pid=""
wireplumber_pid=""
pulse_pid=""

Hyprland --config "$BAR_SCROLL_TEST_DIR/hyprland.lua" > compositor.log 2>&1 &
compositor_pid=$!
trap 'for process in "$qt_pid" "$media_pid" "$windows_pid" "$pulse_pid" "$wireplumber_pid" "$pipewire_pid" "$compositor_pid"; do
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
    if declare -f status >/dev/null; then status >&2 || true; fi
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
quickshell -p "$OMARCHY_PATH/shell" > shell.log 2>&1 &
qt_pid=$!

ipc() { quickshell ipc -p "$OMARCHY_PATH/shell" call "$@"; }
status() { ipc "$plugin" status; }
fixture() { ipc test.bar-scroll-fixture status; }
window_shown() {
    hyprctl -j layers | jq -e '.. | objects | select(.namespace? == "omarchy-bar-scroll-settings")' >/dev/null
}
adapter_attached() { status 2>/dev/null | jq -e '.enabled and (.screens | length > 0)' >/dev/null 2>&1; }
count_actions() { status | jq -e --argjson count "$1" '.completed == $count and .actionError == ""' >/dev/null; }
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

point() {
    local x=$1 y=$2 event=$3 width height
    read -r width height < <(hyprctl -j monitors | jq -r '.[0] | [.width, .height] | @tsv')
    if [[ $x == gap ]]; then x=$((width / 2)); fi
    ./pointer "$x" 64 "$width" "$height" move
    ./pointer "$x" "$y" "$width" "$height" "$event"
}
await adapter_attached
point gap 12 vertical
await count_actions 1
grep -Fx 'audio output volume +5' actions.log
point 44 12 vertical
await fixture_count 1 0
count_actions 1
point 44 12 click
await fixture_count 1 1
printf 'PASS wheel and click delivery in the stock bar\n'

omarchy-shell shell summon "$plugin" '{}'
await window_shown
omarchy-shell shell hide "$plugin"
omarchy menu summon setup.plugin.bar-scroll-settings
await window_shown
if [[ -n ${BAR_SCROLL_SCREENSHOT:-} ]]; then
    sleep 0.5
    grim "$BAR_SCROLL_TEST_DIR/settings.png"
fi
omarchy-shell shell hide "$plugin"
printf 'PASS direct and native menu settings entry points\n'

set_config fallback vertical
point 44 12 vertical
await fixture_count 2 1
count_actions 1
point gap 12 vertical
await count_actions 2
tail -1 actions.log | grep -Fx 'audio output volume +7'

set_config override vertical
point 44 12 vertical
await count_actions 3
fixture_count 2 1
set_config empty horizontal
point gap 12 horizontal
await count_actions 4
printf 'PASS fallback, override, horizontal wheel and live update\n'

printf '{' > "$config"
sleep 0.35
point gap 12 horizontal
await count_actions 5
status | jq -e '.configError != ""' >/dev/null
printf 'PASS invalid settings preserve the last valid update\n'

set_config empty vertical
point gap 12 finger
sleep 0.25
count_actions 5
jq '.touchpad = true' "$config" > "$config.tmp"
mv -- "$config.tmp" "$config"
sleep 0.35
point gap 12 finger
await count_actions 6
point gap 12 vertical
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
point gap 12 vertical
await count_actions 8
tail -1 actions.log | grep -Fx 'audio output volume +9'
printf 'PASS the settings panel persists a live change\n'

workspace_number() { hyprctl -j activeworkspace | jq -r '.id'; }
initial_workspace=$(workspace_number)
set_action '{"type":"workspace"}'
point gap 12 vertical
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
point gap 12 vertical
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
point gap 12 vertical
await count_actions 11
await grep -Fx 'Next' media.log
set_action '{"type":"media-seek","step":8}'
point gap 12 vertical
await count_actions 12
await grep -Fx 'Seek 8000000' media.log
printf 'PASS MPRIS track switching and seeking\n'

set_action '{"type":"sequence","actions":[{"type":"command","positive":["record-argument","a;b"],"negative":["true"]},{"type":"volume","step":3}]}'
point gap 12 vertical
await count_actions 13
tail -2 actions.log | head -1 | grep -Fx 'program <a;b>'
tail -1 actions.log | grep -Fx 'audio output volume +3'
set_action '{"type":"sequence","actions":[{"type":"command","positive":["false"],"negative":["true"]},{"type":"volume","step":4}]}'
point gap 12 vertical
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
point gap 12 vertical
await count_actions 14
if ! await sink_volume 45%; then
    pactl get-sink-volume bar_scroll_test >&2
    exit 1
fi
printf 'PASS Omarchy volume command changes an isolated PipeWire sink\n'

bar_layer() {
    hyprctl -j layers | jq -ce '[.. | objects | select(.namespace? == "omarchy-bar")] | first'
}
bar_at() {
    local edge=$1 width height
    read -r width height < <(hyprctl -j monitors | jq -r '.[0] | [.width, .height] | @tsv')
    case "$edge" in
        top) bar_layer | jq -e --argjson width "$width" '.y == 0 and .w == $width and .h > 0' >/dev/null ;;
        bottom) bar_layer | jq -e --argjson height "$height" '.y > 0 and .y + .h == $height' >/dev/null ;;
        left) bar_layer | jq -e --argjson height "$height" '.x == 0 and .h == $height and .w > 0' >/dev/null ;;
        right) bar_layer | jq -e --argjson width "$width" '.x > 0 and .x + .w == $width' >/dev/null ;;
    esac
}
bar_scroll() {
    local x y bar_width bar_height width height
    read -r x y bar_width bar_height < <(bar_layer | jq -r '[.x, .y, .w, .h] | @tsv')
    read -r width height < <(hyprctl -j monitors | jq -r '.[0] | [.width, .height] | @tsv')
    ./pointer "$((width / 2))" "$((height / 2))" "$width" "$height" move
    ./pointer "$((x + bar_width / 2))" "$((y + bar_height / 2))" "$width" "$height" vertical
}
rm -- real-audio
expected=14
for edge in bottom left right top; do
    omarchy bar position "$edge"
    await bar_at "$edge"
    bar_scroll
    expected=$((expected + 1))
    await count_actions "$expected"
done
printf 'PASS scrolling in all four native bar positions\n'

two_screens() { status | jq -e '(.screens | length) == 2' >/dev/null; }
one_screen() { status | jq -e '(.screens | length) == 1' >/dev/null; }
hyprctl output create headless BAR-SCROLL-TEST
await two_screens
hyprctl output remove BAR-SCROLL-TEST
await one_screen
printf 'PASS a second bar attaches and detaches with its monitor\n'

omarchy plugin remove "$plugin" --yes
ipc shell listPlugins | jq -e --arg id "$plugin" 'all(.[]; .id != $id)' >/dev/null
test -s "$config"
point 44 12 vertical
await fixture_count 3 1
printf 'PASS uninstall preserves local settings and native widget services\n'
