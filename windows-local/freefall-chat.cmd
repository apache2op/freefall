@echo off
rem Freefall Local - friendly launcher: type a task, see the plan, say yes to act.
rem Same as the "Freefall Local" Start menu / desktop shortcut.
title Freefall Local
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0freefall-chat.ps1" %*
exit /b %errorlevel%
