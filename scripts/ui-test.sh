#!/bin/bash
# Drives the real app through the accessibility API and takes screenshots. Made for the CI runner:
# it replaces `mo` with scripts/fake-mo.sh, so it must not run on a personal Mac.
# Usage: scripts/ui-test.sh <output folder>
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "${CI:-}" == "true" ]] || { echo "This test replaces the installed mo. It only runs in CI." >&2; exit 1; }

out="$1"
app="$PWD/build/backSweep.app"
mo="$(command -v mo)"
mkdir -p "$out"

ui() { osascript scripts/ui.applescript "$@"; }

shot() { screencapture -x "$out/$1.png"; }

# wait_for <seconds> <text>: waits until the text is on screen.
wait_for() {
    local limit=$((SECONDS + $1))
    until [[ "$(ui has "$2")" == true ]]; do
        if ((SECONDS > limit)); then
            echo "Not found on screen: $2" >&2
            ui dump >&2 || true
            shot failure
            exit 1
        fi
        sleep 1
    done
    echo "✓ $2"
}

start() {
    pkill -x backSweep || true
    sleep 1
    open -n "$app" --args "$@"
    sleep 4
}

start -AppleLanguages '(en)'
ui open
wait_for 10 "Cleanup preview"
shot 1-menu

ui press "Cleanup preview"
sleep 2
shot 2-preview-running
wait_for 120 "Nothing was changed"
sleep 1
shot 3-preview-finished

ui press "Full output"
sleep 1
shot 4-preview-output

ui open
sleep 1
shot 5-menu-with-result
ui press "Optimization preview"
wait_for 120 "Nothing was changed"
sleep 1
shot 6-optimize-finished

# The destructive commands run against the stand-in.
sudo mv "$mo" "$mo.real"
sudo cp scripts/fake-mo.sh "$mo"
trap 'sudo mv -f "$mo.real" "$mo"' EXIT

ui open
sleep 1
ui press "Clean"
wait_for 10 "Nothing has started yet"
sleep 1
shot 7-clean-confirmation
ui press "Clean now"
wait_for 10 "Continue with password"
shot 8-clean-question
ui press "Continue with password"
wait_for 10 "What you type now is hidden"
ui type "test-password"
wait_for 10 "Admin access granted"
shot 9-clean-running
# The menu puts the bubble away, but the command goes on and can be shown again.
ui open
sleep 1
shot 10-menu-while-cleaning
ui press "Clean"
wait_for 30 "Cleanup complete"
wait_for 5 "Finished"
sleep 1
shot 11-clean-finished
ui press "Exit"
