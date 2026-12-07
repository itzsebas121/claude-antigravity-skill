<#
.SYNOPSIS
  Delega una tarea a un modelo de Google Antigravity (Gemini, Claude...) vía Antigravity CLI (`agy -p`).
  Delegates a task to a Google Antigravity model through the Antigravity CLI (`agy -p`).

.DESCRIPTION
  Ejecuta agy en modo headless dentro de -WorkDir, con permisos de terminal acotados por una regla
  regex que solo vive durante esta llamada (no toca tu settings.json). Al terminar devuelve:
  estado, conversation_id, la respuesta del modelo, comandos denegados, cambios en disco y,
  si pasas -Verify, el resultado de volver a correr tu comando de verificación.

  Códigos de salida / exit codes:
    0   tarea terminada (y verificación OK si se pidió)
    1   agy falló o el estado no es SUCCESS
    2   error de uso (falta prompt, no se encontró agy)
    10  agy terminó pero -Verify falló

.EXAMPLE
  pwsh -NoProfile -File agy-delegate.ps1 -WorkDir D:\code\app -Prompt "Agrega slugify() en src/utils.js con tests" -Verify "npm test"
.EXAMPLE
  pwsh -NoProfile -File agy-delegate.ps1 -WorkDir . -PromptFile tarea.md -Model gemini-4-carbon-high -TimeoutMin 40
.EXAMPLE
  pwsh -NoProfile -File agy-delegate.ps1 -WorkDir . -Conversation <id> -Prompt "El test X falla con: ... corrígelo"
