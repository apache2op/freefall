# Freefall Local (window) - a small Windows Forms window around the freefall command.
#
# Type a task, click "Show plan (dry run)" (nothing is clicked), then
# "Do it for real" if the plan looks right. "Stop" kills the running Freefall
# process tree (the Cancel button), and closing the window stops it too.
# Started by freefall-gui.cmd / the "Freefall Local (window)" shortcut.
# Any arguments are passed to `freefall run` (advanced), e.g.:
#   freefall-gui.ps1 --provider fake:demo --decider local

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$script:runner = Join-Path $PSScriptRoot 'freefall-gui-run.ps1'
$script:extra = @($args)
$script:proc = $null
$script:logFile = $null
$script:readPos = 0
$script:wasRunning = $false
$script:mode = ''
$script:exitCode = 0

function Quote-Arg([string]$s) {
    if ($s -eq '') { return '""' }
    if ($s -notmatch '[\s"]') { return $s }
    return '"' + ($s -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Freefall Local'
$form.Size = New-Object System.Drawing.Size(800, 600)
$form.MinimumSize = New-Object System.Drawing.Size(620, 440)
$form.StartPosition = 'CenterScreen'
$form.BackColor = [System.Drawing.Color]::FromArgb(26, 27, 32)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font('Segoe UI', 10)

$title = New-Object System.Windows.Forms.Label
$title.Text = 'What should Freefall do on your screen?'
$title.AutoSize = $true
$title.Location = New-Object System.Drawing.Point(16, 14)
$title.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($title)

$script:taskBox = New-Object System.Windows.Forms.TextBox
$script:taskBox.Location = New-Object System.Drawing.Point(16, 44)
$script:taskBox.Size = New-Object System.Drawing.Size(750, 30)
$script:taskBox.Anchor = 'Top,Left,Right'
$script:taskBox.Font = New-Object System.Drawing.Font('Segoe UI', 11)
$script:taskBox.BackColor = [System.Drawing.Color]::FromArgb(42, 44, 52)
$script:taskBox.ForeColor = [System.Drawing.Color]::White
$script:taskBox.BorderStyle = 'FixedSingle'
$form.Controls.Add($script:taskBox)

function New-Button([string]$text, [int]$x, [int]$w) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Location = New-Object System.Drawing.Point($x, 86)
    $b.Size = New-Object System.Drawing.Size($w, 34)
    $b.FlatStyle = 'Flat'
    $b.BackColor = [System.Drawing.Color]::FromArgb(52, 55, 66)
    $b.ForeColor = [System.Drawing.Color]::White
    $b.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(96, 100, 116)
    return $b
}

$script:planBtn = New-Button '1. Show plan (dry run)' 16 190
$script:liveBtn = New-Button '2. Do it for real' 214 160
$script:stopBtn = New-Button 'Stop' 382 80
$script:stopBtn.Enabled = $false
$form.Controls.Add($script:planBtn)
$form.Controls.Add($script:liveBtn)
$form.Controls.Add($script:stopBtn)

$script:status = New-Object System.Windows.Forms.Label
$script:status.Text = 'Ready. Start with "Show plan": it clicks nothing.'
$script:status.AutoSize = $false
$script:status.Location = New-Object System.Drawing.Point(474, 92)
$script:status.Size = New-Object System.Drawing.Size(290, 24)
$script:status.Anchor = 'Top,Right'
$script:status.ForeColor = [System.Drawing.Color]::FromArgb(160, 200, 255)
$script:status.TextAlign = 'MiddleRight'
$form.Controls.Add($script:status)

$script:outBox = New-Object System.Windows.Forms.TextBox
$script:outBox.Multiline = $true
$script:outBox.ReadOnly = $true
$script:outBox.ScrollBars = 'Vertical'
$script:outBox.WordWrap = $true
$script:outBox.Location = New-Object System.Drawing.Point(16, 134)
$script:outBox.Size = New-Object System.Drawing.Size(750, 410)
$script:outBox.Anchor = 'Top,Bottom,Left,Right'
$script:outBox.Font = New-Object System.Drawing.Font('Consolas', 9.5)
$script:outBox.BackColor = [System.Drawing.Color]::FromArgb(16, 17, 20)
$script:outBox.ForeColor = [System.Drawing.Color]::FromArgb(225, 228, 235)
$script:outBox.BorderStyle = 'FixedSingle'
$form.Controls.Add($script:outBox)

function Set-Running([bool]$running) {
    $script:planBtn.Enabled = -not $running
    $script:liveBtn.Enabled = -not $running
    $script:stopBtn.Enabled = $running
    $script:taskBox.Enabled = -not $running
}

function Start-Freefall([bool]$live) {
    if ($script:proc -and -not $script:proc.HasExited) { return }
    $task = $script:taskBox.Text.Trim()
    if (-not $task) {
        [void][System.Windows.Forms.MessageBox]::Show($form, 'Type what Freefall should do first.', 'Freefall Local')
        return
    }
    if ($live) {
        $ok = [System.Windows.Forms.MessageBox]::Show(
            $form,
            "This plans again (1-2 minutes), then really moves the mouse and types.`n`nPress Stop here (or Esc twice) to stop it. Continue?",
            'Do it for real?',
            [System.Windows.Forms.MessageBoxButtons]::YesNo,
            [System.Windows.Forms.MessageBoxIcon]::Question)
        if ($ok -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    }

    $script:logFile = Join-Path ([System.IO.Path]::GetTempPath()) ('freefall-gui-' + [guid]::NewGuid().ToString('N') + '.log')
    $script:readPos = 0
    $script:outBox.Clear()
    $script:mode = if ($live) { 'live' } else { 'dry run' }
    $script:status.Text = "Running ($($script:mode))..."
    $script:status.ForeColor = [System.Drawing.Color]::FromArgb(255, 205, 120)

    $argList = @('-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', $script:runner, '-Log', $script:logFile, 'run')
    if ($live) { $argList += @('--live', '--yes-live') }
    $argList += @('--text', $task)
    $argList += $script:extra

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $psi.Arguments = ($argList | ForEach-Object { Quote-Arg $_ }) -join ' '
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true

    try {
        $script:proc = [System.Diagnostics.Process]::Start($psi)
    } catch {
        $script:status.Text = 'Could not start Freefall.'
        [void][System.Windows.Forms.MessageBox]::Show($form, "Could not start Freefall: $($_.Exception.Message)", 'Freefall Local')
        return
    }
    $script:wasRunning = $true
    Set-Running $true
}

$script:planBtn.Add_Click({ Start-Freefall $false })
$script:liveBtn.Add_Click({ Start-Freefall $true })
$script:stopBtn.Add_Click({
    if ($script:proc -and -not $script:proc.HasExited) {
        try { & taskkill.exe /PID $script:proc.Id /T /F 2>$null | Out-Null } catch {}
        $script:status.Text = 'Stopped.'
        $script:status.ForeColor = [System.Drawing.Color]::FromArgb(255, 150, 150)
    }
})

$script:timer = New-Object System.Windows.Forms.Timer
$script:timer.Interval = 250
$script:timer.Add_Tick({
    if ($script:logFile -and (Test-Path -LiteralPath $script:logFile)) {
        try {
            $fs = [System.IO.File]::Open($script:logFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
            try {
                if ($fs.Length -gt $script:readPos) {
                    [void]$fs.Seek($script:readPos, [System.IO.SeekOrigin]::Begin)
                    $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
                    $chunk = $sr.ReadToEnd()
                    $script:readPos = $fs.Position
                    if ($chunk) { $script:outBox.AppendText($chunk) }
                }
            } finally { $fs.Close() }
        } catch { }
    }
    if ($script:wasRunning -and $script:proc -and $script:proc.HasExited) {
        $script:wasRunning = $false
        $script:exitCode = $script:proc.ExitCode
        Set-Running $false
        if ($script:exitCode -eq 0) {
            $script:status.Text = "Finished ($($script:mode))."
            $script:status.ForeColor = [System.Drawing.Color]::FromArgb(150, 230, 160)
        } else {
            $script:status.Text = "Ended with exit code $($script:exitCode)."
            $script:status.ForeColor = [System.Drawing.Color]::FromArgb(255, 150, 150)
        }
        $script:outBox.AppendText("`r`n--- Freefall exited with code $($script:exitCode) ---`r`n")
    }
})
$script:timer.Start()

$form.Add_Shown({ $script:taskBox.Focus() })
$form.Add_FormClosing({
    if ($script:proc -and -not $script:proc.HasExited) {
        try { & taskkill.exe /PID $script:proc.Id /T /F 2>$null | Out-Null } catch {}
    }
})
$form.AcceptButton = $script:planBtn

[void]$form.ShowDialog()
