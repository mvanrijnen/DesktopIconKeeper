# CLAUDE.md

DesktopIconKeeper: a Delphi 13 VCL tray app (Win64) that saves desktop icon positions per display
configuration and restores them when that configuration returns. The house rules in `W:\CLAUDE.md` apply.

- Win64 only (no Win32 platform in the dproj; `build.cmd` refuses other platforms).
- Build: `build_DesktopIconKeeper.cmd [Debug|Release]` (default Debug).
  MSBuild on `DesktopIconKeeper.dproj` works too (pass `/p:ProductVersion=37.0 /p:DCUFolder=...`).
- Sources in `src\core`, `src\data` and `src\ui` (unit name follows the folder:
  `IconKeeper.Core.*`, `.Data.*`, `.UI.*`); see the units table in `docs\development.md`. The forms are code-only (`CreateNew`).
- Tests: `tools\run-tests.cmd` (DUnitX, `tests\`); add a test there for every change in code that needs no Explorer
  (such as `IconKeeper.Core.LayoutScaling`).
- The manifest and version info live in `DesktopIconKeeper.Version.rc` (`Manifest_File=None` in the dproj).
- Runtime data per user: `%APPDATA%\DesktopIconKeeper\` (`layouts.json`, `settings.json`, log).
- Explorer calls are cross-process COM in an STA: messages are pumped during those calls. The engine
  therefore guards re-entry (`FIsBusy`) and defers display changes (`FIsChangePending`). Keep that
  intact when changing the engine.
- Version `yyyy.mm.dd.xxx`, xxx a continuous build number that is never reset: `3thParty\mvrCommon\tools\NextVersion.ps1` (settings in `version.config.json`, counter in
  git-ignored `BuildNumber.json`) writes the git-ignored `DesktopIconKeeper.VersionInfo.rc`, included by
  `DesktopIconKeeper.Version.rc`. The build cmd calls it; the IDE/MSBuild through `3thParty\mvrCommon\tools\Version.targets`.
- Update check (`mvr.Win.UpdateCheck` from mvrCommon, menu + daily timer in the tray form): every release must carry
  `version.json` (written and uploaded by `make-release.ps1`); its download count is the number of update checks
  (`.github/workflows/stats.yml` → `downloads.csv` on the orphan branch `stats`). When test-running a build, set
  `checkForUpdates` to false in settings.json, or the check a minute after start counts as a real user.
- Release: `tools\make-release.ps1 [-Publish]` builds Release and makes the portable zip, the setup.exe
  (`installer\*.iss`, Inno Setup 6) and the MSI (`installer\*.wxs`, WiX 5, not 6+). Never change the Inno `AppId` or
  the MSI `UpgradeCode`. With a certificate configured (`3thParty\mvrCommon\tools\sign-certumcloud.ps1 -IsConfigured`
  gives `yes`; SimplySign Desktop running and logged in) it signs the exe, the setup.exe (with its uninstaller) and the
  MSI (Authenticode); without one it signs nothing. GitHub: mvanrijnen/DesktopIconKeeper (MIT, issues and discussions on).
- Everything on GitHub is **English**: README, `docs\*.md` (update the matching doc with every feature), issues,
  commit messages, release notes. The app UI is Dutch (source) + English: every resourcestring use goes through
  `_()` (`mvr.Core.Lang`), translations in `lang\en.po`; run `python 3thParty\mvrCommon\tools\i18n.py update` and `check` after
  changing texts. Theme (system/light/dark) via VCL styles in `3thParty\mvrCommon\styles\` (`mvr.UI.Theme`). Every change gets an issue, closed from the
  commit (`Fixes #n`); commits I write are authored `Claude <noreply@anthropic.com>` with the user as co-author.

## mvrCommon (shared code)

<!-- mvrCommon:begin (maintained by 3thParty\mvrCommon\tools\setup-consumer.ps1) -->
- Shared units, tools and rules come from **mvrCommon** (https://github.com/mvanrijnen/mvrCommon), a git submodule
  at `3thParty\mvrCommon` that tracks branch `stable`. Clone with `git clone --recurse-submodules`, or run
  `git submodule update --init` after a plain clone.
- Before writing a helper (log, atomic file write, version compare, update check, crypto, HTTPS GET, autostart,
  theme, worker thread, console host, URL checks, login throttle), look in `3thParty\mvrCommon\docs\units.md`
  and use the shared unit. Unit search path: `3thParty\mvrCommon\src\core` (cross-platform), `...\src\win`
  (Windows), `...\src\ui` (VCL).
- Changes to shared code are made in mvrCommon itself (its `CLAUDE.md` has the rules), never in a local copy.
  The `/mvrcommon` skill (`.claude\skills\mvrcommon`) has the steps for status, update and changes.
- **When to add something to mvrCommon:** when a second project needs it, or the same code already exists in two
  projects; and always for a fix in code that is general by nature. Keep it in the project when it carries app
  knowledge (names, schemas, settings, paths) or is tied to a third-party library that a project vendors itself
  (MARS, Indy, mORMot). In doubt: keep it local and add a candidate line under "Not (yet) shared" in
  mvrCommon's `docs\units.md`.
- Commit only submodule pointers that are on mvrCommon's `stable` branch, each in its own commit.
- UI texts of mvrCommon units: the .rc embeds `3thParty\mvrCommon\lang\en.po` as `MVR_LANG_EN RCDATA` next to the
  project's own `LANG_EN` (only when the project uses `mvr.Core.Lang`).
<!-- mvrCommon:end -->
