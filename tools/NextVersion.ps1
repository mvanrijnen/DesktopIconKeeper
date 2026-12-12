# Bepaalt het volgende versienummer yyyy.mm.dd.xxx en schrijft DesktopIconKeeper.VersionInfo.rc (VERSIONINFO),
# dat DesktopIconKeeper.Version.rc insluit. Draait bij elke build: build_DesktopIconKeeper.cmd roept het aan, en in
# de IDE/MSBuild tools\Version.targets (vóór de resource-compilatie).
#
# - yyyy.mm.dd = de builddatum; xxx = doorlopend buildnummer, wordt nooit teruggezet (ook niet per dag).
#   De teller staat in BuildNumber.json in de projectmap (git-ignored, per machine).
# - Windows-versievelden zijn 16 bits: het buildnummer mag tot 65535; de weergave is minstens 3 cijfers (007).

param([string]$ProjectDir = (Split-Path -Parent $PSScriptRoot))

$ErrorActionPreference = 'Stop'
$counterFile = Join-Path $ProjectDir 'BuildNumber.json'
$rcFile = Join-Path $ProjectDir 'DesktopIconKeeper.VersionInfo.rc'

$build = 1
if (Test-Path $counterFile) {
  $state = Get-Content $counterFile -Raw | ConvertFrom-Json
  $build = [int]$state.build + 1
}
if ($build -gt 65535) { throw "Buildnummer $build past niet meer in een Windows-versieveld (max. 65535)." }
@{ build = $build } | ConvertTo-Json | Set-Content -Path $counterFile -Encoding ASCII

$today = Get-Date
$version = '{0:yyyy}.{0:MM}.{0:dd}.{1:D3}' -f $today, $build
$numeric = '{0},{1},{2},{3}' -f $today.Year, $today.Month, $today.Day, $build

$rc = @"
// Gegenereerd door tools\NextVersion.ps1 bij elke build; niet handmatig wijzigen en niet in git.
1 VERSIONINFO
FILEVERSION $numeric
PRODUCTVERSION $numeric
FILEFLAGSMASK 0x3F
FILEFLAGS 0x0
FILEOS 0x40004
FILETYPE 0x1
FILESUBTYPE 0x0
{
  BLOCK "StringFileInfo"
  {
    BLOCK "041304E4"
    {
      VALUE "CompanyName", "mvanrijnen\0"
      VALUE "FileDescription", "DesktopIconKeeper - onthoudt bureaublad-indelingen per schermconfiguratie\0"
      VALUE "FileVersion", "$version\0"
      VALUE "InternalName", "DesktopIconKeeper\0"
      VALUE "LegalCopyright", "Copyright (c) $($today.Year) Maurits van Rijnen, MIT-licentie\0"
      VALUE "OriginalFilename", "DesktopIconKeeper.exe\0"
      VALUE "ProductName", "DesktopIconKeeper\0"
      VALUE "ProductVersion", "$version\0"
    }
  }
  BLOCK "VarFileInfo"
  {
    VALUE "Translation", 0x0413, 1252
  }
}
"@
Set-Content -Path $rcFile -Value $rc -Encoding ASCII
"DesktopIconKeeper versie $version"
