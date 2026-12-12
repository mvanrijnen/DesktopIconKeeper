# Ontwikkeling

Delphi 13 (RAD Studio 37.0), VCL, alleen Win64, geen componenten van derden. De formulieren zijn
alleen code (`CreateNew`, geen `.dfm`), zodat het project zonder IDE bouwt.

## Bouwen

```cmd
build_DesktopIconKeeper.cmd                  :: Debug
build_DesktopIconKeeper.cmd Release
```

Alleen 64-bit: de `.dproj` kent alleen Win64 en `.Build\build.cmd` weigert andere platforms.
`.Build\build.cmd` leest `D:\Data\build_d13.ini`. De `.dcu`'s gaan naar
`$(DCUFolder)\<Version>\DesktopIconKeeper\Win64\<Config>` buiten de repo, de exe naar
`.Output\Win64\<Config>`. MSBuild en de IDE werken ook:

```cmd
msbuild DesktopIconKeeper.dproj /p:Config=Release /p:Platform=Win64 /p:ProductVersion=37.0 /p:DCUFolder=D:\Data\Delphi\DCU
```

Het manifest (PerMonitorV2-DPI, common controls v6, `asInvoker`) en de versie-info zitten in
`DesktopIconKeeper.Version.rc`, dat `brcc32` compileert.

## Versie

Elke build krijgt `JJJJ.MM.DD.XXX`: de builddatum en een doorlopend buildnummer dat nooit wordt
teruggezet. `tools\NextVersion.ps1` hoogt de teller in `BuildNumber.json` op (git-ignored, per
machine) en schrijft `DesktopIconKeeper.VersionInfo.rc` (git-ignored), dat
`DesktopIconKeeper.Version.rc` insluit. `build_DesktopIconKeeper.cmd` roept het script aan, en in de
IDE of MSBuild doet `tools\Version.targets` dat vóór de resource-compilatie.

## Release

```powershell
tools\make-release.ps1              # Release-build + zip, setup.exe en msi in .Output\Win64\Release\dist
tools\make-release.ps1 -Publish     # idem, en daarna een GitHub-release v<versie> met de bestanden
```

Elke feature of fout krijgt een issue. De release-notes noemen onder **Opgeloste punten** vanzelf
alle issues die sinds de vorige release als afgerond (`completed`) zijn gesloten. Sluit een issue dus
met "Close as completed" zodra het in `main` staat, en vóór de release.

Benodigd:

- Inno Setup 6: `winget install JRSoftware.InnoSetup`
- WiX 5: `dotnet tool install --global wix --version 5.0.2`, daarna
  `wix extension add -g WixToolset.UI.wixext/5.0.2` en `wix extension add -g WixToolset.Util.wixext/5.0.2`.
  Blijf op WiX 5: WiX 6+ vraagt een aparte licentie (OSMF EULA).
- Voor `-Publish`: de GitHub CLI (`gh`), ingelogd. Commit en push eerst, want de tag komt op de laatste
  commit van `main`.

| Bestand | Bron |
|---|---|
| `installer\DesktopIconKeeper.iss` | setup.exe (Inno Setup), standaard per gebruiker |
| `installer\DesktopIconKeeper.wxs` | MSI (WiX 5), per machine |

Wijzig nooit de `AppId` (Inno) of de `UpgradeCode` (MSI): die verbinden upgrades. De twee installers
herkennen elkaar en weigeren te installeren als de andere al geïnstalleerd is.

## Units

De map volgt de unitnaam: `src\core` (`IconKeeper.Core.*`), `src\data` (`IconKeeper.Data.*`) en
`src\ui` (`IconKeeper.UI.*`).

| Unit | Rol |
|---|---|
| `IconKeeper.Core.Autostart` | `HKCU\...\CurrentVersion\Run` |
| `IconKeeper.Core.DesktopShell` | shell-/desktop-toegang: iconen lezen en zetten, folder-vlaggen |
| `IconKeeper.Core.DisplayConfig` | configuratiesleutel en omschrijving |
| `IconKeeper.Core.Engine` | detectie-engine (state machine) |
| `IconKeeper.Core.Log` | tekstlog met rotatie |
| `IconKeeper.Data.Files` | datamap en atomair schrijven |
| `IconKeeper.Data.Layouts` | `layouts.json` |
| `IconKeeper.Data.Settings` | `settings.json` |
| `IconKeeper.UI.SettingsForm` | instellingenvenster |
| `IconKeeper.UI.TrayForm` | verborgen hoofdformulier: tray-icoon, menu, systeemberichten |

Explorer-aanroepen zijn cross-process COM in een STA: tijdens zo'n aanroep worden berichten gepompt.
De engine bewaakt daarom herintreding (`FIsBusy`) en stelt schermwissels uit (`FIsChangePending`).
Houd dat intact bij wijzigingen aan de engine.
