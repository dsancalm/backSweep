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

# A failed step is noted and the test goes on, so one run shows everything that is wrong.
failures=0

swiftc scripts/ui.swift -o build/ui
ui() { build/ui "$@"; }

do_ui() { ui "$@" > /dev/null || failures=$((failures + 1)); }

shot() { screencapture -x "$out/$1.png"; }

dark() {
    osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1" ||
        failures=$((failures + 1))
    sleep 2
}

# wait_for <seconds> <text>: waits until the text is on screen.
wait_for() {
    local limit=$((SECONDS + $1))
    until [[ "$(ui has "$2")" == true ]]; do
        if ((SECONDS > limit)); then
            echo "Not found on screen: $2" >&2
            ui dump >&2 || true
            failures=$((failures + 1))
            shot "failure-$failures"
            return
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

# macOS asks once whether the app can control other apps. Nobody can answer here, so the answer is written before.
tcc="$HOME/Library/Application Support/com.apple.TCC/TCC.db"
for target in com.apple.systemevents com.apple.finder; do
    sqlite3 "$tcc" "
        CREATE TEMP TABLE answer AS SELECT * FROM access WHERE service = 'kTCCServiceAppleEvents' LIMIT 1;
        UPDATE answer SET client = 'io.github.dsancalm.backSweep', client_type = 0, csreq = NULL, auth_value = 2,
            indirect_object_identifier = '$target';
        INSERT OR REPLACE INTO access SELECT * FROM answer;
        SELECT client, indirect_object_identifier, auth_value FROM access WHERE client LIKE '%backSweep';"
done
killall tccd || true

start -AppleLanguages '(en)'
do_ui open
wait_for 10 "Cleanup preview"
shot 1-menu

do_ui press "Cleanup preview"
sleep 2
shot 2-preview-running
wait_for 120 "Nothing was changed"
sleep 1
shot 3-preview-finished
dark true
shot 3-preview-finished-dark
dark false

do_ui press "Full output"
sleep 1
shot 4-preview-output

do_ui open
sleep 1
shot 5-menu-with-result
do_ui press "Optimization preview"
wait_for 120 "Nothing was changed"
sleep 1
shot 6-optimize-finished

# The destructive commands run against the stand-in.
sudo mv "$mo" "$mo.real"
sudo cp scripts/fake-mo.sh "$mo"
trap 'sudo mv -f "$mo.real" "$mo"' EXIT

do_ui open
sleep 1
do_ui press "Clean"
wait_for 10 "Nothing has started yet"
sleep 1
shot 7-clean-confirmation
do_ui press "Clean now"
wait_for 10 "Continue with password"
shot 8-clean-question
do_ui press "Continue with password"
wait_for 10 "What you type now is hidden"
do_ui type "test-password"
wait_for 10 "Admin access granted"
shot 9-clean-running
# The menu puts the bubble away, but the command goes on and can be shown again.
do_ui open
sleep 1
shot 10-menu-while-cleaning
do_ui press "Clean"
wait_for 30 "Cleanup complete"
wait_for 5 "Finished"
sleep 1
shot 11-clean-finished
do_ui press "Exit"

start -AppleLanguages '(es)'
do_ui open
wait_for 10 "Vista previa de limpieza"
do_ui press "Vista previa de limpieza"
wait_for 120 "No se ha cambiado nada"
sleep 1
shot 12-spanish
dark true
shot 13-spanish-dark
do_ui open
sleep 1
shot 14-spanish-menu-dark
dark false

echo "$failures failed steps"
((failures == 0))
