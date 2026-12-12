# Installation

Download the latest version from the [releases page](https://github.com/mvanrijnen/DesktopIconKeeper/releases).
There are three variants; they contain the same `DesktopIconKeeper.exe`. Requires Windows 10 or 11, 64-bit.

| File | For whom |
|---|---|
| `DesktopIconKeeper-<version>-setup.exe` | **Recommended.** By default installs for you only, without administrator rights, in `%LOCALAPPDATA%\Programs\DesktopIconKeeper`. The first page also offers an install for all users (Program Files). Optionally turns on **Starten met Windows** (start with Windows). |
| `DesktopIconKeeper-<version>-win64.msi` | For all users in `Program Files\DesktopIconKeeper`, also for deployment with Intune, GPO or SCCM. Each user turns on **Starten met Windows** in the tray menu. |
| `DesktopIconKeeper-<version>-win64-portable.zip` | No installation: unzip anywhere and run `DesktopIconKeeper.exe`. |

Pick one of the two installers. Neither installs while the other one is installed; uninstall that one
first through **Settings > Apps**.

## Silent install

```cmd
DesktopIconKeeper-<version>-setup.exe /VERYSILENT /CURRENTUSER
DesktopIconKeeper-<version>-setup.exe /VERYSILENT /ALLUSERS
DesktopIconKeeper-<version>-setup.exe /VERYSILENT /TASKS="autostart"
msiexec /i DesktopIconKeeper-<version>-win64.msi /qn
```

## Updating

Install the new version over the old one, with the same type of installer. A running DesktopIconKeeper
is closed during the update. Your saved layouts and settings stay.
Portable version: exit the tool (tray menu > **Afsluiten**) and replace the exe.

## Uninstalling

Through **Settings > Apps**. The setup.exe version also removes the **Starten met Windows** value of
the current user. The folder `%APPDATA%\DesktopIconKeeper` with your layouts stays.

## Version numbers

Versions are `YYYY.MM.DD.XXX`: the build date and a continuous build number that never goes back to
zero, for example `2026.12.12.002`. The MSI only has three fields and uses `YY.MM.XXX` (for example
`26.12.2`); because XXX always rises, every new version is higher for the MSI too.

## Do not run as administrator

Do not start the tool "as administrator". An elevated process does not receive the `TaskbarCreated`
message after Explorer restarts, and then the tray icon does not come back.
