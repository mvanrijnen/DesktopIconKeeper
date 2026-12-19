# DesktopIconKeeper

[![Made with Delphi](https://img.shields.io/badge/Made%20with-Delphi-EE1F35?logo=delphi&logoColor=white)](https://www.embarcadero.com/products/delphi)
[![Built with Claude Code](https://img.shields.io/badge/Built%20with-Claude%20Code-D97757?logo=claude&logoColor=white)](https://claude.com/claude-code)
[![Platform: Windows](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011%20x64-0078D6?logo=windows&logoColor=white)](docs/installation.md)
[![Release](https://img.shields.io/github/v/release/mvanrijnen/DesktopIconKeeper)](https://github.com/mvanrijnen/DesktopIconKeeper/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

**Your desktop icons stay where you put them.** Also after an RDP session with a different
resolution, docking or undocking a laptop, an extra monitor or a DPI change.

Windows shuffles desktop icons as soon as the display configuration changes, and does not put them
back when the old configuration returns. DesktopIconKeeper is a small tray application that remembers
the position of every icon per display configuration and restores them automatically as soon as that
configuration returns.

## What it does

- **Remembers per display configuration** (which monitors, their resolution, position, DPI and which
  one is the main display) where every icon is, and keeps that up to date while you move icons.
- **Restores automatically** as soon as a known configuration returns, checks the result and tries
  again if needed. A display that was only shifted a little (within an adjustable margin) counts as
  the same configuration; its icons move along.
- **Handles new resolutions:** for a configuration it has not seen yet (a new Remote Desktop window
  size, another resolution), it converts the layout of the most similar one instead of leaving
  Explorer's icons-in-a-row.
- **Never saves an intermediate state:** nothing is saved during a change or while the session is
  locked or disconnected.
- **By hand** through the tray menu: save, restore, restore or delete a saved layout, or turn watching
  off for a while.
- **English or Dutch, light or dark:** follows the Windows language and app mode, or pick one in the
  settings.
- **Tells you about new versions:** checks GitHub once a day and shows a notification when a newer
  release exists. Nothing is downloaded or installed automatically, and the check can be turned off
  ([details](docs/how-it-works.md#update-check)).
- **Lightweight:** one exe, no .NET or other runtimes, no administrator rights needed. Data is stored
  as readable JSON in `%APPDATA%\DesktopIconKeeper`.

## Installation

[![Setup (.exe)](https://img.shields.io/github/v/release/mvanrijnen/DesktopIconKeeper?label=Setup%20(.exe)&logo=windows&color=0078D6)](https://github.com/mvanrijnen/DesktopIconKeeper/releases/latest)
[![Setup (.msi)](https://img.shields.io/github/v/release/mvanrijnen/DesktopIconKeeper?label=Setup%20(.msi)&logo=windows&color=5C2D91)](https://github.com/mvanrijnen/DesktopIconKeeper/releases/latest)
[![Portable (.zip)](https://img.shields.io/github/v/release/mvanrijnen/DesktopIconKeeper?label=Portable%20(.zip)&logo=files&color=2E7D32)](https://github.com/mvanrijnen/DesktopIconKeeper/releases/latest)

Download the latest version from the [releases page](https://github.com/mvanrijnen/DesktopIconKeeper/releases):

| File | When |
|---|---|
| `DesktopIconKeeper-<version>-setup.exe` | **Recommended.** Installs for you (or for all users) and optionally turns on "start with Windows". |
| `DesktopIconKeeper-<version>-win64.msi` | For all users, also for deployment with Intune or GPO. |
| `DesktopIconKeeper-<version>-win64-portable.zip` | No installation: unzip and run. |

More, such as silent installs and updating: [docs/installation.md](docs/installation.md).

## Getting started

1. Start DesktopIconKeeper. An icon appears in the notification area (next to the clock).
2. Right-click it and turn on **Start with Windows**; the setup.exe already does that for you.
3. Arrange your icons the way you want them. The tool saves the layout within a few seconds.
4. Do the same in every other configuration you use (for example over RDP or docked).

From then on it puts the icons back by itself on every change.

## Documentation

| Topic | |
|---|---|
| [Installation](docs/installation.md) | the three variants, silent install, updating, uninstalling, version numbers |
| [Usage](docs/usage.md) | the tray menu and the settings |
| [How it works](docs/how-it-works.md) | detection, saving and restoring, shifted displays; the files in `%APPDATA%` |
| [Known limitations](docs/limitations.md) | auto arrange, grid, DPI, Explorer restart and more |
| [Development](docs/development.md) | building, version numbers, making a release, units |

## Feedback

Found a bug or have an idea? Open an [issue](https://github.com/mvanrijnen/DesktopIconKeeper/issues)
(for a bug, turn on **Keep a log file** in the settings and attach the log), or
start a [discussion](https://github.com/mvanrijnen/DesktopIconKeeper/discussions).

## License

[MIT](LICENSE) © 2026 Maurits van Rijnen
