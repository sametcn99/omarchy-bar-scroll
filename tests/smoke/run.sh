#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
omarchy_path=${OMARCHY_PATH:-/usr/share/omarchy}
[[ -r $omarchy_path/shell/shell.qml && -n ${WAYLAND_DISPLAY:-} && -n ${XDG_RUNTIME_DIR:-} ]] || {
    printf 'Run this smoke test from an Omarchy Wayland session.\n' >&2
    exit 1
}

sandbox=$(mktemp -d /tmp/bar-scroll-test.XXXXXX)
trap 'code=$?; if (( code == 0 )) && [[ ${BAR_SCROLL_KEEP_SMOKE:-0} != 1 ]]; then
    rm -rf -- "$sandbox"
else
    printf "Smoke logs: %s\n" "$sandbox" >&2
    if (( code != 0 )); then tail -35 "$sandbox/results.log" 2>/dev/null || true; fi
fi' EXIT

fixture_home="$sandbox/fixture-home"
config_root="$fixture_home/.config/omarchy"
plugin="$config_root/plugins/sametcn99.bar-scroll"
mkdir -m 700 "$sandbox/runtime"
mkdir -p "$plugin" "$config_root/extensions" "$sandbox/bin"
cp -r "$root"/{BarWidget.qml,Panel.qml,Service.qml,manifest.json,adapter,core,i18n,settings,scripts} "$plugin/"
cp "$root/tests/smoke/KeyboardProbe.qml" "$plugin/"
jq '.entryPoints.panel = "KeyboardProbe.qml"' "$root/manifest.json" > "$plugin/manifest.json"
cp -r "$root/tests/smoke/fixture" "$config_root/plugins/test.bar-scroll-fixture"
cp "$root"/tests/smoke/{session.sh,media.py,windows.qml} "$sandbox/"
cp "$root/tests/smoke/actions.sh" "$sandbox/bin/omarchy"
cat > "$sandbox/bin/record-argument" <<'COMMAND'
#!/usr/bin/env bash
printf 'program <%s>\n' "$1" >> "$BAR_SCROLL_TEST_DIR/actions.log"
COMMAND
chmod +x "$sandbox/bin/omarchy" "$sandbox/bin/record-argument"

jq '.bar.layout = {left: [{id: "test.bar-scroll-fixture"}, {id: "sametcn99.bar-scroll"}],
    centerBegin: [], center: [], centerEnd: [], right: [], tray: []} |
    .bar.background = "opaque" | .plugins = []' \
    "$omarchy_path/config/omarchy/shell.json" > "$config_root/shell.json"

cat > "$config_root/extensions/omarchy-menu.jsonc" <<'MENU'
{
  // Keep this existing menu entry during installation.
  "smoke.existing": {"label": "Smoke test entry", "action": "true"},
}
MENU
cat > "$sandbox/hyprland.lua" <<'HYPRLAND'
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
hl.config({ xwayland = { enabled = false } })
package.path = os.getenv("OMARCHY_PATH") .. "/?.lua;" .. package.path
o = { bind_expressions = {} }
require("default.hypr.helpers")
o.workspaces = require("default.hypr.monitor-workspaces")
o.bind("CTRL + mouse_up", "Fixture scroll conflict", "true")
HYPRLAND

protocol="https://raw.githubusercontent.com/swaywm/wlroots/0855cdacb2eeeff35849e2e9c4db0aa996d78d10/protocol/wlr-virtual-pointer-unstable-v1.xml"
curl --fail --silent --show-error --location "$protocol" --output "$sandbox/pointer.xml"
keyboard_protocol="https://raw.githubusercontent.com/hyprwm/Hyprland/11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947/protocols/virtual-keyboard-unstable-v1.xml"
curl --fail --silent --show-error --location "$keyboard_protocol" --output "$sandbox/keyboard.xml"
(
    cd "$sandbox"
    printf '%s  %s\n' 3ff6d540be0bc5228195bf072bde42117ea17945a5c2061add5d3cf97d6bb524 pointer.xml | sha256sum --check
    wayland-scanner client-header pointer.xml pointer-client.h
    wayland-scanner private-code pointer.xml pointer-protocol.c
    cc -Wall -Wextra -Werror -I . -o pointer "$root/tests/smoke/pointer.c" pointer-protocol.c -lwayland-client
    printf '%s  %s\n' 7ad7870003ecd592cae47dc19d277a609b7f18fd7b7be012623cf3225a7294f5 keyboard.xml | sha256sum --check
    wayland-scanner client-header keyboard.xml keyboard-client.h
    wayland-scanner private-code keyboard.xml keyboard-protocol.c
    cc -Wall -Wextra -Werror -I . -o hold-control "$root/tests/smoke/hold-control.c" keyboard-protocol.c -lwayland-client -lxkbcommon
)

parent_socket=$WAYLAND_DISPLAY
[[ $parent_socket == /* ]] || parent_socket="$XDG_RUNTIME_DIR/$parent_socket"

bwrap --unshare-net --ro-bind / / --dev /dev --dev-bind /dev/dri /dev/dri --proc /proc --tmpfs /tmp \
    --bind "$sandbox" "$sandbox" --bind "$sandbox/runtime" /tmp/bs \
    --bind "$fixture_home" "$HOME" --die-with-parent \
    --setenv BAR_SCROLL_SCREENSHOT "${BAR_SCROLL_SCREENSHOT:-}" \
    --setenv OMARCHY_PATH "$omarchy_path" --setenv BAR_SCROLL_TEST_DIR "$sandbox" \
    --setenv XDG_RUNTIME_DIR /tmp/bs --setenv XDG_CONFIG_HOME "$HOME/.config" \
    --setenv XDG_STATE_HOME "$HOME/.local/state" --setenv XDG_CACHE_HOME "$HOME/.cache" \
    --setenv XDG_DATA_HOME "$HOME/.local/share" --setenv WAYLAND_DISPLAY "$parent_socket" \
    --setenv PATH "$sandbox/bin:$omarchy_path/bin:/usr/bin" \
    --setenv PIPEWIRE_RUNTIME_DIR /tmp/bs --setenv PULSE_SERVER unix:/tmp/bs/pulse/native \
    --setenv PULSE_RUNTIME_PATH /tmp/bs/pulse --unsetenv PIPEWIRE_REMOTE \
    --setenv DBUS_SYSTEM_BUS_ADDRESS unix:path=/tmp/bs/no-system-bus \
    --unsetenv HYPRLAND_INSTANCE_SIGNATURE --unsetenv DBUS_SESSION_BUS_ADDRESS --unsetenv DISPLAY \
    --unsetenv BASH_ENV -- dbus-run-session bash "$sandbox/session.sh" > "$sandbox/results.log" 2>&1

grep -F 'PASS ' "$sandbox/results.log"
