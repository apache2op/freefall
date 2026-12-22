@echo off
rem Ask Freefall to really do it (live: moves the mouse and types; type "live" to confirm).
rem Usage:  freefall-do "Click the Windows Start button on the taskbar"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0freefall-task.ps1" --live %*
exit /b %errorlevel%
