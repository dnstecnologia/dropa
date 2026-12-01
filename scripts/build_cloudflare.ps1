param(
  [switch]$Deploy,
  [switch]$DryRun,
  [switch]$SkipClean,
  [int[]]$OnlyPortals = @(1, 2, 3, 4),
  [string]$PublicBaseUrl = ''
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$OutputRoot = Join-Path $RepoRoot '.cloudflare\output\v0'
$WorkerDir = Join-Path $OutputRoot 'workers\default'
$AssetsDir = Join-Path $WorkerDir 'assets'
$BundleDir = Join-Path $WorkerDir 'bundle'
$BuildVersion = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss')

function Set-PortalWebMetadata {
  param(
    [string]$Folder,
    [string]$AppTitle,
    [string]$VersionStamp
  )
  foreach ($htmlName in @('index.html', '404.html')) {
    $htmlPath = Join-Path $Folder $htmlName
    if (Test-Path $htmlPath) {
      $html = Get-Content $htmlPath -Raw -Encoding UTF8
      $html = [regex]::Replace($html, '<title>.*?</title>', "<title>$AppTitle</title>")
      $html = [regex]::Replace($html, 'apple-mobile-web-app-title" content="[^"]*"', "apple-mobile-web-app-title`" content=`"$AppTitle`"")
      $html = $html.Replace('__DROPA_BUILD_ID__', $VersionStamp)
      $html = [regex]::Replace($html, "var CURRENT_BUILD = '[^']*';", "var CURRENT_BUILD = '$VersionStamp';")
      [System.IO.File]::WriteAllText($htmlPath, $html, (New-Object System.Text.UTF8Encoding $false))
    }
  }
  $swPath = Join-Path $Folder 'sw.js'
  if (Test-Path $swPath) {
    $sw = Get-Content $swPath -Raw -Encoding UTF8
    $sw = $sw.Replace('__DROPA_BUILD_ID__', $VersionStamp)
    $sw = [regex]::Replace($sw, "const BUILD_ID = '[^']*';", "const BUILD_ID = '$VersionStamp';")
    [System.IO.File]::WriteAllText($swPath, $sw, (New-Object System.Text.UTF8Encoding $false))
  }
  $versionPath = Join-Path $Folder 'version.json'
  if (Test-Path $versionPath) {
    $ver = Get-Content $versionPath -Raw -Encoding UTF8
    $ver = [regex]::Replace($ver, '"build_number":\s*"[^"]*"', "`"build_number`":`"$VersionStamp`"")
    [System.IO.File]::WriteAllText($versionPath, $ver, (New-Object System.Text.UTF8Encoding $false))
  }
  $bootstrapPath = Join-Path $Folder 'flutter_bootstrap.js'
  if (Test-Path $bootstrapPath) {
    $bs = Get-Content $bootstrapPath -Raw -Encoding UTF8
    $bs = [regex]::Replace($bs, '_flutter\.loader\.load\(\{\s*serviceWorkerSettings:\s*\{[\s\S]*?\}\s*\}\);', '_flutter.loader.load({});')
    [System.IO.File]::WriteAllText($bootstrapPath, $bs, (New-Object System.Text.UTF8Encoding $false))
  }
  $manifestPath = Join-Path $Folder 'manifest.json'
  if (Test-Path $manifestPath) {
    $manifest = Get-Content $manifestPath -Raw -Encoding UTF8
    $manifest = [regex]::Replace($manifest, '"name":\s*"[^"]*"', "`"name`": `"$AppTitle`"")
    $manifest = [regex]::Replace($manifest, '"short_name":\s*"[^"]*"', "`"short_name`": `"$AppTitle`"")
    [System.IO.File]::WriteAllText($manifestPath, $manifest, (New-Object System.Text.UTF8Encoding $false))
  }
}

Push-Location $RepoRoot
try {
  if ((-not $SkipClean) -and (Test-Path $OutputRoot)) {
    Remove-Item -Recurse -Force $OutputRoot
  }
  New-Item -ItemType Directory -Path $AssetsDir -Force | Out-Null
  New-Item -ItemType Directory -Path $BundleDir -Force | Out-Null

  $extraDefines = @()
  if ($PublicBaseUrl) {
    $extraDefines += "--dart-define=APP_PUBLIC_BASE_URL=$PublicBaseUrl"
  }

  $portals = @(
    @{ Target = 'lib/app_cliente/main.dart'; BaseHref = '/'; Subdir = ''; Title = 'Dropa' },
    @{ Target = 'lib/app_cliente/main.dart'; BaseHref = '/cliente/'; Subdir = 'cliente'; Title = 'Dropa' },
    @{ Target = 'lib/painel_admin_web/main.dart'; BaseHref = '/admin/'; Subdir = 'admin'; Title = 'Dropa Admin' },
    @{ Target = 'lib/app_admin_mobile/main.dart'; BaseHref = '/studio/'; Subdir = 'studio'; Title = 'Dropa Studio' }
  )

  for ($i = 0; $i -lt $portals.Count; $i++) {
    $p = $portals[$i]
    $step = $i + 1
    $destDir = if ($p.Subdir) { Join-Path $AssetsDir $p.Subdir } else { $AssetsDir }
    if ($OnlyPortals -contains $step) {
      Write-Host "`n=== [$step/4] Building $($p.Title) ($($p.BaseHref)) ===" -ForegroundColor Cyan
      $args = @('build', 'web', '--release', '--no-tree-shake-icons', '--base-href', $p.BaseHref, '-t', $p.Target) + $extraDefines
      & flutter @args
      if ($LASTEXITCODE -ne 0) { throw "Build failed for $($p.BaseHref)" }

      New-Item -ItemType Directory -Path $destDir -Force | Out-Null
      Copy-Item -Path (Join-Path $RepoRoot 'build\web\*') -Destination $destDir -Recurse -Force
    } else {
      Write-Host "`n=== [$step/4] Reusing existing $($p.Title) ($($p.BaseHref)) ===" -ForegroundColor DarkGray
    }
    $legacySw = Join-Path $destDir 'flutter_service_worker.js'
    if (Test-Path $legacySw) { Remove-Item -Force $legacySw }
    Set-PortalWebMetadata -Folder $destDir -AppTitle $p.Title -VersionStamp $BuildVersion
  }

  $solidRoot = (Get-Item (Join-Path $AssetsDir 'assets\packages\font_awesome_flutter\lib\fonts\Font-Awesome-7-Free-Solid-900.otf')).Length
  $solidStudio = (Get-Item (Join-Path $AssetsDir 'studio\assets\packages\font_awesome_flutter\lib\fonts\Font-Awesome-7-Free-Solid-900.otf')).Length
  Write-Host "`nFontAwesome Solid bytes: root=$solidRoot studio=$solidStudio" -ForegroundColor Green
  if ($solidRoot -lt 400000 -or $solidStudio -lt 400000) {
    throw "Icon font appears tree-shaken (root=$solidRoot studio=$solidStudio)."
  }

  $headersContent = @'
/sw.js
  Cache-Control: no-store
/version.json
  Cache-Control: no-store
/index.html
  Cache-Control: no-store
/flutter_bootstrap.js
  Cache-Control: no-store
/*/sw.js
  Cache-Control: no-store
/*/version.json
  Cache-Control: no-store
/*/index.html
  Cache-Control: no-store
/*/flutter_bootstrap.js
  Cache-Control: no-store
/canvaskit/*
  Cache-Control: public, max-age=3600
/*/canvaskit/*
  Cache-Control: public, max-age=3600
/icons/*
  Cache-Control: public, max-age=3600
/*/icons/*
  Cache-Control: public, max-age=3600
'@
  [System.IO.File]::WriteAllText((Join-Path $AssetsDir '_headers'), $headersContent, (New-Object System.Text.UTF8Encoding $false))

  Copy-Item -Path (Join-Path $RepoRoot 'cloudflare\worker.mjs') -Destination (Join-Path $BundleDir 'worker.mjs') -Force

  $rootConfigJson = @{
    accountId = '133cd8d0acd60b5e4ffac1211a8d4f9f'
    buildContext = @{
      isPreview = $false
    }
  } | ConvertTo-Json -Depth 6 -Compress
  [System.IO.File]::WriteAllText((Join-Path $OutputRoot 'config.json'), $rootConfigJson, (New-Object System.Text.UTF8Encoding $false))

  $workerConfigJson = @{
    name = 'dropa'
    compatibilityDate = '2026-11-30'
    compatibilityFlags = @('nodejs_compat')
    workersDev = $true
    assets = @{
      htmlHandling = 'auto-trailing-slash'
      notFoundHandling = 'none'
      runWorkerFirst = $false
    }
    env = @{
      ASSETS = @{
        type = 'assets'
      }
    }
    observability = @{
      enabled = $true
      logs = @{
        enabled = $true
        headSamplingRate = 1
      }
      traces = @{
        enabled = $true
        headSamplingRate = 0.01
      }
    }
    manifest = @{
      type = 'complete'
      mainModule = 'worker.mjs'
      modules = @{
        'worker.mjs' = @{
          type = 'esm'
        }
      }
    }
  } | ConvertTo-Json -Depth 8 -Compress
  [System.IO.File]::WriteAllText((Join-Path $WorkerDir 'worker.config.json'), $workerConfigJson, (New-Object System.Text.UTF8Encoding $false))

  $assetCount = (Get-ChildItem -Path $AssetsDir -Recurse -File).Count
  Write-Host "`nCloudflare Build Output ready at .cloudflare/output/v0 ($assetCount files, build=$BuildVersion)" -ForegroundColor Green

  if ($DryRun) {
    Write-Host "`n=== Running cf deploy --prebuilt --dry-run ===" -ForegroundColor Cyan
    & cf deploy --prebuilt --dry-run
    if ($LASTEXITCODE -ne 0) { throw "cf deploy --dry-run failed" }
  } elseif ($Deploy) {
    Write-Host "`n=== Deploying to Cloudflare Workers Static Assets ===" -ForegroundColor Cyan
    & cf deploy --prebuilt
    if ($LASTEXITCODE -ne 0) { throw "cf deploy failed" }
  }
} finally {
  Pop-Location
}
