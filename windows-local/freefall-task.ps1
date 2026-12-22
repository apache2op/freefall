# One-line Freefall tasks.
#
#   freefall-ask "Click the Windows Start button"     dry run: shows the plan, clicks nothing
#   freefall-do  "Click the Windows Start button"     live: asks you to type "live", then acts
#
# If the first argument starts with "--", the arguments are passed straight to
# `freefall run` (advanced use), e.g.:
#   freefall-ask --provider ollama:molmoweb2:4b --text "Click the Start button"
#   freefall-do  --max-turns 3 --text "Open Notepad and type hello"
# Started by freefall-ask.cmd / freefall-do.cmd; both add --live for "do".

$ErrorActionPreference = 'Stop'

$live = $false
$rest = @()
foreach ($a in $args) {
    $s = [string]$a
    if ($s -eq '--live' -or $s -eq '-Live' -or $s -eq '-l') { $live = $true } else { $rest += $s }
}

$cli = Join-Path $PSScriptRoot 'freefall-cli.ps1'

if ($rest.Count -gt 0 -and $rest[0].StartsWith('--')) {
    $forward = @('run') + $rest
    if ($live -and ($forward -notcontains '--live')) { $forward += '--live' }
    & $cli @forward
    exit $LASTEXITCODE
}

$task = ($rest -join ' ').Trim()
if (-not $task) {
    $task = (Read-Host 'What should Freefall do?').Trim()
}
if (-not $task) {
    Write-Host 'No task given. Example: freefall-ask "Click the Windows Start button"'
    exit 2
}

$forward = @('run', '--text', $task)
if ($live) { $forward += '--live' }
& $cli @forward
exit $LASTEXITCODE
