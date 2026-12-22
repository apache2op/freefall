@echo off
rem Freefall with the most accurate free local model: MolmoWeb2 9B (Ai2), on Ollama.
rem It runs the patched Freefall source in ..\freefall-src, whose MolmoWeb2 adapter
rem translates the model's native computer_use tool calls into Freefall commands.
rem Any Freefall command works, e.g.:
rem   freefall-local doctor
rem   freefall-local run --text "Click the Windows Start button"
rem   freefall-local run --live --text "Open Notepad"
rem Pass --provider on the command line to use another model for one run.
set "FREEFALL_CLI_PYTHON=%~dp0..\freefall-src\.venv\Scripts\python.exe"
set "FREEFALL_PROVIDER=ollama:molmoweb2:9b"
call "%~dp0freefall.cmd" %*
exit /b %errorlevel%
