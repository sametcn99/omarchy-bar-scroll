#!/usr/bin/env bash
set -eu

case "${1:-} ${2:-}" in
    "audio output")
        if [[ -f $BAR_SCROLL_TEST_DIR/real-audio ]]; then
            exec "$OMARCHY_PATH/bin/omarchy" "$@"
        fi
        printf '%s\n' "$*" >> "$BAR_SCROLL_TEST_DIR/actions.log"
        ;;
    "brightness display"|"brightness keyboard")
        if [[ $2 == display && $# == 4 && $3 == --monitor ]]; then
            echo 2
            exit 0
        fi
        printf '%s\n' "$*" >> "$BAR_SCROLL_TEST_DIR/actions.log"
        ;;
    *)
        exec "$OMARCHY_PATH/bin/omarchy" "$@"
        ;;
esac
