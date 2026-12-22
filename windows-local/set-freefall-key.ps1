# Freefall model setup / provider switcher.
#
# Pick a planner model, enter its API key with hidden input (so it is not
# echoed or kept in command history), save the key as a user environment
# variable, and write %USERPROFILE%\.config\freefall\config.toml.
# Re-run it at any time to switch provider or replace a key.

$ErrorActionPreference = 'Stop'

$python = Join-Path ${env:ProgramFiles} 'Freefall\brain\python\python.exe'
if (-not (Test-Path -LiteralPath $python)) {
    Write-Host "Freefall is not installed where expected: $python" -ForegroundColor Red
    Write-Host 'Install it from https://github.com/walidboulanouar/freefall/releases first.'
    exit 1
}

$providers = @(
    [pscustomobject]@{ Key = '1'; Name = 'OpenRouter (recommended)'; EnvVar = 'OPENROUTER_API_KEY'; Spec = 'openrouter:anthropic/claude-haiku-5.5'; Note = 'Benchmark: 87% success, 100% safety. Paid: needs OpenRouter credits. Key from openrouter.ai/keys' }
    [pscustomobject]@{ Key = '2'; Name = 'OpenAI'; EnvVar = 'OPENAI_API_KEY'; Spec = 'openai:gpt-6-luna'; Note = 'Benchmark: 87% success, 100% safety. Paid. Key from platform.openai.com/api-keys' }
    [pscustomobject]@{ Key = '3'; Name = 'Anthropic'; EnvVar = 'ANTHROPIC_API_KEY'; Spec = 'anthropic:claude-haiku-5-5'; Note = 'Paid; not measured in the published benchmark. Key from console.anthropic.com' }
    [pscustomobject]@{ Key = '4'; Name = 'Google Gemini'; EnvVar = 'GEMINI_API_KEY'; Spec = 'gemini:gemini-3.1-flash-lite'; Note = 'Free tier available. This model failed a safety check in the benchmark (67%): keep confirmations on. Key from aistudio.google.com' }
    [pscustomobject]@{ Key = '5'; Name = 'DeepSeek'; EnvVar = 'DEEPSEEK_API_KEY'; Spec = 'deepseek:deepseek-flash'; Note = 'Low cost; not measured in the published benchmark. Key from platform.deepseek.com' }
    [pscustomobject]@{ Key = '6'; Name = 'Local Ollama (no key)'; EnvVar = ''; Spec = 'ollama:qwen3.5:4b'; Note = 'Stays on this PC; ~1 min per step. Basic aim: for the smarter local model use the freefall-local command (MolmoWeb2 9B).' }
    [pscustomobject]@{ Key = '7'; Name = 'Offline Demo (no key)'; EnvVar = ''; Spec = 'fake:demo'; Note = 'No key, no network; scripted steps, for dry runs only.' }
    [pscustomobject]@{ Key = '8'; Name = 'OpenRouter free models'; EnvVar = 'OPENROUTER_API_KEY'; Spec = 'openrouter:openrouter/free'; Note = 'Uses the OpenRouter key (or keeps a saved one). Free Models Router: $0, no credits spent; the free pools can be rate-limited at busy times.' }
)

