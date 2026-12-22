@echo off
rem Freefall command for any terminal: runs freefall-cli.ps1 next to this file.
rem Examples:  freefall doctor
rem            freefall run --text "Click the Start button"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0freefall-cli.ps1" %*
exit /b %errorlevel%
