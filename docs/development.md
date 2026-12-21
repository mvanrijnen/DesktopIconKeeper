# Development

Delphi 13 (RAD Studio 37.0), VCL, Win64 only, no third-party components. The forms are code only
(`CreateNew`, no `.dfm`), so the project builds without the IDE.

## Building

```cmd
build_DesktopIconKeeper.cmd                  :: Debug
build_DesktopIconKeeper.cmd Release
```

64-bit only: the `.dproj` only knows Win64 and `.Build\build.cmd` refuses other platforms.
`.Build\build.cmd` reads `D:\Data\build_d13.ini`. The `.dcu` files go to
`$(DCUFolder)\<Version>\DesktopIconKeeper\Win64\<Config>` outside the repo, the exe to
`.Output\Win64\<Config>`. MSBuild and the IDE work too:

```cmd
msbuild DesktopIconKeeper.dproj /p:Config=Release /p:Platform=Win64 /p:ProductVersion=37.0 /p:DCUFolder=D:\Data\Delphi\DCU
```

Shared code comes from [mvrCommon](https://github.com/mvanrijnen/mvrCommon), a git submodule at
`3thParty\mvrCommon` on its `stable` branch; its `src\core`, `src\win` and `src\ui` are on the unit search path.
Clone with `git clone --recurse-submodules` (or run `git submodule update --init` after a plain clone).

## Tests

```cmd
tools\run-tests.cmd
```

Builds `tests\DesktopIconKeeperTests.dpr` (DUnitX console runner, Win64, DUnitX ships with RAD Studio) and runs it;
it fails on a compiler warning or hint in our own units or on a failed test. The tests cover the parts that need no
Explorer and no VCL, such as `IconKeeper.Core.LayoutScaling`.

The manifest (PerMonitorV2 DPI, common controls v6, `asInvoker`) and the version info are in
`DesktopIconKeeper.Version.rc`, which `brcc32` compiles.

## Language

The source texts are Dutch `resourcestring`s; every use goes through `_()` (`mvr.Core.Lang` from mvrCommon),
e.g. `Format(_(rsText), [...])`. English comes from `lang\en.po` (gettext: Dutch msgid, English msgstr),
embedded as `RCDATA LANG_EN`; the texts of the mvrCommon units come from `3thParty\mvrCommon\lang\en.po`,
embedded as `RCDATA MVR_LANG_EN`. After adding or changing a resourcestring:

```cmd
python 3thParty\mvrCommon\tools\i18n.py update     :: adds new texts to lang\en.po, drops texts that are gone
python 3thParty\mvrCommon\tools\i18n.py check      :: fails when a text has no English translation
```

## Theme

`mvr.UI.Theme` (mvrCommon) switches between the VCL styles *Windows11 Modern Light* and *Windows11 Modern
Dark* (`3thParty\mvrCommon\styles\*.vsf`, embedded as `VCLSTYLE` resources). `TStyleManager.TrySetStyle` recreates every window;
the hidden tray form registers for session notifications again in `CreateWnd`.

## Version

Every build gets `YYYY.MM.DD.XXX`: the build date and a continuous build number that is never reset.
`3thParty\mvrCommon\tools\NextVersion.ps1` raises the counter in `BuildNumber.json` (git-ignored, per machine)
and writes `DesktopIconKeeper.VersionInfo.rc` (git-ignored), which `DesktopIconKeeper.Version.rc` includes. Its
settings (name, description, copyright, language, continuous counter) are in `version.config.json`.
`build_DesktopIconKeeper.cmd` calls the script; in the IDE or MSBuild `3thParty\mvrCommon\tools\Version.targets`
does it before the resource compilation.

## Release

```powershell
tools\make-release.ps1              # Release build + zip, setup.exe, msi and version.json in .Output\Win64\Release\dist
tools\make-release.ps1 -Publish     # the same, then a GitHub release v<version> with the files
```

`make-release.ps1` uses the shared release helpers in `3thParty\mvrCommon\tools\Release.psm1` (version, MSI
version, `version.json`, `SHA256SUMS.txt`, the resolved issues of the release notes).

`version.json` is the file the update check downloads first (`mvr.Win.UpdateCheck`); every
release must have it, otherwise the app falls back to the GitHub API and the check is not counted.
Its download count is the number of update checks. `.github/workflows/stats.yml` writes the counters of
`version.json`, the zip, the setup.exe and the msi once a day to `downloads.csv` on the orphan branch
`stats` (totals over all releases plus the increase of that day).

When testing a build, the update check runs a minute after the start and counts as a real check. To
avoid that, start it with `checkForUpdates` set to `false` in `settings.json`.

Every feature or bug gets an issue. Under **Resolved issues** the release notes list every issue that
was closed as completed since the previous release. So close an issue as completed (or with
`Fixes #n` in the commit message) as soon as it is in `main`, and before the release.

Everything on GitHub (README, docs, issues, commit messages, release notes) is in English.

Requirements:

- Inno Setup 6: `winget install JRSoftware.InnoSetup`
- WiX 5: `dotnet tool install --global wix --version 5.0.2`, then
  `wix extension add -g WixToolset.UI.wixext/5.0.2` and `wix extension add -g WixToolset.Util.wixext/5.0.2`.
  Stay on WiX 5: WiX 6+ needs a separate license (OSMF EULA).
- Signing (optional): a code-signing certificate in the Windows certificate store, used by
  `3thParty\mvrCommon\tools\sign-certumcloud.ps1` (signtool from the Windows SDK). Its SHA-1 thumbprint comes
  from `MVR_SIGN_THUMBPRINT` or `%APPDATA%\mvrCommon\signing.json` (`{"thumbprint": "..."}`), never from git.
  For the Certum cloud certificate, SimplySign Desktop must be running and logged in. Then the exe, the setup.exe
  with its uninstaller and the MSI are signed (Authenticode), and the release notes say so when all three are
  valid; without a certificate nothing is signed and the release works as before.
- For `-Publish`: the GitHub CLI (`gh`), signed in. Commit and push first, because the tag goes on the
  latest commit of `main`.

| File | Source |
|---|---|
| `installer\DesktopIconKeeper.iss` | setup.exe (Inno Setup), per user by default |
| `installer\DesktopIconKeeper.wxs` | MSI (WiX 5), per machine |

Never change the `AppId` (Inno) or the `UpgradeCode` (MSI): they tie upgrades together. The two
installers detect each other and refuse to install while the other one is installed.

## Units

The folder follows the unit name: `src\core` (`IconKeeper.Core.*`), `src\data` (`IconKeeper.Data.*`)
and `src\ui` (`IconKeeper.UI.*`).

| Unit | Role |
|---|---|
| `IconKeeper.Core.DesktopShell` | shell/desktop access: read and place icons, folder flags |
| `IconKeeper.Core.DisplayConfig` | configuration key and description; matching and converting shifted displays |
| `IconKeeper.Core.Engine` | detection engine (state machine) |
| `IconKeeper.Core.LayoutScaling` | converts a layout to a configuration with other display sizes (new configurations) |
| `IconKeeper.Data.Layouts` | `layouts.json` |
| `IconKeeper.Data.Settings` | `settings.json` |
| `IconKeeper.UI.SettingsForm` | settings window |
| `IconKeeper.UI.TrayForm` | hidden main form: tray icon, menu, system messages |

From mvrCommon (`3thParty\mvrCommon\docs\units.md`):

| Unit | Role |
|---|---|
| `mvr.Core.Lang` | UI language: `_()`, the embedded English catalogues |
| `mvr.Core.CallbackGuard` | lets a background thread deliver its result only while the tray form lives |
| `mvr.Core.Files` | data folder (`TAppPaths`) and atomic writes (`TAtomicFile`) |
| `mvr.Core.Log` | text log with rotation (1 MB, one backup) |
| `mvr.Core.UpdateCheck`, `mvr.Win.UpdateCheck`, `mvr.Win.Http` | update check against the GitHub releases (WinHTTP, `delayed` imports) |
| `mvr.Core.Version` | version of the exe, version compare |
| `mvr.UI.Theme` | light/dark theme (VCL styles) |
| `mvr.Win.Autostart` | start with Windows: `HKCU\...\CurrentVersion\Run`, value `DesktopIconKeeper` |
| `mvr.Win.Shell` | opens the release page (https only) and the log |
| `mvr.Win.SingleInstance` | one instance per user session (mutex `Local\DesktopIconKeeper.SingleInstance`) |
| `mvr.Win.DllSearch` | first unit of the dpr: DLLs loaded by name only come from System32 |

Explorer calls are cross-process COM in an STA: messages are pumped during such a call. The engine
therefore guards against re-entry (`FIsBusy`) and defers display changes (`FIsChangePending`). Keep
that intact when changing the engine.
