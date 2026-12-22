@echo off
rem Interactive setup: pick a model provider, save its API key (hidden input)
rem as a user environment variable, and write %USERPROFILE%\.config\freefall\config.toml.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0set-freefall-key.ps1" %*
if errorlevel 1 pause
exit /b %errorlevel%
