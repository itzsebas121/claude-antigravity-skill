<#
.SYNOPSIS
  Delega una tarea a un modelo de Google Antigravity vía `agy -p` y devuelve un informe compacto y verificado.
  Delegates a task to a Google Antigravity model through `agy -p` and returns a compact, verified report.

.DESCRIPTION
  - Elige el modelo por tipo de tarea (-Kind) y lo valida contra `agy models`.
  - Revisa la cuota antes de gastar (agy usage --json, 0 tokens).
  - Permisos acotados solo para esta llamada: regex de comandos permitidos sin encadenar + deny de carpetas de credenciales.
  - Obliga a un informe JSON (report.schema.json) y lo contrasta con los cambios reales en disco.
  - Si un comando denegado vacía la respuesta, recupera el informe con un turno extra sin herramientas.
  - Re-ejecuta tu comando de verificación (-Verify) por su cuenta.
  - Imprime un resumen corto; todo lo demás queda en la carpeta de la ejecución.

  Códigos de salida / exit codes:
    0  OK               5  sin cuota / quota exhausted
    1  error de agy     6  tiempo agotado / timeout
    2  error de uso     7  el modelo reporta partial o blocked
    3  denegado         10 -Verify falló
    4  autenticación

.EXAMPLE
  pwsh -NoProfile -File agy-delegate.ps1 -WorkDir D:\code\app -Kind code -Prompt "Agrega slugify() en src/utils.js con tests" -Verify "npm test"
.EXAMPLE
  pwsh -NoProfile -File agy-delegate.ps1 -WorkDir . -Kind review -ReadOnly -Context "git diff" -Prompt "Revisa este diff"
.EXAMPLE
  pwsh -NoProfile -File agy-delegate.ps1 -WorkDir . -Continue -Prompt "El test X falla con: ... corrígelo"
.EXAMPLE
  pwsh -NoProfile -File agy-delegate.ps1 -Stats
