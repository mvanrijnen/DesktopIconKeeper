# Bouwt de Release-exe en maakt de drie release-bestanden in .Output\Win64\Release\dist:
#   DesktopIconKeeper-<versie>-win64-portable.zip   exe + LICENSE, uitpakken en starten
#   DesktopIconKeeper-<versie>-setup.exe            Inno Setup (installer\DesktopIconKeeper.iss): alleen ik of alle gebruikers
#   DesktopIconKeeper-<versie>-win64.msi            WiX 5 (installer\DesktopIconKeeper.wxs): per machine, ook voor Intune/GPO
#   version.json                                    klein bestand dat de versiecontrole van de app eerst downloadt
#                                                   (IconKeeper.Core.UpdateCheck); GitHub telt de downloads ervan,
#                                                   dus dat is het aantal versiecontroles. Niet in SHA256SUMS.txt.
# De versie (yyyy.mm.dd.xxx) komt uit de versie-info van de exe; elke build hoogt xxx op (tools\NextVersion.ps1).
# Benodigd: Inno Setup 6 (winget install JRSoftware.InnoSetup) en WiX 5 (dotnet tool install --global wix --version 5.0.2,
# daarna wix extension add -g WixToolset.UI.wixext/5.0.2 en WixToolset.Util.wixext/5.0.2). WiX 6+ vraagt een aparte
# licentie (OSMF EULA): blijf op 5.
# Met -Publish maakt het daarna een GitHub-release (tag v<versie>) met de drie bestanden (gh CLI, ingelogd).
# Alles op GitHub is Engels: de release-notes hieronder en -Notes ook.
# Schrijft de SHA-256 van elk bestand, ook in SHA256SUMS.txt.
param(
  [switch]$NoBuild,
  [switch]$Publish,
  [string]$Notes = ''
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$release = Join-Path $root '.Output\Win64\Release'
$dist = Join-Path $release 'dist'
$exe = Join-Path $release 'DesktopIconKeeper.exe'

if (-not $NoBuild) {
  & cmd /c "`"$root\build_DesktopIconKeeper.cmd`" Release"
  if ($LASTEXITCODE -ne 0) { throw "Build mislukt ($LASTEXITCODE)" }
}
if (-not (Test-Path $exe)) { throw "Geen Release-build gevonden: $exe" }
$version = (Get-Item $exe).VersionInfo.FileVersion
if ($version -notmatch '^(\d{4})\.(\d{2})\.(\d{2})\.(\d{3,5})$') { throw "Onverwachte versie: $version" }
# MSI: major <= 255, minor <= 255, build <= 65535; xxx loopt door, dus yy.mm.xxx stijgt altijd.
$msiVersion = '{0}.{1}.{2}' -f ([int]$Matches[1] - 2000), [int]$Matches[2], [int]$Matches[4]

function Find-Tool([string]$name, [string[]]$candidates) {
  foreach ($c in $candidates) { if ($c -and (Test-Path $c)) { return $c } }
  $cmd = Get-Command $name -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  throw "$name niet gevonden (zie de kop van dit script)"
}
$iscc = Find-Tool 'ISCC.exe' @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe")
$wix = Find-Tool 'wix.exe' @("$env:USERPROFILE\.dotnet\tools\wix.exe")
$wixVersion = (& $wix --version)
if ($wixVersion -notmatch '^5\.') { throw "WiX 5 verwacht, gevonden: $wixVersion (WiX 6+ vraagt de OSMF EULA)" }

Remove-Item $dist -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $dist | Out-Null
$stage = Join-Path ([IO.Path]::GetTempPath()) "iconkeeper-release-$version"
Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item $exe $stage
Copy-Item (Join-Path $root 'LICENSE') $stage

# 1. Portable zip.
$zip = Join-Path $dist "DesktopIconKeeper-$version-win64-portable.zip"
Compress-Archive -Path (Join-Path $stage 'DesktopIconKeeper.exe'), (Join-Path $stage 'LICENSE') -DestinationPath $zip -CompressionLevel Optimal

# 2. setup.exe.
& $iscc /Q "/DAppVersion=$version" "/DStageDir=$stage" "/DOutputDir=$dist" (Join-Path $root 'installer\DesktopIconKeeper.iss')
if ($LASTEXITCODE -ne 0) { throw "ISCC mislukt ($LASTEXITCODE)" }
$setup = Join-Path $dist "DesktopIconKeeper-$version-setup.exe"

# 3. MSI, met de licentiepagina als RTF uit LICENSE.
$rtf = Join-Path $stage 'License.rtf'
$body = (Get-Content -Raw (Join-Path $root 'LICENSE')).Replace('\', '\\').Replace('{', '\{').Replace('}', '\}') -replace "`r?`n", "\par`r`n"
[IO.File]::WriteAllText($rtf, "{\rtf1\ansi\deff0{\fonttbl{\f0 Segoe UI;}}\fs18`r`n$body}", [Text.Encoding]::ASCII)
$msi = Join-Path $dist "DesktopIconKeeper-$version-win64.msi"
& $wix build -arch x64 -ext WixToolset.UI.wixext -ext WixToolset.Util.wixext -d "ProductVersion=$msiVersion" -d "FullVersion=$version" -d "StageDir=$stage" -d "LicenseRtf=$rtf" -o $msi (Join-Path $root 'installer\DesktopIconKeeper.wxs')
if ($LASTEXITCODE -ne 0) { throw "wix build mislukt ($LASTEXITCODE)" }
Remove-Item ([IO.Path]::ChangeExtension($msi, '.wixpdb')) -Force -ErrorAction SilentlyContinue
Remove-Item $stage -Recurse -Force

$files = @($zip, $setup, $msi)
$sums = $files | ForEach-Object { '{0}  {1}' -f (Get-FileHash -Algorithm SHA256 $_).Hash.ToLower(), (Split-Path -Leaf $_) }
$sumsFile = Join-Path $dist 'SHA256SUMS.txt'
[IO.File]::WriteAllLines($sumsFile, [string[]]$sums)

# 4. version.json: dezelfde velden als het antwoord van de GitHub-API, zodat de app beide hetzelfde leest.
$tag = "v$version"
$versionJson = Join-Path $dist 'version.json'
$json = '{"tag_name":"' + $tag + '","html_url":"https://github.com/mvanrijnen/DesktopIconKeeper/releases/tag/' + $tag + '"}'
[IO.File]::WriteAllText($versionJson, $json, (New-Object Text.UTF8Encoding($false)))

Write-Output "Versie:  $version (MSI $msiVersion)"
Write-Output "Bestand: $versionJson"
$files | ForEach-Object { Write-Output "Bestand: $_" }
$sums | ForEach-Object { Write-Output "SHA-256: $_" }

if ($Publish) {
  # Resolved issues: alle als afgerond gesloten issues die nog in geen enkele eerdere release-notes staan (#n).
  # Op nummer en niet op datum: een release kan later bijgewerkt zijn met issues die na zijn publicatie zijn gesloten.
  $listed = @{}
  $bodies = (& gh release list --repo mvanrijnen/DesktopIconKeeper --limit 200 --exclude-drafts --json tagName --jq '.[].tagName') |
    ForEach-Object { & gh release view $_ --repo mvanrijnen/DesktopIconKeeper --json body --jq '.body' }
  foreach ($match in [regex]::Matches(($bodies -join "`n"), '(?m)^- #(\d+) ')) { $listed[[int]$match.Groups[1].Value] = $true }
  $issues = (& gh issue list --repo mvanrijnen/DesktopIconKeeper --state closed --limit 500 --search 'reason:completed' --json number,title) | ConvertFrom-Json
  if ($LASTEXITCODE -ne 0) { throw "gh issue list mislukt ($LASTEXITCODE)" }
  $issues = @($issues | Where-Object { -not $listed.ContainsKey([int]$_.number) })
  $fixed = ''
  if ($issues) {
    $fixed = "## Resolved issues`n`n" + (($issues | Sort-Object number | ForEach-Object { "- #$($_.number) $($_.title)" }) -join "`n") + "`n"
  }
  $text = @"
$Notes

$fixed

## Downloads

| File | What |
|---|---|
| ``DesktopIconKeeper-$version-setup.exe`` | Installer. By default for you only (no administrator rights), or for all users. |
| ``DesktopIconKeeper-$version-win64.msi`` | MSI for all users (Program Files), also for deployment with Intune or GPO: ``msiexec /i <msi> /qn``. |
| ``DesktopIconKeeper-$version-win64-portable.zip`` | Portable: unzip and run ``DesktopIconKeeper.exe``. |

Windows 10/11, 64-bit. Pick one of the two installers; neither installs while the other one is installed.

## SHA-256

``````
$($sums -join "`n")
``````
"@
  $notesFile = Join-Path $dist 'release-notes.md'
  [IO.File]::WriteAllText($notesFile, $text.Trim(), (New-Object Text.UTF8Encoding($false)))
  & gh release create $tag $zip $setup $msi $sumsFile $versionJson --repo mvanrijnen/DesktopIconKeeper --title "DesktopIconKeeper $version" --notes-file $notesFile
  if ($LASTEXITCODE -ne 0) { throw "gh release create mislukt ($LASTEXITCODE)" }
}
