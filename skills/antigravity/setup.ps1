<#
.SYNOPSIS
  Revisa e instala los requisitos de la skill `antigravity`.
  Checks and installs the requirements of the `antigravity` skill.

.DESCRIPTION
  Compatible con Windows PowerShell 5.1 y PowerShell 7 (funciona aunque pwsh 7 aún no esté instalado).

  1. PowerShell 7 (pwsh)          -> winget install Microsoft.PowerShell   (pide permiso de administrador / UAC)
  2. Antigravity CLI (agy)        -> instalador oficial https://antigravity.google/cli/install.ps1
                                     (verifica SHA-512, se instala solo para tu usuario, sin administrador)
  3. Sesión de agy                -> si no hay sesión abre `agy` para que inicies sesión con Google
  4. Modelos disponibles          -> `agy models` (depende de tu plan de Google AI; eso no se puede comprar desde aquí)
  5. Git (opcional)               -> winget install Git.Git
  6. Claude Code CLI (opcional)   -> instalador oficial https://claude.ai/install.ps1
                                     (no hace falta si usas la app de escritorio de Claude)

  Códigos de salida: 0 todo listo · 1 falta algo obligatorio · 3 falta iniciar sesión en agy

.PARAMETER Check
  Solo diagnostica; no instala nada.
.PARAMETER Yes
  Instala sin preguntar (útil cuando lo ejecuta Claude).
.PARAMETER SkipLogin
  No abre `agy` para iniciar sesión.
.PARAMETER InstallClaudeCli
  Instala también la CLI de Claude Code si no está.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File setup.ps1
.EXAMPLE
  pwsh -NoProfile -File setup.ps1 -Check
#>
[CmdletBinding()]
param(
  [switch]$Check,
  [switch]$Yes,
  [switch]$SkipLogin,
  [switch]$InstallClaudeCli
)

# 'Continue': en Windows PowerShell 5.1 la salida de agy por stderr se trataría como error fatal con 'Stop'.
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }

$interactive = [Environment]::UserInteractive -and -not [Console]::IsInputRedirected
$missing = New-Object System.Collections.Generic.List[string]
$needLogin = $false

function Write-Ok($msg)   { Write-Host "  [OK]    $msg" -ForegroundColor Green }
function Write-Miss($msg) { Write-Host "  [FALTA] $msg" -ForegroundColor Yellow }
function Write-Info($msg) { Write-Host "          $msg" }

function Update-SessionPath {
  $m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
  $u = [Environment]::GetEnvironmentVariable('Path', 'User')
  $env:Path = "$m;$u"
  $agyBin = Join-Path $env:LOCALAPPDATA 'agy\bin'
  if ((Test-Path $agyBin) -and ($env:Path -notlike "*$agyBin*")) { $env:Path = "$env:Path;$agyBin" }
}

function Confirm-Install([string]$what) {
  if ($Check) { return $false }
  if ($Yes) { return $true }
  if (-not $interactive) {
    Write-Info "Sin consola interactiva: vuelve a ejecutar con -Yes para instalar $what."
    return $false
  }
  $a = Read-Host "          ¿Instalar $what ahora? (S/n)"
  return ($a -eq '' -or $a -match '^(s|si|sí|y|yes)$')
}

function Get-Winget {
  $c = Get-Command winget -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  $alias = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
  if (Test-Path $alias) { return $alias }
  return $null
}

function Install-WithWinget([string]$id, [string]$name) {
  $wg = Get-Winget
  if (-not $wg) {
    Write-Info "winget no está disponible. Instala 'App Installer' desde Microsoft Store o $name manualmente."
    return $false
  }
  Write-Info "Instalando $name con winget (puede aparecer una ventana de permisos de Windows)..."
  & $wg install --id $id --exact --source winget --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
  Update-SessionPath
  return ($LASTEXITCODE -eq 0)
}

function Invoke-OfficialScript([string]$url, [string]$name) {
  # Descarga el instalador oficial a un archivo temporal y lo ejecuta (equivale a `irm <url> | iex`).
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ("install-" + [guid]::NewGuid().ToString('N') + '.ps1')
  $code = 1
  try {
    Write-Info "Descargando instalador oficial de ${name}: $url"
    Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing -ErrorAction Stop
    $shell = (Get-Process -Id $PID).Path
    & $shell -NoProfile -ExecutionPolicy Bypass -File $tmp | Out-Host
    $code = $LASTEXITCODE
  } catch {
    Write-Info "No se pudo descargar o ejecutar el instalador: $($_.Exception.Message)"
  } finally {
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  }
  Update-SessionPath
  return ($code -eq 0)
}

function Find-Agy {
  $c = Get-Command agy -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  $p = Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe'
  if (Test-Path $p) { return $p }
  return $null
}

Write-Host ''
Write-Host '== Requisitos de la skill antigravity ==' -ForegroundColor Cyan

