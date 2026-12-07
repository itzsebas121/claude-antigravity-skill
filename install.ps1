<#
.SYNOPSIS
  Instala la skill `antigravity` para Claude Code y sus requisitos.
  Installs the `antigravity` Claude Code skill and its requirements.

.DESCRIPTION
  Funciona en Windows PowerShell 5.1 y en PowerShell 7.
  1. Ejecuta skills/antigravity/setup.ps1: instala PowerShell 7 y Antigravity CLI si faltan,
     y abre `agy` para iniciar sesión si hace falta.
  2. Copia la skill a ~/.claude/skills/antigravity (o a <proyecto>/.claude/skills con -Project).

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
  [switch]$InstallClaudeCli
)
$ErrorActionPreference = 'Stop'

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

if ($setupCode -eq 0) {
  Write-Host 'Abre una sesión nueva de Claude Code y pide, por ejemplo:'
  Write-Host '  "Usa Antigravity (Neon) para ... y verifica con npm test".'
} else {
  Write-Host 'La skill está copiada, pero faltan requisitos (ver arriba). Cuando los tengas, comprueba con:' -ForegroundColor Yellow
  Write-Host "  powershell -NoProfile -ExecutionPolicy Bypass -File `"$dest\setup.ps1`" -Check"
}
exit $setupCode
