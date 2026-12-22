@echo off
rem Freefall Auto: free cloud models first, automatic fallback to the local free model.
rem Usage:  freefall-auto run --text "Click the Windows Start button" [--live]
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0freefall-auto.ps1" %*
exit /b %errorlevel%