#>
#Requires -Version 7
[CmdletBinding(PositionalBinding = $false)]
param(
  [string]$Prompt,
  [string]$PromptFile,
  [string]$WorkDir = (Get-Location).Path,
  [ValidateSet('quick', 'code', 'hard', 'refactor', 'review', 'research', 'plan')]
  [string]$Kind = 'code',
  [string]$Model,
  [string]$Verify,
  [int]$VerifyTimeoutMin = 10,
  [string[]]$Context,
  [switch]$ReadOnly,
  [switch]$Continue,
  [string]$Conversation,
  [int]$TimeoutMin = 9,
  [string[]]$AllowCommands,
  [string[]]$AddAllow,
  [int]$MaxChars = 4000,
  [ValidateSet('line', 'short', 'full', '')]
  [string]$Report = '',
  [switch]$Full,
  [switch]$NoRecover,
  [switch]$SkipQuotaCheck,
  [ValidateSet('es', 'en', '')]
  [string]$Lang = '',
  [switch]$SkipPermissions,
  [switch]$Sandbox,
  [switch]$Stats,
  [switch]$Models,
  [switch]$Hook,
  [switch]$Refresh,
  [string[]]$Set
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
function Write-Fail([string]$m) { [Console]::Error.WriteLine($m) }

# ---------------------------------------------------------------------------
# Configuración
# ---------------------------------------------------------------------------
$State = Join-Path $HOME '.claude/antigravity'
$Cache = Join-Path $State 'cache'
$Runs  = Join-Path $State 'runs'
$UsageLog = Join-Path $State 'usage.jsonl'
$ConfigFile = Join-Path $State 'config.json'
New-Item -ItemType Directory -Force $Cache, $Runs | Out-Null

# Preferencias persistentes: -Set report=line, -Set lang=en, -Set auto=off
$Defaults = [ordered]@{ report = 'short'; lang = 'es'; auto = 'on' }
$Allowed = @{ report = 'line', 'short', 'full'; lang = 'es', 'en'; auto = 'on', 'off' }
$Cfg = [ordered]@{}
foreach ($k in $Defaults.Keys) { $Cfg[$k] = $Defaults[$k] }
if (Test-Path $ConfigFile) {
  try { (Get-Content -Raw $ConfigFile | ConvertFrom-Json).PSObject.Properties | ForEach-Object { if ($Defaults.Contains($_.Name)) { $Cfg[$_.Name] = "$($_.Value)" } } } catch { }
}
if ($Set) {
  foreach ($kv in ($Set -split ",")) {
    $k, $v = ($kv -split '=', 2) | ForEach-Object { $_.Trim().ToLowerInvariant() }
    if (-not $Allowed.ContainsKey($k) -or $v -notin $Allowed[$k]) {
      Write-Fail "-Set $kv : valid: $(($Allowed.Keys | ForEach-Object { "$_=$($Allowed[$_] -join '|')" }) -join ', ')"; exit 2
    }
    $Cfg[$k] = $v
  }
  $Cfg | ConvertTo-Json | Set-Content -Encoding UTF8 $ConfigFile
  ($Cfg.Keys | ForEach-Object { "$_=$($Cfg[$_])" }) -join ' · '
  exit 0
}
if (-not $Lang) { $Lang = $Cfg.lang }
if ($Full) { $Report = 'full' }
if (-not $Report) { $Report = $Cfg.report }

# Escalera de modelos por tipo de tarea. `*` = versión: se elige la más nueva que exista en `agy models`,
# así un gemini-5-neon-high nuevo se usa sin tocar el script. Se usa el primer escalón disponible.
# (idea: routing por tipo con fallback — davdittrich/delegate-agy, csalhuaa/agy-delegate, yuting0624)
$Ladders = [ordered]@{
  quick    = 'gemini-*-hydrogen-medium', 'gemini-*-hydrogen-high', 'gemini-*-neon-low'
  code     = 'gemini-*-neon-high', 'gemini-*-neon-medium', 'gemini-*-carbon-medium', 'gemini-*-hydrogen-high'
  hard     = 'gemini-*-neon-xhigh', 'gemini-*-neon-high', 'gemini-*-carbon-high'
  refactor = 'gemini-*-carbon-high', 'gemini-*-neon-high', 'gemini-*-carbon-medium'
  review   = 'gemini-*-carbon-high', 'gemini-*-neon-high', 'gemini-*-neon-medium'
  research = 'gemini-*-hydrogen-high', 'gemini-*-neon-medium', 'gemini-*-hydrogen-medium'
  plan     = 'gemini-pro-orchestrator-neon', 'gemini-*-neon-high'
}

$DefaultAllow = @(
  'node', 'npm', 'npx', 'pnpm', 'yarn', 'bun', 'deno',
  'python', 'python3', 'py', 'pip', 'pytest', 'uv',
  'git status', 'git diff', 'git log', 'git show',
  'dotnet', 'go', 'cargo', 'rustc', 'tsc', 'eslint', 'prettier', 'vitest', 'jest')
$ReadOnlyAllow = @(
  'Get-ChildItem', 'Get-Content', 'Get-Location', 'Get-Item', 'Test-Path', 'Select-String',
  'Resolve-Path', 'Measure-Object', 'ls', 'dir', 'cat', 'type', 'pwd', 'tree', 'findstr', 'where.exe',
  'git status', 'git diff', 'git log', 'git show')

# Carpetas de credenciales que el modelo nunca puede leer (idea: csalhuaa/agy-delegate profiles.json)
$DenyRead = @('.ssh', '.aws', '.azure', '.gnupg', '.kube', '.docker', 'AppData/Roaming/gcloud', 'AppData/Roaming/GitHub CLI') |
  ForEach-Object { ((Join-Path $HOME $_) -replace '\\', '/') }

$T = @{
  es = @{
    noAgy = 'No se encontró agy. Ejecuta setup.ps1 (en la carpeta de esta skill).'
    noPrompt = 'Falta -Prompt o -PromptFile.'
    noDir = 'No existe -WorkDir'
    badModel = 'El modelo no está disponible en tu plan'
    avail = 'Disponibles'
    quotaOut = 'Sin cuota para este grupo de modelos hasta'
    quotaTry = 'Prueba un modelo del otro grupo'
    quotaLow = 'Cuota baja'
    recovering = 'Comandos denegados vaciaron la respuesta; recuperando el informe (1 turno sin herramientas)...'
    verdict = 'VEREDICTO'; summary = 'Resumen'; files = 'Archivos'; reported = 'reportados'; real = 'reales'
    notReported = 'cambiados pero NO reportados'; notFound = 'reportados pero sin cambios'
    testsTouched = 'AVISO: modificó archivos de tests, revisa que no haya relajado los tests'
    verification = 'Verificación del modelo'; unc = 'Incertidumbres'; denied = 'Denegado'
    verify = 'Verificación propia'; ok = 'OK'; fail = 'FALLÓ'; timeout = 'tiempo agotado'
    detail = 'Detalle'; fullHint = 'respuesta completa en'
    rules = @"
---
Reglas del orquestador (obligatorias):
- Directorio de trabajo: {0}. No toques nada fuera de él. Ejecuta cada comando de terminal con ese directorio como cwd.
- Ejecuta la tarea ahora; no pidas confirmación ni te quedes en un plan.
- Comandos de terminal permitidos (cualquier otro se deniega y DESCARTA tu respuesta, no lo intentes): {1}
- Un comando por llamada: sin encadenar (; && ||), sin pipes, sin redirecciones, sin cd, sin node -e / python -c, sin servidores, sin modo watch, sin tareas en segundo plano.
- Si el mismo comando falla igual 3 veces, para y repórtalo.
- No modifiques ni relajes tests para que pasen, ni simules dependencias; si no puedes, dilo en uncertainties.
- Completa el informe JSON con honestidad: files_changed con rutas relativas al directorio de trabajo.
"@
  }
  en = @{
    noAgy = 'agy not found. Run setup.ps1 (in this skill folder).'
    noPrompt = 'Missing -Prompt or -PromptFile.'
    noDir = '-WorkDir does not exist'
    badModel = 'Model not available on your plan'
    avail = 'Available'
    quotaOut = 'No quota left for this model group until'
    quotaTry = 'Try a model from the other group'
    quotaLow = 'Low quota'
    recovering = 'Denied commands emptied the response; recovering the report (1 turn, no tools)...'
    verdict = 'VERDICT'; summary = 'Summary'; files = 'Files'; reported = 'reported'; real = 'actual'
    notReported = 'changed but NOT reported'; notFound = 'reported but unchanged'
    testsTouched = 'WARNING: test files were modified; check the tests were not weakened'
    verification = 'Model verification'; unc = 'Uncertainties'; denied = 'Denied'
    verify = 'Own verification'; ok = 'OK'; fail = 'FAILED'; timeout = 'timed out'
    detail = 'Detail'; fullHint = 'full response in'
    rules = @"
---
Orchestrator rules (mandatory):
- Working directory: {0}. Do not touch anything outside it. Run every terminal command with that directory as its cwd.
- Do the task now; do not ask for confirmation or stop at a plan.
- Allowed terminal commands (anything else is denied and DISCARDS your answer, do not try): {1}
- One command per call: no chaining (; && ||), no pipes, no redirects, no cd, no node -e / python -c, no servers, no watch mode, no background tasks.
- If the same command fails the same way 3 times, stop and report it.
- Do not modify or weaken tests to make them pass, and do not stub dependencies; if you cannot, say so in uncertainties.
- Fill the JSON report honestly: files_changed relative to the working directory.
"@
  }
}[$Lang]

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------
function Find-Agy {
  $c = Get-Command agy -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  $p = Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe'
  if ($env:LOCALAPPDATA -and (Test-Path $p)) { return $p }
  return $null
}

# Ejecuta un proceso con stdin cerrado, salida capturada y límite de tiempo que mata el árbol completo.
# (ideas: stdin cerrado — markfulton; taskkill /T por que agy ignora SIGTERM — csalhuaa, andreilungeanu)
function Invoke-Native([string]$Exe, [string[]]$ArgList, [string]$Cwd, [int]$TimeoutSec) {
  $psi = [Diagnostics.ProcessStartInfo]::new($Exe)
  foreach ($a in $ArgList) { $psi.ArgumentList.Add($a) }
  $psi.WorkingDirectory = $Cwd
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
  $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
  $p = [Diagnostics.Process]::Start($psi)
  $p.StandardInput.Close()
  $o = $p.StandardOutput.ReadToEndAsync()
  $e = $p.StandardError.ReadToEndAsync()
  $timedOut = -not $p.WaitForExit([Math]::Max(1, $TimeoutSec) * 1000)
  if ($timedOut) {
    & taskkill.exe /PID $p.Id /T /F *> $null
    $null = $p.WaitForExit(10000)
  } else { $p.WaitForExit() }
  [pscustomobject]@{ Exit = $(if ($timedOut) { 124 } else { $p.ExitCode }); Out = $o.Result; Err = $e.Result; TimedOut = $timedOut }
}

function ConvertFrom-AgyJson([string]$text) {
  if (-not $text) { return $null }
  $line = ($text -split "`r?`n" | Where-Object { $_.TrimStart().StartsWith('{') } | Select-Object -Last 1)
  if (-not $line) { return $null }
  try { return $line | ConvertFrom-Json -Depth 20 } catch { return $null }
}

function Get-Cached([string]$name, [int]$maxAgeMin, [scriptblock]$producer) {
  $f = Join-Path $Cache $name
  if (-not $script:Refresh -and (Test-Path $f) -and ((Get-Date) - (Get-Item $f).LastWriteTime).TotalMinutes -lt $maxAgeMin) {
    return Get-Content -Raw $f
  }
  $v = & $producer
  if ($v) { Set-Content -NoNewline -Encoding UTF8 $f $v }
  return $v
}

# Modelos disponibles, cache 60 min (idea: davdittrich/delegate-agy, unlikelyzero/agy-companion)
function Get-AgyModels {
  $raw = Get-Cached 'models.txt' 60 {
    $r = Invoke-Native $script:agy @('models') $HOME 90
    if ($r.Exit -eq 0) { $r.Out } else { $null }
  }
  if (-not $raw) { return @() }
  @($raw -split "`r?`n" | Where-Object { $_ -match "^\S+\t" } | ForEach-Object { ($_ -split "`t")[0] })
}

# Primer escalón disponible; `*` toma la versión más nueva (gemini-5-* antes que gemini-4-*).
function Resolve-Ladder([string]$kind, [string[]]$avail) {
  foreach ($pat in $Ladders[$kind]) {
    if ($avail.Count -eq 0) { return ($pat -replace '\*', '4') }
    $hit = $avail | Where-Object { $_ -like $pat } |
      Sort-Object { if ($_ -match '^[a-z]+-(\d+(?:\.\d+)?)-') { [double]$Matches[1] } else { 0 } } -Descending |
      Select-Object -First 1
    if ($hit) { return $hit }
  }
  return ($avail | Where-Object { $_ -like 'gemini-*' } | Select-Object -First 1)
}

# Catálogo compacto: modelos de agy agrupados por familia + cuota + subagentes de Claude.
function Get-Catalog([string[]]$avail) {
  $groups = [ordered]@{}
  foreach ($m in $avail) {
    if ($m -match '^(.+)-(low|medium|high|xhigh)$') { $b = $Matches[1]; $e = $Matches[2] } else { $b = $m; $e = '' }
    if (-not $groups.Contains($b)) { $groups[$b] = [Collections.Generic.List[string]]::new() }
    if ($e) { $groups[$b].Add($e) }
  }
  $fam = $groups.Keys | ForEach-Object { if ($groups[$_].Count) { "$_-{$($groups[$_] -join ',')}" } else { $_ } }
  $q = if ($SkipQuotaCheck) { $null } else { Get-AgyQuota }
  $qt = if ($q) {
    ('gemini', '3p' | ForEach-Object { $g = $_; "${g} " + (('5h', 'weekly' | ForEach-Object { $b = $q["$g-$_"]; if ($b) { "$_ $([math]::Round($b.remaining_fraction*100))%" } }) -join '/') }) -join ' · '
  } else { 'n/a' }
  $route = ($Ladders.Keys | ForEach-Object { "$_=$(Resolve-Ladder $_ $avail)" }) -join ' '
  @(
    "Antigravity models (agy, live): $($fam -join ' ')"
    "Quota left: $qt"
    "-Kind -> model now: $route"
    'Claude subagents (Agent tool `model`; aliases always map to the newest): haiku, sonnet, opus, fable'
  ) -join "`n"
}

# Cuota sin gastar tokens, cache 5 min (idea: liangle902, csalhuaa, GerardoFC8, jacob-bd)
function Get-AgyQuota {
  $raw = Get-Cached 'usage.json' 5 {
    $r = Invoke-Native $script:agy @('usage', '--json') $HOME 60
    if ($r.Exit -eq 0) { $r.Out } else { $null }
  }
  $j = ConvertFrom-AgyJson $raw
  if (-not $j -or -not $j.command.data.groups) { return $null }
  $out = @{}
  foreach ($g in $j.command.data.groups) {
    foreach ($b in $g.buckets) { $out[$b.id] = $b }
  }
  return $out
}

function Get-QuotaGroup([string]$m) { if ($m -match '^(claude|gpt)-') { '3p' } else { 'gemini' } }

function Get-Snapshot([string]$dir, [bool]$git) {
  $snap = @{}
  if ($git) {
    $lines = git -C $dir -c core.quotepath=false status --porcelain=v1 -uall 2>$null
    foreach ($l in $lines) {
      $path = $l.Substring(3).Trim('"')
      if ($path -match ' -> ') { $path = ($path -split ' -> ')[1] }
      $full = Join-Path $dir $path
      $stamp = if (Test-Path -PathType Leaf $full) { (Get-Item $full).LastWriteTimeUtc.Ticks } else { 0 }
      $snap[$path -replace '\\', '/'] = "$($l.Substring(0,2))|$stamp"
    }
  } else {
    Get-ChildItem $dir -Recurse -File -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -notmatch '[\\/](node_modules|\.git|__pycache__|\.venv|dist|build)[\\/]' } |
      ForEach-Object { $snap[([IO.Path]::GetRelativePath($dir, $_.FullName) -replace '\\', '/')] = "$($_.LastWriteTimeUtc.Ticks)" }
  }
  return $snap
}