#>
#Requires -Version 7
[CmdletBinding()]
param(
  [string]$Prompt,
  [string]$PromptFile,
  [string]$WorkDir = (Get-Location).Path,
  [string]$Model = 'gemini-4-neon-high',
  [ValidateSet('accept-edits', 'auto', 'plan')]
  [string]$Mode = 'accept-edits',
  [int]$TimeoutMin = 20,
  [string]$Conversation,
  [string]$Verify,
  [int]$VerifyTimeoutMin = 10,
  [string[]]$AllowCommands = @('node', 'npm', 'npx', 'pnpm', 'yarn', 'bun', 'deno',
    'python', 'python3', 'py', 'pip', 'pytest', 'uv',
    'git status', 'git diff', 'git log', 'git show',
    'dotnet', 'go', 'cargo', 'rustc', 'tsc', 'eslint', 'prettier', 'vitest', 'jest',
    # solo lectura (PowerShell / Windows): los modelos los usan para explorar el proyecto
    'Get-ChildItem', 'Get-Content', 'Get-Location', 'Get-Item', 'Test-Path', 'Select-String',
    'Resolve-Path', 'Measure-Object', 'ls', 'dir', 'cat', 'type', 'pwd', 'tree', 'findstr', 'where.exe'),
  [ValidateSet('es', 'en')]
  [string]$Lang = 'es',
  [switch]$SkipPermissions,
  [switch]$Sandbox
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$T = @{
  es = @{
    rules = @"
---
Reglas del orquestador:
- Trabaja solo dentro de este directorio: {0}
- Haz los cambios directamente en los archivos; no pidas confirmación.
- Al terminar responde con: (1) archivos creados/modificados, (2) qué hiciste en 2-5 viñetas, (3) cómo probarlo, (4) dudas o cosas que no pudiste hacer.
"@
    noAgy = 'No se encontró agy (Antigravity CLI). Ejecuta setup.ps1 (en la carpeta de esta skill) para instalarlo.'
    noPrompt = 'Falta -Prompt o -PromptFile.'
    dir = 'Directorio'; status = 'Estado'; conv = 'Conversación'; cont = '(usa -Conversation para continuar)'
    dur = 'Duración'; turns = 'turnos'; resp = 'Respuesta del modelo'
    empty = '(vacía: revisa stderr y los cambios en disco)'; raw = 'Salida cruda (no es JSON)'
    stderr = 'stderr (avisos / comandos denegados)'; changes = 'Cambios en disco'
    verify = 'Verificación'; vok = 'OK'; vfail = 'FALLÓ'; vtimeout = 'tiempo agotado'
  }
  en = @{
    rules = @"
---
Orchestrator rules:
- Work only inside this directory: {0}
- Edit the files directly; do not ask for confirmation.
- When done, reply with: (1) files created/modified, (2) what you did in 2-5 bullets, (3) how to test it, (4) open questions or anything you could not do.
"@
    noAgy = 'agy (Antigravity CLI) not found. Run setup.ps1 (in this skill folder) to install it.'
    noPrompt = 'Missing -Prompt or -PromptFile.'
    dir = 'Directory'; status = 'Status'; conv = 'Conversation'; cont = '(pass -Conversation to continue)'
    dur = 'Duration'; turns = 'turns'; resp = 'Model response'
    empty = '(empty: check stderr and the changes on disk)'; raw = 'Raw output (not JSON)'
    stderr = 'stderr (notices / denied commands)'; changes = 'Changes on disk'
    verify = 'Verification'; vok = 'OK'; vfail = 'FAILED'; vtimeout = 'timed out'
  }
}[$Lang]

# --- localizar agy ---------------------------------------------------------
$agy = (Get-Command agy -ErrorAction SilentlyContinue).Source
if (-not $agy -and $env:LOCALAPPDATA) {
  $cand = Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe'
  if (Test-Path $cand) { $agy = $cand }
}
if (-not $agy) { Write-Error $T.noAgy; exit 2 }

if ($PromptFile) { $Prompt = Get-Content -Raw -Encoding UTF8 $PromptFile }
if ([string]::IsNullOrWhiteSpace($Prompt)) { Write-Error $T.noPrompt; exit 2 }

if (-not (Test-Path -PathType Container $WorkDir)) { Write-Error "WorkDir not found: $WorkDir"; exit 2 }
$WorkDir = (Resolve-Path $WorkDir).Path
$fullPrompt = "$Prompt`n`n" + ($T.rules -f $WorkDir)

# --- logs --------------------------------------------------------------------
$logDir = Join-Path $HOME '.claude/antigravity/logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$errLog = Join-Path $logDir "$stamp.stderr.txt"
$outLog = Join-Path $logDir "$stamp.json"

# --- permisos acotados -------------------------------------------------------
# agy NO trata `command(node)` como prefijo (solo coincide el comando exacto), pero sí acepta
# `command(regex:...)`. Permitimos cada comando con cualquier argumento, excluyendo ; & | ` $
# para que no se pueda encadenar otro comando detrás de uno permitido.
$alts = ($AllowCommands | ForEach-Object { [regex]::Escape($_) -replace '\\ ', ' ' }) -join '|'
$settingsFile = Join-Path $logDir "$stamp.settings.json"
@{ permissions = @{ allow = @("command(regex:(?i)^($alts)( [^;&|``$]*)?$)") } } |
  ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 $settingsFile

$agyArgs = @('-p', $fullPrompt, '--model', $Model, '--mode', $Mode,
  '--output-format', 'json', '--print-timeout', "$($TimeoutMin)m", '--settings', $settingsFile)
if ($Conversation)    { $agyArgs += @('--conversation', $Conversation) }
if ($SkipPermissions) { $agyArgs += '--dangerously-skip-permissions' }
if ($Sandbox)         { $agyArgs += '--sandbox' }

# --- ejecutar ----------------------------------------------------------------
$before = Get-Date
$isGit = $false
Push-Location $WorkDir
try {
  git rev-parse --is-inside-work-tree 2>$null | Out-Null
  $isGit = ($LASTEXITCODE -eq 0)
  # stdin vacío: agy nunca se queda esperando entrada
  $raw = $null | & $agy @agyArgs 2> $errLog
  $exit = $LASTEXITCODE
} finally { Pop-Location }

$raw = ($raw | Out-String).Trim()
Set-Content -Encoding UTF8 $outLog $raw
try { $res = $raw | ConvertFrom-Json } catch { $res = $null }

# --- informe -----------------------------------------------------------------
"=== ANTIGRAVITY · $Model · $Mode ==="
"$($T.dir): $WorkDir"
"Exit code: $exit"
if ($res) {
  "$($T.status): $($res.status)"
  "$($T.conv): $($res.conversation_id)   $($T.cont)"
  "$($T.dur): $([math]::Round([double]$res.duration_seconds, 1)) s, $($T.turns): $($res.num_turns), tokens: $($res.usage.total_tokens)"
  if ($res.error) { "Error: $($res.error | ConvertTo-Json -Compress -Depth 5)" }
  ''
  "--- $($T.resp) ---"
  if ([string]::IsNullOrWhiteSpace($res.response)) { $T.empty } else { $res.response }
} else {
  "--- $($T.raw) ---"
  $raw
}

$stderr = if (Test-Path $errLog) { Get-Content -Raw $errLog } else { '' }
if ($stderr -and $stderr.Trim()) {
  ''
  "--- $($T.stderr) ---"
  ($stderr.Trim() -split "`n" | Select-Object -Last 30) -join "`n"
}

''
"--- $($T.changes) ---"
Push-Location $WorkDir
try {
  if ($isGit) {
    git status --short
    git diff --stat
  } else {
    Get-ChildItem -Recurse -File -ErrorAction SilentlyContinue |
      Where-Object { $_.LastWriteTime -ge $before -and $_.FullName -notmatch '[\\/](node_modules|\.git|__pycache__|\.venv)[\\/]' } |
      Select-Object -First 50 |
      ForEach-Object { '  ' + [IO.Path]::GetRelativePath($WorkDir, $_.FullName) }
  }
} finally { Pop-Location }

# --- verificación independiente ---------------------------------------------
$verifyFailed = $false
if ($Verify) {
  ''
  "--- $($T.verify): $Verify ---"
  $vOut = Join-Path $logDir "$stamp.verify.txt"
  $pwshExe = (Get-Process -Id $PID).Path
  $p = Start-Process -FilePath $pwshExe -ArgumentList @('-NoProfile', '-Command', $Verify) `
        -WorkingDirectory $WorkDir -NoNewWindow -PassThru `
        -RedirectStandardOutput $vOut -RedirectStandardError "$vOut.err"
  $null = $p.Handle  # sin esto ExitCode puede quedar vacío
  if (-not $p.WaitForExit($VerifyTimeoutMin * 60 * 1000)) {
    $p.Kill($true); $verifyFailed = $true
    "$($T.vfail) ($($T.vtimeout))"
  } else {
    $vStdout = Get-Content -Raw $vOut -ErrorAction SilentlyContinue
    $vStderr = Get-Content -Raw "$vOut.err" -ErrorAction SilentlyContinue
    $vText = "$vStdout$vStderr".Trim()
    ($vText -split "`n" | Select-Object -Last 40) -join "`n"
    if ($p.ExitCode -ne 0) { $verifyFailed = $true; "=> $($T.vfail) (exit $($p.ExitCode))" } else { "=> $($T.vok)" }
  }
}

''
"Log: $outLog"
if ($exit -ne 0 -or -not $res -or $res.status -ne 'SUCCESS') { exit 1 }
if ($verifyFailed) { exit 10 }
exit 0
