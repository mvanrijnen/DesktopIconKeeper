@echo off
REM Builds tests\DesktopIconKeeperTests.dpr (Win64, DUnitX ships with RAD Studio) and runs it.
REM Fails on a compiler warning or hint in our own units (IconKeeper.*), or on a failed test.
REM Toolchain from the central {CONFIG_ROOT}\build_d13.ini (CONFIG_ROOT default D:\Data, override with
REM DELPHI_BUILD_CONFIG_PATH). Output: .Output\Win64\Tests (exe) and %TEMP%\DesktopIconKeeper-tests-dcu (dcu).

setlocal EnableExtensions
set "ROOT=%~dp0.."
for %%I in ("%ROOT%") do set "ROOT=%%~fI"

set "CONFIG_ROOT=D:\Data"
if defined DELPHI_BUILD_CONFIG_PATH set "CONFIG_ROOT=%DELPHI_BUILD_CONFIG_PATH%"
set "BUILD_INI=%CONFIG_ROOT%\build_d13.ini"
if not exist "%BUILD_INI%" goto :no_ini
for /f "tokens=1,* delims==" %%a in ('findstr /B /C:"DELPHI_ROOT=" "%BUILD_INI%"') do set "DELPHI_ROOT=%%b"
set "BDSBIN=%DELPHI_ROOT%\bin"
REM No echo of the path inside a ( ) block: "Program Files (x86)" would end the block.
if not exist "%BDSBIN%\dcc64.exe" goto :no_dcc

set "COMMON=%ROOT%\3thParty\mvrCommon\src"
set "DUNITX=%DELPHI_ROOT%\source\DunitX"
set "DCU_OUT=%TEMP%\DesktopIconKeeper-tests-dcu"
set "EXE_OUT=%ROOT%\.Output\Win64\Tests"
if not exist "%DCU_OUT%" mkdir "%DCU_OUT%"
if not exist "%EXE_OUT%" mkdir "%EXE_OUT%"

echo === Build tests (Win64) ===
REM The "in" paths of the .dpr are relative to the tests folder.
pushd "%ROOT%\tests"
"%BDSBIN%\dcc64.exe" -Q -B "%ROOT%\tests\DesktopIconKeeperTests.dpr" -U"%COMMON%\core;%COMMON%\win;%DUNITX%" -I"%DUNITX%" -N"%DCU_OUT%" -E"%EXE_OUT%" -NS"Winapi;System.Win;System" -DDEBUG >"%DCU_OUT%\build.txt" 2>&1
set "RC=%ERRORLEVEL%"
popd
REM Our units must build without warnings or hints (DUnitX's are not ours).
findstr /C:"Error" /C:"Fatal" /C:"Warning" /C:"Hint" "%DCU_OUT%\build.txt" | findstr /I "IconKeeper\. DesktopIconKeeperTests" && set "RC=1"
if not "%RC%"=="0" (
  type "%DCU_OUT%\build.txt"
  echo FAILED: build tests
  exit /b 1
)

echo === Run tests ===
"%EXE_OUT%\DesktopIconKeeperTests.exe" --exitbehavior:Continue
if errorlevel 1 (
  echo FAILED: tests
  exit /b 1
)
echo === Tests OK ===
exit /b 0

:no_ini
echo ERROR: %BUILD_INI% does not exist.
exit /b 65

:no_dcc
echo ERROR: no dcc64.exe under DELPHI_ROOT in %BUILD_INI%.
exit /b 66
