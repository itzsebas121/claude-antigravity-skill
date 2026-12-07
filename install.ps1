<#
.SYNOPSIS
  Instala la skill `antigravity` para Claude Code y sus requisitos.
  Installs the `antigravity` Claude Code skill and its requirements.

.DESCRIPTION
  Funciona en Windows PowerShell 5.1 y en PowerShell 7.
  1. Ejecuta skills/antigravity/setup.ps1: instala PowerShell 7 y Antigravity CLI si faltan,
     y abre `agy` para iniciar sesión si hace falta.
  2. Copia la skill a ~/.claude/skills/antigravity (o a <proyecto>/.claude/skills con -Project).
  3. Activa la delegación automática: un hook SessionStart en settings.json le da a Claude, al abrir
     cada sesión, la política de delegación y el catálogo vivo de modelos (Antigravity + Claude).
     -NoAutoRoute para no activarlo, -RemoveAutoRoute para quitarlo. Se guarda copia settings.json.bak.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
.EXAMPLE
  pwsh -NoProfile -File install.ps1 -Yes                 # instala requisitos sin preguntar
.EXAMPLE
  pwsh -NoProfile -File install.ps1 -Project D:\code\app # solo para un proyecto
.EXAMPLE
  pwsh -NoProfile -File install.ps1 -SkipSetup           # solo copia la skill
#>
param(
  [string]$Project,
  [switch]$Yes,
  [switch]$SkipSetup,
  [switch]$InstallClaudeCli,
  [switch]$NoAutoRoute,
  [switch]$RemoveAutoRoute
)
$ErrorActionPreference = 'Stop'

# Agrega o quita el hook SessionStart que imprime la política de delegación + catálogo de modelos.
function Set-AutoRoute([string]$settingsPath, [string]$cmd, [bool]$enable) {
  $j = if (Test-Path $settingsPath) { Get-Content -Raw -Encoding UTF8 $settingsPath | ConvertFrom-Json } else { $null }
  if (-not $j) { $j = New-Object psobject }
  if (-not $j.PSObject.Properties['hooks']) { $j | Add-Member -NotePropertyName hooks -NotePropertyValue (New-Object psobject) }
  $list = @()
  if ($j.hooks.PSObject.Properties['SessionStart']) {
    $list = @($j.hooks.SessionStart | Where-Object { -not (@($_.hooks) | Where-Object { "$($_.command)" -like '*agy-delegate.ps1*-Hook*' }) })
  }
  if ($enable) { $list += [pscustomobject]@{ hooks = @([pscustomobject]@{ type = 'command'; command = $cmd; timeout = 30 }) } }
  if ($j.hooks.PSObject.Properties['SessionStart']) { $j.hooks.PSObject.Properties.Remove('SessionStart') }
  if ($list.Count) { $j.hooks | Add-Member -NotePropertyName SessionStart -NotePropertyValue $list }
  if (-not @($j.hooks.PSObject.Properties).Count) { $j.PSObject.Properties.Remove('hooks') }
  New-Item -ItemType Directory -Force (Split-Path $settingsPath) | Out-Null
  if (Test-Path $settingsPath) { Copy-Item -Force $settingsPath "$settingsPath.bak" }
  [IO.File]::WriteAllText($settingsPath, ($j | ConvertTo-Json -Depth 30), (New-Object Text.UTF8Encoding $false))
}

$src = Join-Path $PSScriptRoot 'skills\antigravity'

if (-not $SkipSetup) {
  $setupArgs = @{}
  if ($Yes) { $setupArgs['Yes'] = $true }
  if ($InstallClaudeCli) { $setupArgs['InstallClaudeCli'] = $true }
  & (Join-Path $src 'setup.ps1') @setupArgs
  $setupCode = $LASTEXITCODE
} else { $setupCode = 0 }

$base = if ($Project) { Join-Path (Resolve-Path $Project).Path '.claude\skills' } else { Join-Path $HOME '.claude\skills' }
$dest = Join-Path $base 'antigravity'
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item -Recurse -Force (Join-Path $src '*') $dest
Write-Host ''
Write-Host "Skill instalada en: $dest" -ForegroundColor Cyan

$settingsPath = Join-Path (Split-Path $base) 'settings.json'
$hookCmd = 'pwsh -NoProfile -File "' + ((Join-Path $dest 'agy-delegate.ps1') -replace '\\', '/') + '" -Hook'
if ($RemoveAutoRoute) {
  Set-AutoRoute $settingsPath $hookCmd $false
  Write-Host "Delegación automática desactivada ($settingsPath)."
} elseif (-not $NoAutoRoute) {
  $ok = $Yes
  if (-not $ok) { $ok = (Read-Host '¿Activar la delegación automática (Claude elige solo a qué modelo delegar)? [S/n]') -notmatch '^[nN]' }
  if ($ok) {
    Set-AutoRoute $settingsPath $hookCmd $true
    Write-Host "Delegación automática activada: hook SessionStart en $settingsPath (copia en settings.json.bak)."
    Write-Host '  Pausarla: agy-delegate.ps1 -Set auto=off · Quitarla: install.ps1 -RemoveAutoRoute'
  }
}

if ($setupCode -eq 0) {
  Write-Host 'Abre una sesión nueva de Claude Code y pide la tarea normalmente; Claude decide si delega y a qué modelo.'
  Write-Host '  También puedes pedirlo explícitamente: "Usa Antigravity para ... y verifica con npm test".'
} else {
  Write-Host 'La skill está copiada, pero faltan requisitos (ver arriba). Cuando los tengas, comprueba con:' -ForegroundColor Yellow
  Write-Host "  powershell -NoProfile -ExecutionPolicy Bypass -File `"$dest\setup.ps1`" -Check"
}
exit $setupCode
