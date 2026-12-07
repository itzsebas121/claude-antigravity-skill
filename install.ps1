<#
.SYNOPSIS
  Instala la skill `antigravity` para Claude Code en ~/.claude/skills/antigravity
  Installs the `antigravity` Claude Code skill into ~/.claude/skills/antigravity
.EXAMPLE
  pwsh -NoProfile -File install.ps1
.EXAMPLE
  pwsh -NoProfile -File install.ps1 -Project D:\code\mi-app   # solo para un proyecto: <proyecto>/.claude/skills
#>
param([string]$Project)
$ErrorActionPreference = 'Stop'

if ($PSVersionTable.PSVersion.Major -lt 7) {
  Write-Warning 'Se necesita PowerShell 7+ (pwsh). Instálalo con: winget install Microsoft.PowerShell'
}

$agy = Get-Command agy -ErrorAction SilentlyContinue
if (-not $agy) {
  Write-Warning 'No se encontró `agy` en el PATH. Instala Antigravity CLI y ejecuta `agy` una vez para iniciar sesión.'
} else {
  Write-Host "agy: $($agy.Source)"
  & agy --version
}

$base = if ($Project) { Join-Path (Resolve-Path $Project) '.claude/skills' } else { Join-Path $HOME '.claude/skills' }
$dest = Join-Path $base 'antigravity'
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item -Force (Join-Path $PSScriptRoot 'skills/antigravity/*') $dest
Write-Host "Skill instalada en: $dest"
Write-Host 'Abre una sesión nueva de Claude Code y pide, por ejemplo: "Usa Antigravity (Neon) para ... y verifica con npm test".'
