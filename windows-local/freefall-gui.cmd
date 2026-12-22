@echo off
rem Freefall Local (window) - type a task, click "Show plan", then "Do it for real".
rem Same as the "Freefall Local (window)" Start menu shortcut.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0freefall-gui.ps1" %*
exit /b %errorlevel%