function Get-DeniedDetails([string]$cid) {
  # Lista exacta de lo denegado, leída del transcript de agy (mejor esfuerzo; formato interno).
  if (-not $cid) { return @() }
  $t = Join-Path $HOME ".gemini/antigravity-cli/brain/$cid/.system_generated/logs/transcript.jsonl"
  if (-not (Test-Path $t)) { return @() }
  $found = Select-String -Path $t -Pattern 'permission check failed for ([^:]{1,300}):' -AllMatches -ErrorAction SilentlyContinue |
    ForEach-Object { $_.Matches } | ForEach-Object { $_.Groups[1].Value -replace '\\"', '"' }
  return @($found | Select-Object -Unique)
}

function Write-Truncated([string]$text, [int]$max) {
  if ($text.Length -le $max) { return $text }
  return $text.Substring(0, $max) + "`n[...]"
}

# ---------------------------------------------------------------------------
# -Stats: resumen del historial de ejecuciones (idea: csalhuaa stats, MehmetCil04 agy-usage.py)
# ---------------------------------------------------------------------------
if ($Stats) {
  if (-not (Test-Path $UsageLog)) { 'Sin ejecuciones registradas.'; exit 0 }
  Get-Content $UsageLog | ForEach-Object { try { $_ | ConvertFrom-Json } catch { } } |
    Group-Object model | ForEach-Object {
      $ok = @($_.Group | Where-Object exit -eq 0).Count
      [pscustomobject]@{
        model  = $_.Name
        runs   = $_.Count
        ok_pct = [int][math]::Round(100 * $ok / $_.Count)
        avg_s  = [int][math]::Round(($_.Group | Measure-Object secs -Average).Average)
        avg_tk = [int][math]::Round(($_.Group | Measure-Object tokens -Average).Average)
      }
    } | Sort-Object runs -Descending | Format-Table -AutoSize | Out-String -Width 120
  exit 0
}

