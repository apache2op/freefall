@echo off
rem Creates Start menu and Desktop shortcuts for the Freefall Local toolkit.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-shortcuts.ps1" %*
exit /b %errorlevel%
