# Contributing to backSweep

Contributions are welcome, in English or Spanish. / Se aceptan contribuciones, en inglés o en castellano.

## Problems and ideas

Problems, security ones included, and ideas are discussed in the public [issues](https://github.com/dsancalm/backSweep/issues). For a problem, add the version of macOS, the output of `mo --version` and what was on screen. Leave out names, paths or anything else that is private.

## Changes

1. For anything bigger than a small fix, open an issue first, so nobody works on something that does not fit.
2. Create a branch from `main` and make one change per pull request.
3. Run the checks in [Building backSweep](../docs/building.md). A change in the logic comes with a test that fails without it.
4. Open the pull request with a title such as `fix: keep the cursor in place`. The type (`feat`, `fix`, `docs`, `refactor`, `test`, `ci` or `chore`) decides [the next version](../docs/building.md#publishing-a-version).

Some rules keep the app safe:

* `mo clean` and `mo optimize` are never started without a window and a confirmation.
* The app does not ask for the password by itself and does not store it.
* During development only the commands with `--dry-run` are run.
* No external dependencies.
* Every text of the interface is in English and Spanish.
* The name and the icon do not use the Mole brand.

Contributions are published under the [GPL-3.0](../LICENSE) license of the project. Everyone who takes part follows the [code of conduct](CODE_OF_CONDUCT.md).