$agy = Find-Agy

# ---------------------------------------------------------------------------
# -Models: catálogo vivo · -Hook: política de delegación + catálogo (hook SessionStart de Claude Code)
# ---------------------------------------------------------------------------
if ($Models -or $Hook) {
  if ($Hook -and $Cfg.auto -eq 'off') { exit 0 }
  $cat = if ($agy) { Get-Catalog (Get-AgyModels) } else { 'Antigravity: agy not installed (run setup.ps1). Use Claude subagents only: haiku, sonnet, opus, fable.' }
  if ($Models) { $cat; exit 0 }
  $self = ($PSCommandPath -replace '\\', '/')
  @"
[antigravity] Delegation is ON by default: choose the executor yourself; the user does not need to name a model.
- Trivial (one small edit, a question, one command): do it yourself.
- Find or read code across many files: Agent tool, Explore, model haiku.
- Implement a feature or fix, write tests, boilerplate, migrations: antigravity skill, -Kind code (hard = tricky logic, quick = small mechanical edits).
- Large refactor: -Kind refactor. Second opinion on your changes: -Kind review -Context "git diff". Docs or API research: -Kind research.
- Architecture, unclear requirements, security-sensitive code, and checking every delegated diff: you.
- Antigravity out of quota (exit 5) or unavailable: Agent tool with model sonnet (code) or haiku (mechanical).
- Tell the user in one line who you delegated to. Run: pwsh -NoProfile -File "$self" -WorkDir <abs> -Kind <kind> -Prompt "<brief>" -Verify "<test cmd>"
- Report is '$($Cfg.report)' (-Report line = one line, full report only on failure). The user can say "no delegues" or run -Set auto=off.
$cat
"@
  exit 0
}

