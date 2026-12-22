# Freefall Auto: tries OpenRouter's free cloud models first (fast: seconds per step)
# and, if they are unavailable before any command ran (HTTP 429/503, missing key,
# provider error), retries the same task with the local free model (MolmoWeb2 9B,
# 1-2 minutes per step). A retry only happens when 0 commands ran, so it is safe
# in live mode too.
#
# Usage:
#   freefall-auto run --text "Click the Windows Start button" [--live] [other run flags]
#   freefall-auto doctor            (anything that is not "run" goes straight through)
# Override the two models with FREEFALL_AUTO_CLOUD / FREEFALL_AUTO_LOCAL.

$ErrorActionPreference = 'Stop'
$cli = Join-Path $PSScriptRoot 'freefall-cli.ps1'
$cloud = if ($env:FREEFALL_AUTO_CLOUD) { $env:FREEFALL_AUTO_CLOUD } else { 'openrouter:openrouter/free' }
$local = if ($env:FREEFALL_AUTO_LOCAL) { $env:FREEFALL_AUTO_LOCAL } else { 'ollama:molmoweb2:9b' }
$rest = @($args)

if ($rest.Count -eq 0 -or $rest[0] -ne 'run') {
    & $cli @rest
    exit $LASTEXITCODE
}
$runArgs = @($rest | Select-Object -Skip 1)
if ($runArgs -contains '--provider') {
    # The caller picked a model; nothing to choose.
    & $cli @rest
    exit $LASTEXITCODE
}

$log = Join-Path ([System.IO.Path]::GetTempPath()) ('freefall-auto-' + [guid]::NewGuid().ToString('N') + '.log')
Write-Host ("Trying the free cloud models first ({0})..." -f $cloud) -ForegroundColor DarkGray
& $cli @('run', '--provider', $cloud) @runArgs *>&1 | ForEach-Object {
    $line = "$_"
    Add-Content -LiteralPath $log -Value $line -Encoding UTF8
    $line
}
$code = $LASTEXITCODE
$text = ''
if (Test-Path -LiteralPath $log) {
    $text = Get-Content -LiteralPath $log -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $log -Force -ErrorAction SilentlyContinue
}

if ($code -eq 0) { exit 0 }
$providerFailed = $text -match '(HTTP 429|HTTP 50[023]|content safety screening|rate-limited|no OpenRouter API key|provider error)'
$nothingRan = $text -match '0 command\(s\)'
if ($providerFailed -and $nothingRan) {
    Write-Host ''
    Write-Host 'The free cloud models are unavailable right now. Switching to the local free model (MolmoWeb2 9B, 1-2 minutes per step)...' -ForegroundColor Yellow
    & $cli @('run', '--provider', $local) @runArgs
    exit $LASTEXITCODE
}
exit $code
