# Third-party notices

## Dependencies

backSweep has no dependencies, direct or transitive, so the app contains no code by other authors. CI checks it on every change with this command, which has to show an empty list:

`swift package show-dependencies --format json`

## Other material

This material is in the repository. It is not part of the app.

| Material | Where | License | Copyright |
| --- | --- | --- | --- |
| [Bricolage Grotesque](https://github.com/ateliertriay/bricolage) 1.001, letters of the name converted to outlines | `.github/assets/banner-*.svg` | OFL-1.1 | Copyright 2022 The Bricolage Grotesque Project Authors |
| Text printed by [Mole](https://github.com/tw93/mole) 1.77.0, used as test data | `Tests/BackSweepCoreTests/Fixtures/` | GPL-3.0-only | tw93 and the contributors of Mole |

backSweep runs the copy of Mole installed on the Mac and does not include it. The symbols of the interface are the SF Symbols of macOS, which the app asks the system for.