# ---------------------------------------------------------------------------
# Validación
# ---------------------------------------------------------------------------
if (-not $agy) { Write-Fail $T.noAgy; exit 2 }
if ($PromptFile) { $Prompt = Get-Content -Raw -Encoding UTF8 $PromptFile }
if ([string]::IsNullOrWhiteSpace($Prompt)) { Write-Fail $T.noPrompt; exit 2 }
if (-not (Test-Path -PathType Container $WorkDir)) { Write-Fail "$($T.noDir): $WorkDir"; exit 2 }
$WorkDir = (Resolve-Path $WorkDir).Path
if ($Kind -in 'review', 'research') { $ReadOnly = $true }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$RunDir = Join-Path $Runs $stamp
New-Item -ItemType Directory -Force $RunDir | Out-Null

# Modelo
$available = Get-AgyModels
if ($Model) {
  if ($available.Count -gt 0 -and $Model -notin $available) {
    Write-Fail "$($T.badModel): $Model. $($T.avail): $(($available | Where-Object { $_ -like 'gemini-*' }) -join ', ')"
    exit 2
  }
} else {
  $Model = Resolve-Ladder $Kind $available
  if (-not $Model) { $Model = 'gemini-4-neon-high' }
}

# Cuota
$warnings = @()
if (-not $SkipQuotaCheck) {
  $q = Get-AgyQuota
  if ($q) {
    $grp = Get-QuotaGroup $Model
    $mine = $q.Values | Where-Object { $_.id -like "$grp-*" }
    $low = $mine | Sort-Object remaining_fraction | Select-Object -First 1
    if ($low -and $low.remaining_fraction -le 0) {
      $other = if ($grp -eq 'gemini') { '3p' } else { 'gemini' }
      $otherLeft = ($q.Values | Where-Object { $_.id -like "$other-*" } | Measure-Object remaining_fraction -Minimum).Minimum
      "$($T.verdict): QUOTA (exit 5) · $Model"
      "$($T.quotaOut) $($low.reset_time) ($($low.id))."
      if ($otherLeft -gt 0) { "$($T.quotaTry) (${other}: $([math]::Round($otherLeft*100))%)." }
      exit 5
    }
    if ($low -and $low.remaining_fraction -lt 0.10) {
      $warnings += "$($T.quotaLow): $($low.id) $([math]::Round($low.remaining_fraction*100))% (reset $($low.reset_time))"
    }
  }
}

