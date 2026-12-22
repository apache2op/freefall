# Freefall launcher (Windows preview) - runs the Python brain bundled with the MSI.
# Started by freefall.cmd next to this file; run "freefall" rather than this script directly.
#
# Why this exists: the MSI also installs a native client (freefall-windows.exe)
# and a Start menu entry, but Smart App Control blocks that unsigned client on
# this PC. The bundled Python brain is signed and works, and its CLI can plan
# tasks against your real screen (dry-run by default, --live to act).
#
# Settings saved in your user environment (API keys, FREEFALL_* variables, for
# example by Set-FreefallKey.cmd) are picked up here even in terminals that
# were opened before they were saved.
#
# Usage:
#   freefall doctor
#   freefall run --text "Click the Start button"
#   freefall run --live --text "Open Notepad and type hello"
#   freefall --help

$ErrorActionPreference = 'Stop'

# Use a patched Freefall source checkout when one is present: it carries the
# MolmoWeb2 adapter that makes the local free model accurate. Looked for in
# order: FREEFALL_CLI_PYTHON (set by freefall-local.cmd), ..\freefall-src\.venv
# (workspace layout), ..\.venv (this folder inside the repo checkout), and
# finally the Python brain bundled with the MSI.
$python = $env:FREEFALL_CLI_PYTHON
if (-not $python -or -not (Test-Path -LiteralPath $python)) {
    $python = $null
    foreach ($candidate in @(
        (Join-Path (Split-Path -Parent $PSScriptRoot) 'freefall-src\.venv\Scripts\python.exe'),
        (Join-Path (Split-Path -Parent $PSScriptRoot) '.venv\Scripts\python.exe')
    )) {
        if (Test-Path -LiteralPath $candidate) { $python = $candidate; break }
    }
}
if (-not $python -or -not (Test-Path -LiteralPath $python)) {
    $python = Join-Path ${env:ProgramFiles} 'Freefall\brain\python\python.exe'
}
if (-not (Test-Path -LiteralPath $python)) {
    [Console]::Error.WriteLine("Freefall is not installed where expected: $python")
    [Console]::Error.WriteLine('Reinstall it from https://github.com/walidboulanouar/freefall/releases')
    exit 1
}

try {
    $saved = [Environment]::GetEnvironmentVariables('User')
    foreach ($name in @($saved.Keys)) {
        if ($name -match '^(OPENROUTER|OPENAI|ANTHROPIC|GEMINI|DEEPSEEK|AI_GATEWAY|OPENAI_COMPATIBLE|TYPESAFE)_API_KEY$' -or $name -like 'FREEFALL_*') {
            if (-not [Environment]::GetEnvironmentVariable($name, 'Process')) {
                [Environment]::SetEnvironmentVariable($name, [string]$saved[$name], 'Process')
            }
        }
    }
} catch {
    # A damaged user environment must not stop Freefall from starting.
}

# Keep timing logs in one known folder (%USERPROFILE%\.freefall\runs) instead
# of a runs\ folder in whatever directory the command runs from. Passing
# --runs-dir on the command line still takes precedence.
if (-not $env:FREEFALL_RUNS_DIR) {
    $env:FREEFALL_RUNS_DIR = Join-Path $env:USERPROFILE '.freefall\runs'
}

$env:PYTHONIOENCODING = 'utf-8'

$forward = @($args)
if ($forward.Count -eq 0) {
    $forward = @('--help')
}
elseif ($forward.Count -eq 1 -and $forward[0] -eq 'replay') {
    # "freefall replay" with no path: show the newest run from the logs folder above.
    $forward = @('replay', $env:FREEFALL_RUNS_DIR)
}

# -u: unbuffered output, so callers that stream this (the GUI window, pipes)
# see each line as it is printed instead of in chunks.
& $python -I -B -u -m freefall.cli @forward
exit $LASTEXITCODE
