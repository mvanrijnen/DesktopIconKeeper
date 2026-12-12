@echo off
REM Centrale builder voor DesktopIconKeeper via dcc64.exe (zelfde opzet als
REM mijn andere Delphi-projecten, gebaseerd op W:\ScreenSaverX\.Build\build.cmd).
REM Aanroep:
REM   build.cmd DesktopIconKeeper [Debug|Release] [Win64]
REM
REM Machine-config staat CENTRAAL per Delphi-versie, BUITEN de project-map:
REM   {CONFIG_ROOT}\build_d13.ini       (CONFIG_ROOT default = D:\Data)
REM Override de root met env-var DELPHI_BUILD_CONFIG_PATH.
REM
REM DCU-output: {DCUFolder}\{ProductVersion}\<Project>\<Platform>\<Config>  (buiten de repo)
REM   ProductVersion is 37.0, net als $(ProductVersion) in de IDE/MSBuild: zo delen IDE en
REM   command-line dezelfde DCU-map (de ini-sleutel Version, 13.1, is daar niet voor bedoeld).
REM   DCUFolder: env-var, anders de IDE-override in het register, anders
REM   DCU_OUTPUT_BASE uit de ini. Blijft hij leeg, dan stopt de build.
REM Exe-output: .\.Output\<Platform>\<Config>  (cf. dproj DCC_ExeOutput)
REM Dit project is bewust alleen 64-bit: Win64 is het enige platform (DefaultPlatform
REM uit de ini wordt genegeerd), elk ander platform stopt de build.

setlocal EnableExtensions

for %%I in ("%~dp0..") do set "ROOT=%%~fI"
if "%ROOT:~-1%"=="\" set "ROOT=%ROOT:~0,-1%"

set "DELPHI_VERSION=13"
set "PRODUCT_VERSION=37.0"
set "PROJECT_PLATFORM=Win64"

set "CONFIG_ROOT=D:\Data"
if defined DELPHI_BUILD_CONFIG_PATH set "CONFIG_ROOT=%DELPHI_BUILD_CONFIG_PATH%"
set "BUILD_INI=%CONFIG_ROOT%\build_d%DELPHI_VERSION%.ini"

if not exist "%BUILD_INI%" (
  echo FOUT: %BUILD_INI% bestaat niet.
  echo Zet env-var DELPHI_BUILD_CONFIG_PATH naar je config-root, of maak de ini aan.
  exit /b 65
)

call :readkv DELPHI_ROOT
call :readkv BDSBIN
call :readkv RSVARS
call :readkv DCU_OUTPUT_BASE
call :readkv DefaultConfig

if "%BDSBIN%"=="" if not "%DELPHI_ROOT%"=="" set "BDSBIN=%DELPHI_ROOT%\bin"
if "%RSVARS%"=="" if not "%BDSBIN%"=="" set "RSVARS=%BDSBIN%\rsvars.bat"
if "%DefaultConfig%"=="" set "DefaultConfig=Debug"

REM DCUFolder bepalen: env-var > IDE-override in het register > ini.
if not defined DCUFolder (
  for /f "tokens=2,*" %%a in ('reg query "HKCU\Software\Embarcadero\BDS\%PRODUCT_VERSION%\Environment Variables" /v DCUFolder 2^>nul ^| findstr /I "DCUFolder"') do set "DCUFolder=%%b"
)
if not defined DCUFolder if not "%DCU_OUTPUT_BASE%"=="" set "DCUFolder=%DCU_OUTPUT_BASE%"
if not defined DCUFolder goto :no_dcufolder

if "%~1"=="" goto :usage
set "PROJECT=%~1"
set "CONFIG=%~2"
if "%CONFIG%"=="" set "CONFIG=%DefaultConfig%"
set "TARGETPLATFORM=%~3"
if "%TARGETPLATFORM%"=="" set "TARGETPLATFORM=%PROJECT_PLATFORM%"

