$ErrorActionPreference = 'Stop'

# Script de build para Flutter Web com preservacao completa dos icones FontAwesome e Material
# Evita o problema onde icones aparecem como caixas com 'X' (missing glyphs) na versao Web.

param(
  [switch]$DeployStaging
)

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " Compilando O Enigma para Web (--no-tree-shake-icons)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Compila App Cliente Raiz (/oenigma/)
Write-Host "`n[1/4] Compilando App Cliente Raiz (lib/app_cliente/main.dart)..." -ForegroundColor Yellow
flutter build web --release -t lib/app_cliente/main.dart --base-href /oenigma/ --no-tree-shake-icons
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if ($DeployStaging -and (Test-Path "build\gh-pages-staging")) {
  Copy-Item -Path "build\web\*" -Destination "build\gh-pages-staging" -Recurse -Force
  Copy-Item -Path "build\gh-pages-staging\index.html" -Destination "build\gh-pages-staging\404.html" -Force
}

# 2. Compila App Cliente Subpath (/oenigma/cliente/)
Write-Host "`n[2/4] Compilando App Cliente (/oenigma/cliente/)..." -ForegroundColor Yellow
flutter build web --release -t lib/app_cliente/main.dart --base-href /oenigma/cliente/ --no-tree-shake-icons
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if ($DeployStaging -and (Test-Path "build\gh-pages-staging\cliente")) {
  Copy-Item -Path "build\web\*" -Destination "build\gh-pages-staging\cliente" -Recurse -Force
  Copy-Item -Path "build\gh-pages-staging\cliente\index.html" -Destination "build\gh-pages-staging\cliente\404.html" -Force
}

# 3. Compila Painel Admin (/oenigma/admin/)
Write-Host "`n[3/4] Compilando Painel Admin (lib/painel_admin_web/main.dart)..." -ForegroundColor Yellow
flutter build web --release -t lib/painel_admin_web/main.dart --base-href /oenigma/admin/ --no-tree-shake-icons
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if ($DeployStaging -and (Test-Path "build\gh-pages-staging\admin")) {
  Copy-Item -Path "build\web\*" -Destination "build\gh-pages-staging\admin" -Recurse -Force
  Copy-Item -Path "build\gh-pages-staging\admin\index.html" -Destination "build\gh-pages-staging\admin\404.html" -Force
}

# 4. Compila Studio Creator (/oenigma/studio/)
Write-Host "`n[4/4] Compilando Studio Creator (lib/app_admin_mobile/main.dart)..." -ForegroundColor Yellow
flutter build web --release -t lib/app_admin_mobile/main.dart --base-href /oenigma/studio/ --no-tree-shake-icons
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if ($DeployStaging -and (Test-Path "build\gh-pages-staging\studio")) {
  Copy-Item -Path "build\web\*" -Destination "build\gh-pages-staging\studio" -Recurse -Force
  Copy-Item -Path "build\gh-pages-staging\studio\index.html" -Destination "build\gh-pages-staging\studio\404.html" -Force
}

Write-Host "`nBuilds Web finalizados com sucesso!" -ForegroundColor Green
