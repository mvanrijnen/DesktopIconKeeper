@echo off
REM Wrapper rond de centrale builder voor 't DesktopIconKeeper-project.
REM   build_DesktopIconKeeper.cmd                 :: Debug (alleen Win64)
REM   build_DesktopIconKeeper.cmd Release
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp03thParty\mvrCommon\tools\NextVersion.ps1" -ProjectDir "%~dp0." || exit /b 1
call "%~dp0.Build\build.cmd" DesktopIconKeeper %*
exit /b %ERRORLEVEL%