if /I not "%TARGETPLATFORM%"=="Win64" goto :bad_platform
set "DCC=dcc64.exe"

set "DPR=%ROOT%\%PROJECT%.dpr"
if not exist "%DPR%" goto :no_project
if "%BDSBIN%"=="" goto :no_bdsbin
if not exist "%BDSBIN%\%DCC%" goto :no_dcc

if exist "%RSVARS%" call "%RSVARS%" 1>nul

set "PATHS=%ROOT%\src\core;%ROOT%\src\data;%ROOT%\src\ui;%ROOT%\3thParty\mvrCommon\src\core;%ROOT%\3thParty\mvrCommon\src\win;%ROOT%\3thParty\mvrCommon\src\ui"
set "DCU_OUT=%DCUFolder%\%PRODUCT_VERSION%\%PROJECT%\%TARGETPLATFORM%\%CONFIG%"
set "EXE_OUT=%ROOT%\.Output\%TARGETPLATFORM%\%CONFIG%"
if not exist "%DCU_OUT%" mkdir "%DCU_OUT%"
if not exist "%EXE_OUT%" mkdir "%EXE_OUT%"

set "NS=Winapi;System.Win;Vcl;Vcl.Imaging;System;Xml;Data;Datasnap;Web;Soap"

set "EXTRA_OPTS="
if /I "%CONFIG%"=="Release" set "EXTRA_OPTS=-DRELEASE -$O+ -$D-"
if /I "%CONFIG%"=="Debug"   set "EXTRA_OPTS=-DDEBUG -$O- -$D+"

echo === Build %PROJECT% (%CONFIG%) ===
echo Config:   %BUILD_INI%
echo Project:  %DPR%
echo Compiler: %BDSBIN%\%DCC%  (%TARGETPLATFORM%)
echo DCU-out:  %DCU_OUT%
echo Exe-out:  %EXE_OUT%
echo.

pushd "%ROOT%"
REM Manifest + versie-info (.rc -> .res) compileren zodat de {$R}-regel in de .dpr linkt.
if exist "%PROJECT%.Version.rc" "%BDSBIN%\brcc32.exe" "%PROJECT%.Version.rc" 1>nul
if errorlevel 1 (
  popd
  echo FOUT: brcc32 kon %PROJECT%.Version.rc niet compileren.
  exit /b 68
)
"%BDSBIN%\%DCC%" -B "%DPR%" -U"%PATHS%" -N"%DCU_OUT%" -E"%EXE_OUT%" -NS"%NS%" %EXTRA_OPTS%
set RC=%ERRORLEVEL%
popd

if not "%RC%"=="0" goto :failed

echo.
echo === BUILD OK ===
echo Exe: %EXE_OUT%\%PROJECT%.exe
exit /b 0

:failed
echo.
echo === BUILD FAILED (errorlevel %RC%) ===
exit /b %RC%

:readkv
for /f "tokens=1,* delims==" %%a in ('findstr /B /C:"%~1=" "%BUILD_INI%" 2^>nul') do (
  if /I "%%a"=="%~1" set "%~1=%%b"
)
goto :eof

:usage
echo Geen project opgegeven.
echo Aanroep: build.cmd DesktopIconKeeper [Debug^|Release] [Win64]
exit /b 64

:bad_platform
echo FOUT: platform %TARGETPLATFORM% wordt niet ondersteund; DesktopIconKeeper is alleen Win64.
exit /b 70

:no_dcufolder
echo FOUT: DCUFolder is leeg (geen env-var, geen IDE-override, geen DCU_OUTPUT_BASE in de ini).
echo Zonder DCUFolder zouden de .dcu's in de root van de schijf belanden.
exit /b 69

:no_project
echo Project niet gevonden: %DPR%
exit /b 66

:no_bdsbin
echo FOUT: DELPHI_ROOT/BDSBIN niet gezet in %BUILD_INI%.
exit /b 67

:no_dcc
echo %DCC% niet gevonden op: %BDSBIN%\%DCC%
exit /b 67
