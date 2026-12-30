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

# Only the bubble, on a transparent background.
shot_window() { screencapture -x -o -l "$(ui window)" "$out/$1.png" || failures=$((failures + 1)); }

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

# The first time, macOS asks whether the app can control other apps. The bubble must not cover the question.
start -AppleLanguages '(en)' -AppleLocale en_US
do_ui open
wait_for 10 "Cleanup preview"
do_ui press "Cleanup preview"
wait_for 120 "Nothing was changed"
shot 0-permission
order="$(ui order)"
if [[ "$(grep -m 1 -oE '^(backSweep|UserNotificationCenter)' <<< "$order")" != UserNotificationCenter ]]; then
    echo "The question of macOS is not in front of the bubble:" >&2
    echo "$order" >&2
    failures=$((failures + 1))
fi
pkill -x backSweep || true
killall UserNotificationCenter || true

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

start -AppleLanguages '(en)' -AppleLocale en_US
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

do_ui press "Bars"
do_ui press "Folder"
sleep 1
shot 4-preview-bars
do_ui press "Ring"
do_ui press "Category"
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
do_ui type "test⌘-passwordé´⌤"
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

# A double click opens the confirmation and does not confirm, and another one starts Mole and does not answer it.
do_ui open
sleep 1
do_ui press "Cleanup preview"
wait_for 120 "Nothing was changed"
sleep 1
do_ui doubleclick "Clean…"
wait_for 5 "Nothing has started yet"
sleep 1
wait_for 1 "Nothing has started yet"
do_ui doubleclick "Clean now"
wait_for 10 "Continue with password"
sleep 1
wait_for 1 "Continue with password"
do_ui press "Stop"
wait_for 5 "Stopped"
do_ui press "Exit"

# A command that ends while its bubble is away keeps the result until the user sees it.
do_ui open
sleep 1
do_ui press "Optimize"
wait_for 10 "Nothing has started yet"
do_ui press "Optimize now"
wait_for 10 "Skip system caches"
do_ui press "Skip system caches"
do_ui open
wait_for 30 "Finished"
shot 11-menu-after-optimizing
# Preparing the other command does not lose it.
do_ui press "Clean"
wait_for 10 "Nothing has started yet"
do_ui press "Cancel"
do_ui open
wait_for 5 "Finished"
do_ui press "Optimize"
wait_for 5 "Optimization Complete"
sleep 1
shot 11-optimize-shown-again
do_ui press "Exit"

# Mole returns 0 when the user leaves at its question, and that is not a finished cleanup.
do_ui open
sleep 1
do_ui press "Clean"
wait_for 10 "Nothing has started yet"
do_ui press "Clean now"
wait_for 10 "Continue with password"
do_ui type "⎋"
wait_for 5 "Stopped"
shot 11-clean-left
do_ui press "Exit"

# A letter at that question is the start of the password. Then Space would not skip, and the button has to go.
do_ui open
sleep 1
do_ui press "Clean"
wait_for 10 "Nothing has started yet"
do_ui press "Clean now"
wait_for 10 "Continue with password"
do_ui type "h"
wait_for 5 "What you type now is hidden"
shot 11-clean-typed
[[ "$(ui has "Skip system caches")" == false ]] || { echo "Skip is still offered" >&2; failures=$((failures + 1)); }
# The question before quitting must not be under the bubble.
do_ui quit
wait_for 5 "Mole is still running"
sleep 1
shot 11-quit-question
do_ui press "Keep running"
wait_for 5 "What you type now is hidden"
do_ui press "Stop"
wait_for 5 "Stopped"
do_ui press "Exit"

start -AppleLanguages '(es)' -AppleLocale es_ES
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

# The pictures of the README show the output of a real Mole that the unit tests keep. What it finds in the runner
# changes with every image.
fixtures="$PWD/Tests/BackSweepCoreTests/Fixtures"
printf '#!/bin/bash\nsed "s|/Users/runner/.config/mole|%s|" "%s/clean.txt"\n' "$fixtures" "$fixtures" |
    sudo tee "$mo" > /dev/null
readme_shots() {
    do_ui open
    wait_for 10 "$1"
    do_ui press "$1"
    wait_for 10 "$2"
    sleep 1
    shot_window "$3-light"
    dark true
    shot_window "$3-dark"
    dark false
}
start -AppleLanguages '(en)' -AppleLocale en_US
readme_shots "Cleanup preview" "Nothing was changed" preview
start -AppleLanguages '(es)' -AppleLocale es_ES
readme_shots "Vista previa de limpieza" "No se ha cambiado nada" preview-es

# An app in use is not in the figures, and the preview has to name it.
start -AppleLanguages '(en)' -AppleLocale en_US
printf '#!/bin/bash\necho "Dry run complete - no changes made"\necho "Skipped in this preview · Xcode, Notion"\n' |
    sudo tee "$mo" > /dev/null
do_ui open
sleep 1
do_ui press "Cleanup preview"
wait_for 10 "In use, so not in this preview: Xcode, Notion"
wait_for 1 "Size unknown"
sleep 1
shot 19-preview-in-use

# A preview that fails has to say so in the bubble and in the menu.
start -AppleLanguages '(en)' -AppleLocale en_US
printf '#!/bin/bash\necho "Something went wrong"\nexit 3\n' | sudo tee "$mo" > /dev/null
do_ui open
sleep 1
do_ui press "Cleanup preview"
wait_for 10 "It ended with code 3"
shot 15-preview-failed
do_ui open
wait_for 5 "Failed"
shot 16-menu-failed
# Opening it again shows why it failed. A new one would end with code 4.
printf '#!/bin/bash\nexit 4\n' | sudo tee "$mo" > /dev/null
do_ui press "Cleanup preview"
wait_for 5 "It ended with code 3"
do_ui open
sleep 1

# Mole can disappear while a bubble is open. The preview has to say so instead of waiting for it.
do_ui press "Optimize"
wait_for 5 "See the preview first"
sudo rm "$mo"
do_ui press "See the preview first"
wait_for 5 "Mole is not installed"
shot 18-preview-without-mole
do_ui open
sleep 1

# Without Mole the menu explains how to install it.
do_ui press "Quit"
start -AppleLanguages '(en)' -AppleLocale en_US
do_ui open
wait_for 10 "Mole is not installed"
do_ui press "Copy"
sleep 1
shot 17-mole-missing
[[ "$(pbpaste)" == "brew install mole" ]] || { echo "The command was not copied" >&2; failures=$((failures + 1)); }

echo "$failures failed steps"
((failures == 0))
