# Runs freefall-cli.ps1 and appends each output line to a log file as it arrives.
# Used by freefall-gui.ps1, which polls the log file to show progress in its window.
# Usage: freefall-gui-run.ps1 -Log <file> <freefall args...>

param(
    [Parameter(Mandatory = $true)][string]$Log,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest
)

$ErrorActionPreference = 'Continue'
$cli = Join-Path $PSScriptRoot 'freefall-cli.ps1'

& $cli @Rest *>&1 | ForEach-Object {
    $line = "$_"
    Add-Content -LiteralPath $Log -Value $line -Encoding UTF8
    $line
}
exit $LASTEXITCODE
