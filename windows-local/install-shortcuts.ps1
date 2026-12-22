# Creates easy-access shortcuts for the Freefall Local toolkit:
#   Start menu: "Freefall Local"           -> freefall-chat.ps1  (type a task, see the plan, say yes to act)
#               "Freefall Local (window)"  -> freefall-gui.ps1   (the small window, no console)
#   Desktop:    "Freefall Local"           -> freefall-chat.ps1
# Re-run any time; pass -NoDesktop to skip the desktop shortcut.
# Started by install-shortcuts.cmd.

$ErrorActionPreference = 'Stop'
$noDesktop = $false
foreach ($a in $args) {
    if ($a -eq '-NoDesktop' -or $a -eq '--no-desktop') { $noDesktop = $true }
}

$here = $PSScriptRoot
$shell = New-Object -ComObject WScript.Shell
$icon = Join-Path ${env:ProgramFiles} 'Freefall\bin\freefall-windows.exe'
if (-not (Test-Path -LiteralPath $icon)) {
    $icon = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
}

function New-Shortcut([string]$lnk, [string]$script, [string]$description, [string]$windowStyle = '') {
    $sc = $shell.CreateShortcut($lnk)
    $sc.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $styleArg = if ($windowStyle) { " -WindowStyle $windowStyle" } else { '' }
    $sc.Arguments = "-NoLogo -NoProfile -ExecutionPolicy Bypass$styleArg -File `"$script`""
    $sc.WorkingDirectory = $here
    $sc.IconLocation = "$icon,0"
    $sc.Description = $description
    $sc.Save()
    Write-Host ("  {0}" -f $lnk)
}

$programs = [Environment]::GetFolderPath('Programs')
Write-Host 'Creating shortcuts:'
New-Shortcut (Join-Path $programs 'Freefall Local.lnk') (Join-Path $here 'freefall-chat.ps1') 'Freefall Local: type a task, see the plan, say yes to act'
New-Shortcut (Join-Path $programs 'Freefall Local (window).lnk') (Join-Path $here 'freefall-gui.ps1') 'Freefall Local (window): a small window around the freefall command' 'Hidden'
if (-not $noDesktop) {
    $desktop = [Environment]::GetFolderPath('Desktop')
    New-Shortcut (Join-Path $desktop 'Freefall Local.lnk') (Join-Path $here 'freefall-chat.ps1') 'Freefall Local: type a task, see the plan, say yes to act'
}
Write-Host ''
Write-Host 'Done. Search "Freefall Local" in the Start menu, or look on your Desktop.'