# Conversación a continuar (por WorkDir; nunca `agy -c`, que toma la última global — nawatw)
$convKey = [BitConverter]::ToString([Security.Cryptography.SHA1]::HashData([Text.Encoding]::UTF8.GetBytes($WorkDir.ToLowerInvariant()))).Replace('-', '').Substring(0, 16)
$convFile = Join-Path $Cache "conv-$convKey.txt"
if ($Continue -and -not $Conversation -and (Test-Path $convFile)) { $Conversation = (Get-Content -Raw $convFile).Trim() }

# Permisos de esta llamada
# Desde `pwsh -File`, -AddAllow 'a','b' llega como un solo texto "a,b": separar por comas.
if ($AllowCommands) { $AllowCommands = @($AllowCommands -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
if ($AddAllow) { $AddAllow = @($AddAllow -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
$allowList = if ($AllowCommands) { $AllowCommands } elseif ($ReadOnly) { $ReadOnlyAllow } else { $DefaultAllow + $ReadOnlyAllow }
if ($AddAllow) { $allowList += $AddAllow }
$alts = ($allowList | Select-Object -Unique | ForEach-Object { [regex]::Escape($_) -replace '\\ ', ' ' }) -join '|'
$perm = @{
  allow = @("command(regex:(?i)^($alts)( [^;&|``$<>]*)?$)")
  deny  = @($DenyRead | ForEach-Object { "read_file($_)" })
}
if ($ReadOnly) { $perm.deny += 'write_file(*)', 'edit_file(*)' }
$settingsFile = Join-Path $RunDir 'settings.json'
@{ permissions = $perm } | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 $settingsFile

# Contexto pre-capturado a archivos (idea: delphium226 --context + --add-dir)
$needRunDir = $false
$ctxNote = ''
$i = 0
foreach ($c in $Context) {
  $i++
  $cf = Join-Path $RunDir "context-$i.txt"
  $r = Invoke-Native (Get-Process -Id $PID).Path @('-NoProfile', '-Command', $c) $WorkDir 120
  Set-Content -Encoding UTF8 $cf ("# $c`n" + $r.Out + $r.Err)
  $ctxNote += "`n- $c -> $cf"
  $needRunDir = $true
}

# Prompt
$fullPrompt = $Prompt
if ($ctxNote) { $fullPrompt += "`n`nContexto adjunto (léelo con read_file):$ctxNote" }
if ($ReadOnly) { $fullPrompt += "`n`nTarea de SOLO LECTURA: no crees ni modifiques archivos." }
$fullPrompt += "`n`n" + ($T.rules -f $WorkDir, (($allowList | Select-Object -Unique) -join ', '))
Set-Content -Encoding UTF8 (Join-Path $RunDir 'prompt.md') $fullPrompt
# Windows limita la línea de comandos a ~32k caracteres: los prompts largos van por archivo (delphium226)
$promptArg = $fullPrompt
if ($fullPrompt.Length -gt 20000) {
  $needRunDir = $true
  $promptArg = "Read your complete task from the file $(Join-Path $RunDir 'prompt.md') and follow it exactly."
}

$schemaFile = Join-Path $PSScriptRoot 'report.schema.json'
function New-AgyArgs([string]$text, [string]$conv) {
  $a = @('-p', $text, '--model', $Model, '--mode', 'accept-edits', '--output-format', 'json',
    '--print-timeout', "$([Math]::Max(1, $TimeoutMin * 60 - 30))s", '--settings', $settingsFile,
    '--json-schema', $schemaFile, '--disable-slash-commands')
  # --add-dir solo cuando el modelo debe leer archivos de la ejecución: agy puede tomar ese
  # directorio como cwd de los comandos (visto en agy 1.5.25), y los comandos deben correr en -WorkDir.
  if ($script:needRunDir) { $a += @('--add-dir', $RunDir) }
  if ($conv) { $a += @('--conversation', $conv) }
  if ($SkipPermissions) { $a += '--dangerously-skip-permissions' }
  if ($Sandbox) { $a += '--sandbox' }
  return $a
}

# ---------------------------------------------------------------------------
# Ejecución
# ---------------------------------------------------------------------------
$isGit = $false
git -C $WorkDir rev-parse --is-inside-work-tree *> $null
if ($LASTEXITCODE -eq 0) { $isGit = $true }
$before = Get-Snapshot $WorkDir $isGit
$headBefore = if ($isGit) { git -C $WorkDir rev-parse HEAD 2>$null } else { $null }
$sw = [Diagnostics.Stopwatch]::StartNew()

$r = Invoke-Native $agy (New-AgyArgs $promptArg $Conversation) $WorkDir ($TimeoutMin * 60 + 60)
Set-Content -Encoding UTF8 (Join-Path $RunDir 'stdout.json') $r.Out
Set-Content -Encoding UTF8 (Join-Path $RunDir 'stderr.txt') $r.Err
$res = ConvertFrom-AgyJson $r.Out
$tokens = [int]($res.usage.total_tokens)
$cid = $res.conversation_id
$deniedDetails = Get-DeniedDetails $cid
$wasDenied = ($res.denied_actions -and @($res.denied_actions).Count -gt 0) -or ($r.Err -match 'auto-denied')

# Recuperación: un comando denegado descarta la respuesta entera (probado en agy 1.5.25)
# (idea: reanudar sin herramientas — SinanTufekci/antigravity-intern)
$recovered = $false
if ($res -and $res.status -eq 'SUCCESS' -and $wasDenied -and -not $res.structured_output -and -not $NoRecover -and $cid) {
  Write-Host $T.recovering
  $rp = 'Some of your tool calls were denied by policy; those denials are final, do not retry or rephrase them. Do not call any more tools. Give your final report now, based on what you already did, and list what you could not do in uncertainties.'
  $r2 = Invoke-Native $agy (New-AgyArgs $rp $cid) $WorkDir 360
  Set-Content -Encoding UTF8 (Join-Path $RunDir 'stdout.recover.json') $r2.Out
  $res2 = ConvertFrom-AgyJson $r2.Out
  if ($res2 -and $res2.structured_output) { $res = $res2; $recovered = $true }
  $tokens += [int]($res2.usage.total_tokens)
}
$secs = [math]::Round($sw.Elapsed.TotalSeconds)
if ($cid) { Set-Content -LiteralPath $convFile -Value $cid -NoNewline }

$after = Get-Snapshot $WorkDir $isGit
# Cambio real = contenido tocado (mtime), no cambio de estado en git: si el modelo solo hace commit
# de archivos que ya estaban modificados, no los cuenta como cambiados por él.
$mtimeNow = { param($p) $f = Join-Path $WorkDir $p; if (Test-Path -LiteralPath $f -PathType Leaf) { (Get-Item -LiteralPath $f).LastWriteTimeUtc.Ticks } else { 0 } }
$stampOf = { param($v) [long](("$v" -split '\|')[-1]) }
$candidates = @($before.Keys) + @($after.Keys)
$headAfter = if ($isGit) { git -C $WorkDir rev-parse HEAD 2>$null } else { $null }
if ($headBefore -and $headAfter -and $headBefore -ne $headAfter) {
  # Archivos que el modelo editó y además commiteó: ya no aparecen en `git status`.
  $candidates += @(git -C $WorkDir -c core.quotepath=false diff --name-only $headBefore $headAfter 2>$null)
}
$changed = @(foreach ($k in ($candidates | Where-Object { $_ } | Select-Object -Unique)) {
    if ($before.ContainsKey($k)) { if ((& $stampOf $before[$k]) -ne (& $mtimeNow $k)) { $k } } else { $k }
  }) | Sort-Object

# Veredicto (idea: no confiar en exit 0 — yuting0624, jacob-bd, nawatw, letya999)
$so = $res.structured_output
$allText = "$($r.Out)`n$($r.Err)"
$verdict = 'OK'; $code = 0
if ($r.TimedOut -or $allText -match 'print timeout after' -or $res.finished_reason -eq 'print_timeout') { $verdict = 'TIMEOUT'; $code = 6 }
elseif ($allText -match '(?i)authentication required|invalid_grant|not (logged|signed) in|UNAUTHENTICATED') { $verdict = 'AUTH'; $code = 4 }
elseif ($allText -match '(?i)RESOURCE_EXHAUSTED|quota exceeded|rate limit|error 429') { $verdict = 'QUOTA'; $code = 5 }
elseif (-not $res -or $res.status -ne 'SUCCESS') { $verdict = 'ERROR'; $code = 1 }
elseif (-not $so) { if ($wasDenied) { $verdict = 'DENIED'; $code = 3 } else { $verdict = 'EMPTY'; $code = 1 } }
elseif ($so.status -ne 'done') { $verdict = $so.status.ToUpper(); $code = 7 }

# Verificación propia (independiente del modelo)
$verifyLine = $null
if ($Verify -and $code -notin 2, 4, 5) {
  $vr = Invoke-Native (Get-Process -Id $PID).Path @('-NoProfile', '-Command', $Verify) $WorkDir ($VerifyTimeoutMin * 60)
  $vText = "$($vr.Out)$($vr.Err)".Trim()
  Set-Content -Encoding UTF8 (Join-Path $RunDir 'verify.txt') $vText
  if ($vr.TimedOut) { $verifyLine = "$($T.fail) ($($T.timeout))"; $code = 10; $verdict = 'VERIFY_FAILED' }
  elseif ($vr.Exit -ne 0) {
    $verifyLine = "$($T.fail) (exit $($vr.Exit))`n" + (($vText -split "`r?`n" | Select-Object -Last 25) -join "`n")
    $code = 10; $verdict = 'VERIFY_FAILED'
  } else {
    $verifyLine = "$($T.ok) · " + (($vText -split "`r?`n" | Where-Object { $_ -match '(?i)pass|fail|ok|error|tests?' } | Select-Object -Last 3) -join ' | ')
  }
}

# ---------------------------------------------------------------------------
# Informe compacto
# ---------------------------------------------------------------------------
if ($res.response) { Set-Content -Encoding UTF8 (Join-Path $RunDir 'response.md') $res.response }
$out = [Collections.Generic.List[string]]::new()
$out.Add("ANTIGRAVITY · $Model · $Kind · ${secs}s · $tokens tok · conv $cid$(if ($recovered) { ' · recuperado' })")
$out.Add("$($T.verdict): $verdict (exit $code)")
foreach ($w in $warnings) { $out.Add("! $w") }
if ($so) {
  $out.Add("$($T.summary): $($so.summary)")
  $rep = @($so.files_changed | ForEach-Object { ($_ -replace '\\', '/') -replace [regex]::Escape(($WorkDir -replace '\\', '/') + '/'), '' })
  $out.Add("$($T.files) ($($T.real)): $(if ($changed) { $changed -join ', ' } else { '-' })")
  $nr = @($changed | Where-Object { $_ -notin $rep })
  $nf = @($rep | Where-Object { $_ -and $_ -notin $changed })
  if ($nr) { $out.Add("  ! $($T.notReported): $($nr -join ', ')") }
  if ($nf) { $out.Add("  ! $($T.notFound): $($nf -join ', ')") }
  if ($so.verification) { $out.Add("$($T.verification): $($so.verification)") }
  if ($so.uncertainties) { $out.Add("$($T.unc): " + (@($so.uncertainties) -join ' · ')) }
} else {
  $out.Add("$($T.files) ($($T.real)): $(if ($changed) { $changed -join ', ' } else { '-' })")
  $errText = if ($res.error) { $res.error | ConvertTo-Json -Compress -Depth 5 } else { (($r.Err -split "`r?`n" | Where-Object { $_ } | Select-Object -Last 4) -join ' ') }
  if ($errText) { $out.Add("stderr: $(Write-Truncated $errText 600)") }
}
# Solo avisa por tests que ya existían (crear tests nuevos es lo esperado).
$isNew = { param($p) if ($isGit) { -not $before.ContainsKey($p) -and "$($after[$p])".StartsWith('??') } else { -not $before.ContainsKey($p) } }
if ($changed | Where-Object { $_ -match '(?i)(^|/)(tests?|__tests__|spec)/|\.(test|spec)\.[a-z]+$|_test\.(py|go)$|(^|/)test_[^/]*\.py$' -and -not (& $isNew $_) }) {
  $out.Add("! $($T.testsTouched)")
}
if ($wasDenied) {
  $d = if ($deniedDetails) { $deniedDetails -join ' | ' } else { ($res.denied_actions | ForEach-Object { $_.action }) -join ', ' }
  $out.Add("$($T.denied): $d")
}
if ($verifyLine) { $out.Add("$($T.verify) [$Verify]: $verifyLine") }
if ($Report -eq 'full' -and $res.response) { $out.Add('---'); $out.Add((Write-Truncated $res.response $MaxChars)) }
$out.Add("$($T.detail): $RunDir ($($T.fullHint) response.md)")
if ($Report -eq 'line' -and $code -eq 0) {
  # Una sola línea cuando todo salió bien; si algo falla se imprime el informe corto completo.
  $warn = @($out | Where-Object { $_.TrimStart().StartsWith('!') } | ForEach-Object { $_.Trim() })
  $parts = @("ANTIGRAVITY OK", $Model, "${secs}s", "$tokens tok", "$($T.files): $(if ($changed) { $changed -join ', ' } else { '-' })")
  if ($verifyLine) { $parts += "verify $($T.ok)" }
  $parts += $warn
  $parts += $RunDir
  $parts -join ' · '
} else {
  $out -join "`n"
}

# Historial (sin contenido del prompt)
[ordered]@{ ts = (Get-Date).ToString('o'); model = $Model; kind = $Kind; verdict = $verdict; exit = $code
  secs = $secs; tokens = $tokens; recovered = $recovered; denied = [bool]$wasDenied; files = $changed.Count } |
  ConvertTo-Json -Compress | Add-Content -Encoding UTF8 $UsageLog

exit $code
