# Freefall Local - friendly interactive launcher.
#
# Asks what Freefall should do, shows the dry-run plan (nothing is clicked),
# then asks whether to do it for real (live). Loops until Enter on an empty
# line or Ctrl+C. Any arguments are passed to `freefall run` (advanced), e.g.:
#   freefall-chat --provider ollama:molmoweb2:4b
# Started by freefall-chat.cmd / the "Freefall Local" shortcut.

$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Freefall Local' } catch {}

$cli = Join-Path $PSScriptRoot 'freefall-cli.ps1'
$extra = @($args)

Write-Host ''
Write-Host '  Freefall Local - your free computer helper' -ForegroundColor Cyan
Write-Host '  It looks at your screen, plans the clicks, and only acts when you say yes.' -ForegroundColor DarkGray
Write-Host '  One step takes 1-2 minutes on this PC.  Esc twice stops it.  Ctrl+C quits.' -ForegroundColor DarkGray

while ($true) {
    Write-Host ''
    $task = ''
    try { $task = (Read-Host 'What should Freefall do? (press Enter to quit)').Trim() } catch { break }
    if (-not $task) { break }

    Write-Host ''
    Write-Host ("[1/2] Planning only (dry run, nothing will be clicked): {0}" -f $task) -ForegroundColor Cyan
    Write-Host ''
    & $cli @('run', '--text', $task) @extra
    $code = $LASTEXITCODE
    if ($code -ne 0) {
        Write-Host ''
        Write-Host 'Freefall could not finish the plan (see the message above). Nothing was clicked.' -ForegroundColor Yellow
        continue
    }

    Write-Host ''
    $answer = ''
    try { $answer = (Read-Host 'Do it for real? It will plan again (1-2 min), then move the mouse and type [y/N]').Trim() } catch { break }
    if ($answer -match '^[Yy]') {
        Write-Host ''
        Write-Host ("[2/2] Doing it for real - live run (Esc twice stops everything): {0}" -f $task) -ForegroundColor Cyan
        Write-Host ''
        & $cli @('run', '--live', '--yes-live', '--text', $task) @extra
        if ($LASTEXITCODE -ne 0) {
            Write-Host ''
            Write-Host 'The live run did not finish cleanly (see the message above).' -ForegroundColor Yellow
        } else {
            Write-Host ''
            Write-Host 'Done.' -ForegroundColor Green
        }
    } else {
        Write-Host 'Okay - nothing was clicked.'
    }
}

Write-Host ''
Write-Host 'Bye!'