function Read-HiddenText {
    param([string]$Prompt)
    $secure = Read-Host -Prompt $Prompt -AsSecureString
    if ($null -eq $secure) { return '' }
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

Write-Host ''
Write-Host 'Freefall model setup' -ForegroundColor Cyan
Write-Host '===================='
Write-Host 'Choose the planner model. A hosted model sees your screen while a task runs;'
Write-Host 'frames go only to the provider you pick. Everything else stays on this PC.'
Write-Host ''
foreach ($item in $providers) {
    Write-Host ("  {0}) {1}" -f $item.Key, $item.Name)
    Write-Host ("       {0}" -f $item.Note) -ForegroundColor DarkGray
}
Write-Host ''

$selected = $null
while ($null -eq $selected) {
    $answer = (Read-Host 'Choice [1-8, Enter = 1]').Trim()
    if ($answer -eq '') { $answer = '1' }
    $selected = $providers | Where-Object { $_.Key -eq $answer } | Select-Object -First 1
    if ($null -eq $selected) { Write-Host 'Please type a number from 1 to 8.' -ForegroundColor Yellow }
}
$p = $selected
Write-Host ''
Write-Host ("Selected: {0}  ->  {1}" -f $p.Name, $p.Spec) -ForegroundColor Cyan

if ($p.EnvVar -ne '') {
    $existing = [Environment]::GetEnvironmentVariable($p.EnvVar, 'User')
    while ($true) {
        if ($existing) {
            $key = (Read-HiddenText ("Paste the API key for {0} (hidden; press Enter to keep the saved key): " -f $p.Name)).Trim()
        } else {
            $key = (Read-HiddenText ("Paste the API key for {0} (hidden input, then Enter): " -f $p.Name)).Trim()
        }
        if ($key -eq '' -and $existing) {
            $key = $existing
            Write-Host ("Keeping the saved {0}." -f $p.EnvVar) -ForegroundColor DarkGray
            break
        }
        if ($key -eq '') {
            Write-Host 'Nothing entered. Try again, or press Ctrl+C to cancel.' -ForegroundColor Yellow
            continue
        }
        if ($key -match '\s') {
            Write-Host 'That key contains a space or line break. Copy it again from the provider dashboard.' -ForegroundColor Yellow
            continue
        }
        break
    }
    [Environment]::SetEnvironmentVariable($p.EnvVar, $key, 'User')
    [Environment]::SetEnvironmentVariable($p.EnvVar, $key, 'Process')
    if ($key -ne $existing) {
        Write-Host ("Saved {0} as a user environment variable (not written to the config file or any log)." -f $p.EnvVar) -ForegroundColor Green
    } else {
        Write-Host ("{0} is already saved; keeping it." -f $p.EnvVar) -ForegroundColor Green
    }
}

$configDir = Join-Path $env:USERPROFILE '.config\freefall'
New-Item -ItemType Directory -Force -Path $configDir | Out-Null
$configPath = Join-Path $configDir 'config.toml'
if (Test-Path -LiteralPath $configPath) {
    Copy-Item -LiteralPath $configPath -Destination ($configPath + '.bak') -Force
    Write-Host ("Previous config backed up to {0}.bak" -f $configPath) -ForegroundColor DarkGray
}
$stamp = Get-Date -Format 'yyyy-MM-dd HH:mm'
$toml = @(
    '# Freefall brain settings for this Windows account.'
    ("# Written by Set-FreefallKey.cmd on {0}. Re-run that script to change provider or key." -f $stamp)
    '# Reference: https://github.com/walidboulanouar/freefall#readme'
    ''
    '# Planner model (vendor:model). Override for one run with: freefall run --provider <spec>'
    ('provider = "{0}"' -f $p.Spec)
    ''
    '# Quick yes/no judgments use the offline checker (no key needed).'
    '# Confirmations before sending, deleting or paying still apply.'
    'decider = "local"'
    ''
    '# Voice (push to talk) needs a speech-to-text key; text tasks do not.'
    '# stt = "openai:gpt-4o-mini-transcribe"'
    ''
) -join "`r`n"
[IO.File]::WriteAllText($configPath, $toml, (New-Object System.Text.UTF8Encoding($false)))
Write-Host ("Wrote {0}" -f $configPath) -ForegroundColor Green
Write-Host ''

if ($p.EnvVar -ne '') {
    $test = (Read-Host 'Send a tiny test request now to check the key? May cost a fraction of a cent [Y/n]').Trim()
    if ($test -eq '' -or $test -match '^[Yy]') {
        Write-Host 'Testing (a few seconds)...' -ForegroundColor DarkGray
        $env:PYTHONIOENCODING = 'utf-8'
        $lines = @(& $python -I -B -m freefall.cli doctor --ping --ping-spec $p.Spec 2>&1 | ForEach-Object { "$_" })
        $inPing = $false
        $printed = $false
        foreach ($line in $lines) {
            if ($line -match '^\s*Ping \(') { $inPing = $true }
            if ($inPing) {
                if ($line.Trim() -eq '') { if ($printed) { break } else { continue } }
                Write-Host $line
                $printed = $true
            }
        }
        if (-not $printed) {
            Write-Host 'Could not read the ping result. A text ping only proves the key works, not that the model can read images. Run "freefall doctor" to inspect the setup.' -ForegroundColor Yellow
        }
    }
}

Write-Host ''
Write-Host 'Done. Try it in any terminal:' -ForegroundColor Cyan
Write-Host '  freefall doctor'
Write-Host '  freefall run --text "Click the Windows Start button"'
Write-Host 'Dry-run is the default: it plans every step and shows what it would do, and clicks nothing.'
