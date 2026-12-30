<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark) and (prefers-reduced-motion: reduce)" srcset=".github/assets/banner-dark-static.svg">
    <source media="(prefers-reduced-motion: reduce)" srcset=".github/assets/banner-light-static.svg">
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/banner-dark.svg">
    <img src=".github/assets/banner-light.svg" alt="backSweep: a broom sweeps under the name of the app" width="720">
  </picture>
</p>

# backSweep

[Leer en castellano](README.es.md)

backSweep is a menu bar app for macOS that runs [Mole](https://github.com/tw93/mole) with one click.

[![CI](https://github.com/dsancalm/backSweep/actions/workflows/ci.yml/badge.svg)](https://github.com/dsancalm/backSweep/actions/workflows/ci.yml)
[![License](https://img.shields.io/github/license/dsancalm/backSweep)](LICENSE)

backSweep is an independent project. It is not an official app of Mole and has no relation with its authors. Mole is a command line tool by [tw93](https://github.com/tw93) that cleans and maintains a Mac, and backSweep calls the copy that is already installed.

## Features

Mole is used from the terminal. backSweep is for people who want the same result from the menu bar, without typing commands.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/preview-dark.png">
    <img src=".github/assets/preview-light.png" alt="Cleanup preview: a ring chart with the space that can be cleaned in each category" width="456">
  </picture>
</p>

* **Cleanup preview** and **Optimization preview**: run `mo clean --dry-run` and `mo optimize --dry-run` in the background. They change nothing. The menu and the icon show whether they are running, have finished or have failed.
* **Chart of what can be cleaned**: as a ring or as bars, grouped by category or by folder, and with a smallest size to leave out the small parts.
* **Clean** and **Optimize**: run `mo clean` and `mo optimize` in a bubble under the icon. The whole process is on screen, the password is typed there, and at the end there is a button to exit.
* **Always with confirmation**: `mo clean` deletes without asking, so backSweep asks before it starts. It never starts in the background.
* **No password stored**: what is typed goes straight to macOS.
* **English and Spanish**, light and dark mode.

## Requirements

* macOS 13 or later, on a Mac with Apple silicon (M1 or later). Intel is not supported. The automatic tests run on macOS 15 and 26.
* Mole, installed with [Homebrew](https://brew.sh). If backSweep does not find it, it offers this command to copy:

```sh
brew install mole
```

backSweep looks for `mo` in `/opt/homebrew/bin`, where Homebrew leaves it, and in `/usr/local/bin`, the folder of Mole's own installer.

## Installation

1. Download the `.zip` file of the latest version from [Releases](https://github.com/dsancalm/backSweep/releases) and open it.
2. Move `backSweep.app` to the Applications folder and open it. macOS shows a warning, because the app is not notarized by Apple.
3. Open System Settings, go to Privacy & Security, scroll down and click **Open Anyway**. Apple describes this step in [Safely open apps on your Mac](https://support.apple.com/en-us/102445).

The broom then appears in the menu bar. There is no icon in the Dock.

Mole can only read some folders, such as the Trash, if the app that runs it has Full Disk Access. While Mole works, macOS may also ask whether backSweep can control Finder or System Events, because Mole consults them. To include the protected folders, add backSweep in System Settings, Privacy & Security, Full Disk Access.

## Usage

For a first cleanup, the usual steps are:

1. Click the broom and choose **Cleanup preview**.
2. Check in the chart how much can be cleaned and where. **Full output** shows every line that Mole printed.
3. Click **Clean…** and then **Clean now**. From this point Mole deletes files, and it empties the Trash too.
4. If Mole asks about the system caches, choose **Continue with password** or **Skip system caches**.
5. When it finishes, click **Exit**.

To protect a cache or the Trash, run `mo clean --whitelist` in the terminal. backSweep respects that list, because it is Mole that reads it.

## Documentation

The [documentation](docs/README.md) explains how the app works inside and how to build it.

## Help

Problems and ideas go to the [issues](https://github.com/dsancalm/backSweep/issues). If the problem is in what Mole deletes or measures, it is better to report it to [Mole](https://github.com/tw93/mole/issues).

## Contributing

Contributions are welcome. The steps are in [CONTRIBUTING.md](.github/CONTRIBUTING.md).

## License

backSweep is free software under the [GPL-3.0](LICENSE) license. The material by other authors is listed in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). "Mole" is a trademark of the Mole project.
