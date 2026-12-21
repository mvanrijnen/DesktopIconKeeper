# Bouwt de Release-exe en maakt de drie release-bestanden in .Output\Win64\Release\dist:
#   DesktopIconKeeper-<versie>-win64-portable.zip   exe + LICENSE, uitpakken en starten
#   DesktopIconKeeper-<versie>-setup.exe            Inno Setup (installer\DesktopIconKeeper.iss): alleen ik of alle gebruikers
#   DesktopIconKeeper-<versie>-win64.msi            WiX 5 (installer\DesktopIconKeeper.wxs): per machine, ook voor Intune/GPO
#   version.json                                    klein bestand dat de versiecontrole van de app eerst downloadt
#                                                   (mvr.Win.UpdateCheck); GitHub telt de downloads ervan,
#                                                   dus dat is het aantal versiecontroles. Niet in SHA256SUMS.txt.
# De versie (yyyy.mm.dd.xxx) komt uit de versie-info van de exe; elke build hoogt xxx op (mvrCommon\tools\NextVersion.ps1).
# De gedeelde stappen (versie, MSI-versie, version.json, SHA256SUMS, resolved issues) komen uit mvrCommon\tools\Release.psm1.
# Benodigd: Inno Setup 6 (winget install JRSoftware.InnoSetup) en WiX 5 (dotnet tool install --global wix --version 5.0.2,
# daarna wix extension add -g WixToolset.UI.wixext/5.0.2 en WixToolset.Util.wixext/5.0.2). WiX 6+ vraagt een aparte
# licentie (OSMF EULA): blijf op 5.
# Met -Publish maakt het daarna een GitHub-release (tag v<versie>) met de drie bestanden (gh CLI, ingelogd).
# Alles op GitHub is Engels: de release-notes hieronder en -Notes ook.
# Schrijft de SHA-256 van elk bestand, ook in SHA256SUMS.txt.
# With a configured certificate (mvrCommon's tools\sign-certumcloud.ps1; SimplySign Desktop running and logged in)
# the exe, the setup.exe with its uninstaller and the msi are signed (Authenticode). Without one nothing is signed.
param(
  [switch]$NoBuild,
  [switch]$Publish,
  [string]$Notes = ''
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Import-Module (Join-Path $root '3thParty\mvrCommon\tools\Release.psm1') -Force
$repo = 'mvanrijnen/DesktopIconKeeper'
$release = Join-Path $root '.Output\Win64\Release'
$dist = Join-Path $release 'dist'
$exe = Join-Path $release 'DesktopIconKeeper.exe'
$sign = Join-Path $root '3thParty\mvrCommon\tools\sign-certumcloud.ps1'
$signArgs = @{ Description = 'DesktopIconKeeper'; Url = 'https://github.com/mvanrijnen/DesktopIconKeeper' }
$signing = (& $sign -IsConfigured) -eq 'yes'

if (-not $NoBuild) {
  & cmd /c "`"$root\build_DesktopIconKeeper.cmd`" Release"
  if ($LASTEXITCODE -ne 0) { throw "Build mislukt ($LASTEXITCODE)" }
}
# Sign the exe before staging, so the zip, the setup.exe and the msi all carry the signed exe.
if ($signing -and (Get-AuthenticodeSignature $exe).Status -ne 'Valid') {
  & $sign @signArgs $exe
  if ($LASTEXITCODE -ne 0) { throw "Signeren van de exe mislukt ($LASTEXITCODE)" }
}
$version = Get-ExeVersion -Path $exe
# MSI: yy.mm.xxx; xxx loopt door (nooit teruggezet), dus de MSI-versie stijgt altijd.
$msiVersion = ConvertTo-MsiVersion -Version $version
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
$isccArgs = @('/Q', "/DAppVersion=$version", "/DStageDir=$stage", "/DOutputDir=$dist")
if ($signing) {
  # Inno Setup signs the uninstaller and the setup.exe through this tool ($q = quote, $f = quoted file name).
  $isccArgs += @('/DSignToolName=mvrsign', ('/Smvrsign=powershell.exe -NoProfile -ExecutionPolicy Bypass -File $q' + $sign + '$q ' + "-Description $($signArgs.Description) -Url $($signArgs.Url)" + ' $f'))
}
& $iscc @isccArgs (Join-Path $root 'installer\DesktopIconKeeper.iss')
if ($LASTEXITCODE -ne 0) { throw "ISCC mislukt ($LASTEXITCODE)" }
$setup = Join-Path $dist "DesktopIconKeeper-$version-setup.exe"

# 3. MSI, met de licentiepagina als RTF uit LICENSE.
$rtf = ConvertTo-LicenseRtf -LicenseFile (Join-Path $root 'LICENSE') -OutputFile (Join-Path $stage 'License.rtf')
$msi = Join-Path $dist "DesktopIconKeeper-$version-win64.msi"
& $wix build -arch x64 -ext WixToolset.UI.wixext -ext WixToolset.Util.wixext -d "ProductVersion=$msiVersion" -d "FullVersion=$version" -d "StageDir=$stage" -d "LicenseRtf=$rtf" -o $msi (Join-Path $root 'installer\DesktopIconKeeper.wxs')
if ($LASTEXITCODE -ne 0) { throw "wix build mislukt ($LASTEXITCODE)" }
Remove-Item ([IO.Path]::ChangeExtension($msi, '.wixpdb')) -Force -ErrorAction SilentlyContinue
if ($signing) {
  & $sign @signArgs $msi
  if ($LASTEXITCODE -ne 0) { throw "Signeren van de msi mislukt ($LASTEXITCODE)" }
}
Remove-Item $stage -Recurse -Force

# Signature status per file; the release notes mention signing only when all three are valid.
$signed = [ordered]@{ exe = (Get-AuthenticodeSignature $exe).Status; setup = (Get-AuthenticodeSignature $setup).Status; msi = (Get-AuthenticodeSignature $msi).Status }
$allSigned = @($signed.Values | Where-Object { $_ -ne 'Valid' }).Count -eq 0

$files = @($zip, $setup, $msi)
$sums = Write-Sha256Sums -Files $files -OutputDir $dist
$sumsFile = Join-Path $dist 'SHA256SUMS.txt'

# 4. version.json: dezelfde velden als het antwoord van de GitHub-API, zodat de app beide hetzelfde leest.
$tag = "v$version"
$versionJson = New-VersionJson -Repo $repo -Version $version -OutputDir $dist

Write-Output "Versie:  $version (MSI $msiVersion)"
Write-Output "Bestand: $versionJson"
$files | ForEach-Object { Write-Output "Bestand: $_" }
$sums | ForEach-Object { Write-Output "SHA-256: $_" }
Write-Output ("Signed:  exe {0}, setup {1}, msi {2}" -f $signed.exe, $signed.setup, $signed.msi)

if ($Publish) {
  # Resolved issues: alle als afgerond gesloten issues die nog in geen enkele eerdere release-notes staan (#n).
  $fixed = Get-ResolvedIssuesMarkdown -Repo $repo
  $signedLine = if ($allSigned) { "`nThe exe, the setup.exe and the MSI are signed (Authenticode).`n" } else { '' }
  $text = @"
$Notes

$fixed

## Downloads
$signedLine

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
  & gh release create $tag $zip $setup $msi $sumsFile $versionJson --repo $repo --title "DesktopIconKeeper $version" --notes-file $notesFile
  if ($LASTEXITCODE -ne 0) { throw "gh release create mislukt ($LASTEXITCODE)" }
}
