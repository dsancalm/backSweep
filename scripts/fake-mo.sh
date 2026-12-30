#!/bin/bash
# Stands in for `mo` in the interface test. It draws like the real one and deletes nothing.
# With --dry-run it calls the real `mo`.
set -euo pipefail

for argument in "$@"; do
    if [[ "$argument" == "--dry-run" ]]; then exec "$0.real" "$@"; fi
done

green=$'\033[0;32m' purple=$'\033[1;35m' gray=$'\033[0;2m' reset=$'\033[0m'
trap 'printf "\n%sCleanup interrupted%s\n" "$purple" "$reset"; exit 130' INT

printf '\033[2J\033[H\n%sClean Your Mac%s\n\n' "$purple" "$reset"
printf '%s➤%s System caches need sudo. %sEnter%s continue, %sSpace%s skip: ' \
    "$purple" "$reset" "$green" "$reset" "$gray" "$reset"
IFS= read -rsn1 choice
if [[ -z "$choice" ]]; then printf '\r\033[K'; fi
if [[ "$choice" == $'\033' ]]; then
    printf '%sCanceled%s\n' "$gray" "$reset"
    exit 0
fi
if [[ "$choice" != " " ]]; then
    # A letter is already the start of the password.
    if [[ -z "$choice" ]]; then printf '%s➤%s Enter your credentials:\nPassword:' "$purple" "$reset"; fi
    IFS= read -rs password
    password="$choice$password"
    printf '\n'
    if [[ "$password" == "test-passwordé´" ]]; then
        printf '%s✓%s Admin access granted\n\n' "$green" "$reset"
    else
        printf 'Authentication failed with %q\n\n' "$password"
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
summary="Cleanup complete"
if [[ "${1:-}" == "optimize" ]]; then summary="Optimization Complete"; fi
printf '%s%s%s\nRemoved: 310.5MB · 108 items\n' "$purple" "$summary" "$reset"
printf '======================================================================\n\n'
