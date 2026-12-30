#!/bin/bash
# Stands in for `mo` in the interface test. It draws like the real one and deletes nothing.
# With --dry-run it calls the real `mo`.
set -euo pipefail

for argument in "$@"; do
    if [[ "$argument" == "--dry-run" ]]; then exec "${REAL_MO:-/opt/homebrew/bin/mo.real}" "$@"; fi
done

green=$'\033[0;32m' purple=$'\033[1;35m' gray=$'\033[0;2m' reset=$'\033[0m'
trap 'printf "\n%sCleanup interrupted%s\n" "$purple" "$reset"; exit 130' INT

printf '\033[2J\033[H\n%sClean Your Mac%s\n\n' "$purple" "$reset"
printf '%s➤%s System caches need sudo. %sEnter%s continue, %sSpace%s skip: ' \
    "$purple" "$reset" "$green" "$reset" "$gray" "$reset"
IFS= read -rsn1 choice
printf '\r\033[K'
if [[ -z "$choice" ]]; then
    printf '%s➤%s Enter your credentials:\nPassword:' "$purple" "$reset"
    IFS= read -rs password
    printf '\n'
    if [[ "$password" == "test-password" ]]; then
        printf '%s✓%s Admin access granted\n\n' "$green" "$reset"
    else
        printf 'Authentication failed, continuing with user-level cleanup\n\n'
    fi
else
    printf ' %sSkipped%s\n\n' "$gray" "$reset"
fi

for section in "User essentials" "App caches" "Browsers" "Cloud & Office" "Developer tools" "Apps & utilities" \
    "Virtualization" "Application Support" "App leftovers"; do
    printf '%s➤ %s%s\n' "$purple" "$section" "$reset"
    for frame in '|' '/' '-' $'\\' '|' '/'; do
        printf '\r  %s Scanning...\033[K' "$frame"
        sleep 0.08
    done
    printf '\r\033[2K  %s✓%s %s cache · 12 items, %s34.5MB%s\n\n' "$green" "$reset" "$section" "$green" "$reset"
done
printf '======================================================================\n'
printf '%sCleanup complete%s\nRemoved: 310.5MB · 108 items\n' "$purple" "$reset"
printf '======================================================================\n\n'