# 1. PowerShell 7 ---------------------------------------------------------------
$pwsh = Get-Command pwsh -ErrorAction SilentlyContinue
if ($pwsh) {
  Write-Ok "PowerShell 7: $(& $pwsh.Source -NoProfile -Command '$PSVersionTable.PSVersion.ToString()')"
} else {
  Write-Miss 'PowerShell 7 (pwsh)'
  if ((Confirm-Install 'PowerShell 7') -and (Install-WithWinget 'Microsoft.PowerShell' 'PowerShell 7') -and (Get-Command pwsh -ErrorAction SilentlyContinue)) {
    Write-Ok 'PowerShell 7 instalado'
  } else { $missing.Add('PowerShell 7') }
}

# 2. Antigravity CLI --------------------------------------------------------------
$agy = Find-Agy
if ($agy) {
  Write-Ok "Antigravity CLI: $(& $agy --version 2>$null) ($agy)"
} else {
  Write-Miss 'Antigravity CLI (agy)'
  if (Confirm-Install 'Antigravity CLI') {
    $null = Invoke-OfficialScript 'https://antigravity.google/cli/install.ps1' 'Antigravity CLI'
    $agy = Find-Agy
  }
  if ($agy) { Write-Ok "Antigravity CLI instalado: $agy" } else { $missing.Add('Antigravity CLI (agy)') }
}

# 3. Sesión ---------------------------------------------------------------------
if ($agy) {
  $null = & $agy usage 2>&1
  if ($LASTEXITCODE -eq 0) {
    Write-Ok 'Sesión de Antigravity iniciada'
  } else {
    Write-Miss 'Sesión de Antigravity'
    if (-not $Check -and -not $SkipLogin -and $interactive) {
      Write-Info 'Se abrirá Antigravity CLI. Inicia sesión con tu cuenta de Google en el navegador.'
      Write-Info 'Cuando veas el prompt de agy, ciérralo con Ctrl+C (o /exit) para volver aquí.'
      if (-not $Yes) { $null = Read-Host '          Pulsa Enter para continuar' }
      & $agy
      $null = & $agy usage 2>&1
    }
    if ($LASTEXITCODE -eq 0) { Write-Ok 'Sesión de Antigravity iniciada' }
    else {
      $needLogin = $true
      Write-Info 'Inicia sesión ejecutando `agy` en una terminal y siguiendo los pasos en el navegador.'
    }
  }
}

# 4. Modelos ---------------------------------------------------------------------
if ($agy -and -not $needLogin) {
  $models = @(& $agy models 2>$null | Where-Object { $_ -match "^\S+\t" } | ForEach-Object { ($_ -split "`t")[0] })
  if ($models.Count -gt 0) {
    $gem = @($models | Where-Object { $_ -like 'gemini-*' })
    Write-Ok "Modelos disponibles: $($models.Count) ($($gem.Count) Gemini)"
    if (-not ($models -contains 'gemini-4-neon-high')) {
      Write-Info 'Aviso: gemini-4-neon-high (modelo por defecto) no está en tu plan; usa -Model con uno de `agy models`.'
    }
  } else {
    Write-Miss 'Modelos (agy models no devolvió nada; revisa tu plan de Google AI)'
  }
}

# 5. Git (opcional) ------------------------------------------------------------------
if (Get-Command git -ErrorAction SilentlyContinue) {
  Write-Ok "Git: $((git --version) -replace 'git version ', '')"
} else {
  Write-Miss 'Git (opcional: sirve para ver el diff de lo que cambió el modelo)'
  if ((Confirm-Install 'Git') -and (Install-WithWinget 'Git.Git' 'Git')) { Write-Ok 'Git instalado' }
}

# 6. Claude Code ---------------------------------------------------------------------
$claude = Get-Command claude -ErrorAction SilentlyContinue
$claudeExe = Join-Path $HOME '.local\bin\claude.exe'
if ($claude -or (Test-Path $claudeExe)) {
  Write-Ok 'Claude Code CLI'
} elseif (Test-Path (Join-Path $HOME '.claude')) {
  Write-Ok 'Claude Code (app de escritorio; la CLI no es necesaria)'
  if ($InstallClaudeCli -and (Confirm-Install 'Claude Code CLI')) { $null = Invoke-OfficialScript 'https://claude.ai/install.ps1' 'Claude Code' }
} else {
  Write-Miss 'Claude Code (app de escritorio o CLI)'
  if ($InstallClaudeCli -and (Confirm-Install 'Claude Code CLI')) {
    if (Invoke-OfficialScript 'https://claude.ai/install.ps1' 'Claude Code') { Write-Ok 'Claude Code CLI instalado' } else { $missing.Add('Claude Code') }
  } else {
    Write-Info 'Instala la app de escritorio de Claude o ejecuta de nuevo con -InstallClaudeCli.'
    $missing.Add('Claude Code')
  }
}

Write-Host ''
if ($missing.Count -gt 0) {
  Write-Host "Falta: $($missing -join ', ')" -ForegroundColor Yellow
  Write-Host 'Si acabas de instalar algo, abre una terminal nueva para que se actualice el PATH.'
  exit 1
}
if ($needLogin) { Write-Host 'Falta iniciar sesión en Antigravity (ejecuta `agy`).' -ForegroundColor Yellow; exit 3 }
Write-Host 'Todo listo.' -ForegroundColor Green
exit 0
