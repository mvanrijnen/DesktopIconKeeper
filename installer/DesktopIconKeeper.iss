; Inno Setup-script voor DesktopIconKeeper (setup.exe). Gebouwd door tools\make-release.ps1, dat meegeeft:
;   /DAppVersion=<x.y.z> /DStageDir=<map met exe en LICENSE> /DOutputDir=<map>
; Standaard alleen voor de huidige gebruiker (geen beheerdersrechten, %LOCALAPPDATA%\Programs); de eerste pagina
; biedt ook "voor alle gebruikers" (Program Files). Een tray-app hoort bij een gebruiker: starten met Windows gaat
; via HKCU\...\Run, net als de menukeuze "Starten met Windows" in de app zelf.
; Gebruikersdata (%APPDATA%\DesktopIconKeeper) blijft bij installeren en verwijderen altijd staan.

#ifndef AppVersion
  #error AppVersion ontbreekt: bouw met tools\make-release.ps1
#endif

[Setup]
; AppId nooit wijzigen: die verbindt upgrades en de verwijder-ingang.
AppId={{C534FCD5-1CD8-4DCF-B1BF-BDE0A3AEA3CA}
AppName=DesktopIconKeeper
AppVersion={#AppVersion}
AppVerName=DesktopIconKeeper {#AppVersion}
AppPublisher=mvanrijnen
AppPublisherURL=https://github.com/mvanrijnen/DesktopIconKeeper
AppSupportURL=https://github.com/mvanrijnen/DesktopIconKeeper/issues
AppUpdatesURL=https://github.com/mvanrijnen/DesktopIconKeeper/releases
VersionInfoVersion={#AppVersion}
VersionInfoProductName=DesktopIconKeeper
VersionInfoDescription=DesktopIconKeeper setup
DefaultDirName={autopf}\DesktopIconKeeper
DefaultGroupName=DesktopIconKeeper
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
UninstallDisplayIcon={app}\DesktopIconKeeper.exe
UninstallDisplayName=DesktopIconKeeper
LicenseFile={#StageDir}\LICENSE
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
Compression=lzma2/max
SolidCompression=yes
OutputDir={#OutputDir}
OutputBaseFilename=DesktopIconKeeper-{#AppVersion}-setup
#ifdef SignToolName
SignTool={#SignToolName}
SignedUninstaller=yes
#endif

[Languages]
Name: "nl"; MessagesFile: "compiler:Languages\Dutch.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
nl.Autostart=Starten met Windows (aanbevolen: dan worden indelingen altijd bewaakt)
en.Autostart=Start with Windows (recommended: layouts are then always watched)
nl.MsiInstalled=DesktopIconKeeper is al geïnstalleerd met het MSI-pakket. Verwijder dat eerst (Instellingen > Apps), of gebruik voor updates de MSI.
en.MsiInstalled=DesktopIconKeeper is already installed with the MSI package. Uninstall that first (Settings > Apps), or keep using the MSI for updates.

[Tasks]
Name: "autostart"; Description: "{cm:Autostart}"
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#StageDir}\DesktopIconKeeper.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#StageDir}\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\DesktopIconKeeper"; Filename: "{app}\DesktopIconKeeper.exe"
Name: "{autodesktop}\DesktopIconKeeper"; Filename: "{app}\DesktopIconKeeper.exe"; Tasks: desktopicon

[Registry]
; Dezelfde waarde als de app zelf schrijft (mvr.Win.Autostart): naam DesktopIconKeeper, "<pad>" tussen quotes.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "DesktopIconKeeper"; ValueData: """{app}\DesktopIconKeeper.exe"""; Flags: uninsdeletevalue; Tasks: autostart

[Run]
Filename: "{app}\DesktopIconKeeper.exe"; Description: "{cm:LaunchProgram,DesktopIconKeeper}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; Een draaiende tray-app houdt de exe vast; zijn data is al atomair weggeschreven.
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM DesktopIconKeeper.exe"; Flags: runhidden; RunOnceId: "StopApp"

[Code]
// De MSI (installer\DesktopIconKeeper.wxs) installeert in Program Files; twee installers die dezelfde app beheren
// breken elkaars upgrades. Zijn UpgradeCode 7033819C-8FD5-4055-B61D-8A16777A55F2, zoals Windows Installer die opslaat:
const
  MsiUpgradeCodeKey = 'SOFTWARE\Classes\Installer\UpgradeCodes\C91833075DF855046BD1A86177A7552F';

function InitializeSetup: Boolean;
begin
  Result := not RegKeyExists(HKLM64, MsiUpgradeCodeKey);
  if not Result then
    SuppressibleMsgBox(CustomMessage('MsiInstalled'), mbError, MB_OK, IDOK);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  // De app kan zelf een Run-waarde hebben gezet; die wijst na het verwijderen nergens meer heen.
  if CurUninstallStep = usPostUninstall then
    RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', 'DesktopIconKeeper');
end;
