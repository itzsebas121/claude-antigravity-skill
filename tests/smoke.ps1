<#
.SYNOPSIS
  Prueba de humo de punta a punta: crea un repo temporal, delega una tarea pequeña y verifica con `node --test`.
  End-to-end smoke test. Uses a little of your Antigravity quota.
.EXAMPLE
  pwsh -NoProfile -File tests/smoke.ps1 -Model gemini-4-hydrogen-medium
#>
param([string]$Model = 'gemini-4-neon-medium')
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot '../skills/antigravity/agy-delegate.ps1'
$dir = Join-Path ([IO.Path]::GetTempPath()) "agy-smoke-$([guid]::NewGuid().ToString('N').Substring(0,8))"
New-Item -ItemType Directory $dir | Out-Null
Push-Location $dir
git init -q
Set-Content README.md '# smoke'
git add .
git -c user.name=smoke -c user.email=smoke@example.invalid commit -qm init
Pop-Location

$prompt = "Crea slugify.js que exporte con module.exports una función slugify(texto): minúsculas, sin acentos, " +
  "cualquier secuencia de caracteres que no sea letra o número pasa a un solo guion, sin guiones en los extremos. " +
  "Crea slugify.test.js con node:test y node:assert (al menos 4 casos, incluido 'Árbol de Navidad 2026!' -> 'arbol-de-navidad-2026'). " +
  "Ejecuta 'node --test' y asegúrate de que pase."

pwsh -NoProfile -File $script -WorkDir $dir -Model $Model -TimeoutMin 10 -Verify 'if (-not (Test-Path slugify.test.js)) { Write-Output "falta slugify.test.js"; exit 1 }; node --test' -Prompt $prompt
$code = $LASTEXITCODE
Remove-Item -Recurse -Force $dir
if ($code -eq 0) { Write-Host "SMOKE OK ($Model)" -ForegroundColor Green } else { Write-Host "SMOKE FAILED ($Model): exit $code" -ForegroundColor Red }
exit $code
