@echo off
rem Ask Freefall to show its plan (dry run: nothing is clicked or typed).
rem Usage:  freefall-ask "Click the Windows Start button on the taskbar"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0freefall-task.ps1" %*
exit /b %errorlevel%
