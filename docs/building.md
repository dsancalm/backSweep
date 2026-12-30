# Building backSweep

[Leer en castellano](building.es.md)

backSweep is a Swift package without external dependencies. It is built with the Swift tools of Xcode 16 or later, on a Mac. All the commands are run from the root of the repository.

## Application

The application is built with the following command.

`scripts/build-app.sh`

This command generates `build/backSweep.app`, for Apple silicon and Intel, with an ad hoc signature. A version number can be added as a parameter, for example `scripts/build-app.sh 1.2.0`. Without it the version is `0.0.0`.

## Tests

The tests of the logic are run with:

`swift test`

They cover the search for `mo`, the arguments of each command, the reading of what Mole prints and the terminal. None of them runs the installed Mole.

The format of the code and the translations are checked with:

`swift format lint --recursive --strict Sources Tests Package.swift`

`python3 scripts/check-translations.py`

There is also a test of the interface, `scripts/ui-test.sh`, which opens the app, presses its buttons and takes screenshots. It replaces `mo` with a stand-in that deletes nothing, so it only runs in GitHub Actions.

During development only the commands with `--dry-run` should be run, because `mo clean` deletes files without asking.

## Modules

* `BackSweepCore`: logic without interface. It finds `mo`, runs it and understands what it prints. The tests cover this module.
* `BackSweep`: the menu, the bubble and the views, in SwiftUI.

## Publishing a version

Versions are published by GitHub Actions. When a pull request is merged into `main`, the `Release` workflow works out the version from the type in its title: `feat` raises the second number, `fix` the third, and `!` after the type the first. The other types do not publish anything.

The workflow then runs the tests, builds the app with that version and creates the tag, the list of changes and a pre-release with the `.zip` file. The version is only stored in the tag. After trying it, the maintainer turns the pre-release into the final version.
