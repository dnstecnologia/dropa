$ErrorActionPreference = 'Stop'

# Script de build para Flutter Web com preservacao completa dos icones FontAwesome e Material
# Evita o problema onde icones aparecem como caixas com 'X' (missing glyphs) na versao Web.

param(
  [switch]$DeployStaging
)

function Set-WebAppBrand {
  param(
    [string]$Folder,
    [string]$AppTitle
  )
  foreach ($htmlName in @('index.html', '404.html')) {
    $htmlPath = Join-Path $Folder $htmlName
    if (Test-Path $htmlPath) {
      $html = Get-Content $htmlPath -Raw -Encoding UTF8
      $html = [regex]::Replace($html, '<title>.*?</title>', "<title>$AppTitle</title>")
      $html = [regex]::Replace($html, 'apple-mobile-web-app-title" content="[^"]*"', "apple-mobile-web-app-title`" content=`"$AppTitle`"")
      [System.IO.File]::WriteAllText($htmlPath, $html, (New-Object System.Text.UTF8Encoding $false))
    }
  }
  $manifestPath = Join-Path $Folder 'manifest.json'
  if (Test-Path $manifestPath) {
    $manifest = Get-Content $manifestPath -Raw -Encoding UTF8
    $manifest = [regex]::Replace($manifest, '"name":\s*"[^"]*"', "`"name`": `"$AppTitle`"")
    $manifest = [regex]::Replace($manifest, '"short_name":\s*"[^"]*"', "`"short_name`": `"$AppTitle`"")
    [System.IO.File]::WriteAllText($manifestPath, $manifest, (New-Object System.Text.UTF8Encoding $false))
  }
  $buildVersion = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss')
  foreach ($fileName in @('index.html', '404.html', 'sw.js')) {
    $filePath = Join-Path $Folder $fileName
    if (Test-Path $filePath) {
      $content = Get-Content $filePath -Raw -Encoding UTF8
      $content = $content.Replace('__DROPA_BUILD_ID__', $buildVersion)
      [System.IO.File]::WriteAllText($filePath, $content, (New-Object System.Text.UTF8Encoding $false))
    }
  }
  $versionPath = Join-Path $Folder 'version.json'
  if (Test-Path $versionPath) {
    $ver = Get-Content $versionPath -Raw -Encoding UTF8
    $ver = [regex]::Replace($ver, '"build_number":\s*"[^"]*"', "`"build_number`":`"$buildVersion`"")
    [System.IO.File]::WriteAllText($versionPath, $ver, (New-Object System.Text.UTF8Encoding $false))
  }
  $bootstrapPath = Join-Path $Folder 'flutter_bootstrap.js'
  if (Test-Path $bootstrapPath) {
    $bs = Get-Content $bootstrapPath -Raw -Encoding UTF8
    $bs = [regex]::Replace($bs, '_flutter\.loader\.load\(\{\s*serviceWorkerSettings:\s*\{[\s\S]*?\}\s*\}\);', '_flutter.loader.load({});')
    [System.IO.File]::WriteAllText($bootstrapPath, $bs, (New-Object System.Text.UTF8Encoding $false))
  }
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " Compilando Ecossistema Dropa para Web (--no-tree-shake-icons)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Compila Dropa Raiz (/oenigma/)
Write-Host "`n[1/4] Compilando Dropa Raiz (lib/app_cliente/main.dart)..." -ForegroundColor Yellow
flutter build web --release -t lib/app_cliente/main.dart --base-href /oenigma/ --no-tree-shake-icons
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Set-WebAppBrand -Folder 'build\web' -AppTitle 'Dropa'

if ($DeployStaging -and (Test-Path "build\gh-pages-staging")) {
  Copy-Item -Path "build\web\*" -Destination "build\gh-pages-staging" -Recurse -Force
  Copy-Item -Path "build\gh-pages-staging\index.html" -Destination "build\gh-pages-staging\404.html" -Force
}

# 2. Compila Dropa Subpath (/oenigma/cliente/)
Write-Host "`n[2/4] Compilando Dropa (/oenigma/cliente/)..." -ForegroundColor Yellow
flutter build web --release -t lib/app_cliente/main.dart --base-href /oenigma/cliente/ --no-tree-shake-icons
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Set-WebAppBrand -Folder 'build\web' -AppTitle 'Dropa'

if ($DeployStaging -and (Test-Path "build\gh-pages-staging\cliente")) {
  Copy-Item -Path "build\web\*" -Destination "build\gh-pages-staging\cliente" -Recurse -Force
  Copy-Item -Path "build\gh-pages-staging\cliente\index.html" -Destination "build\gh-pages-staging\cliente\404.html" -Force
}

# 3. Compila Dropa Admin (/oenigma/admin/)
Write-Host "`n[3/4] Compilando Dropa Admin (lib/painel_admin_web/main.dart)..." -ForegroundColor Yellow
flutter build web --release -t lib/painel_admin_web/main.dart --base-href /oenigma/admin/ --no-tree-shake-icons
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Set-WebAppBrand -Folder 'build\web' -AppTitle 'Dropa Admin'

if ($DeployStaging -and (Test-Path "build\gh-pages-staging\admin")) {
  Copy-Item -Path "build\web\*" -Destination "build\gh-pages-staging\admin" -Recurse -Force
  Copy-Item -Path "build\gh-pages-staging\admin\index.html" -Destination "build\gh-pages-staging\admin\404.html" -Force
}

# 4. Compila Dropa Studio (/oenigma/studio/)
Write-Host "`n[4/4] Compilando Dropa Studio (lib/app_admin_mobile/main.dart)..." -ForegroundColor Yellow
flutter build web --release -t lib/app_admin_mobile/main.dart --base-href /oenigma/studio/ --no-tree-shake-icons
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Set-WebAppBrand -Folder 'build\web' -AppTitle 'Dropa Studio'

if ($DeployStaging -and (Test-Path "build\gh-pages-staging\studio")) {
  Copy-Item -Path "build\web\*" -Destination "build\gh-pages-staging\studio" -Recurse -Force
  Copy-Item -Path "build\gh-pages-staging\studio\index.html" -Destination "build\gh-pages-staging\studio\404.html" -Force
}

Write-Host "`nBuilds Web finalizados com sucesso!" -ForegroundColor Green
