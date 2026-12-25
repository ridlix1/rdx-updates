# language: PowerShell, file: RDX_Updater.ps1, target: Windows 10/11 x64
# Online updater for RDX Cheat. Fetches manifest.json + changed files from a URL,
# verifies SHA-256, backs up replaced files (.bak), then returns.
# URL priority: -BaseUrl > update_url.txt in this folder > $env:RDX_UPDATE_URL.
# Offline / unreachable server = non-fatal, local files stay untouched.
param([string]$BaseUrl = '', [switch]$Quiet)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = $PSScriptRoot
$BaseUrl = $BaseUrl.Trim().TrimEnd('/')
if (-not $BaseUrl -and (Test-Path (Join-Path $root 'update_url.txt'))) {
    $BaseUrl = (Get-Content (Join-Path $root 'update_url.txt') -Raw).Trim().TrimEnd('/')
}
if (-not $BaseUrl -and $env:RDX_UPDATE_URL) { $BaseUrl = $env:RDX_UPDATE_URL.Trim().TrimEnd('/') }
if (-not $BaseUrl) {
    if (-not $Quiet) { Write-Host 'UPDATE: no update URL configured (update_url.txt), skipping.' }
    return 0
}
if ($BaseUrl -notmatch '^https?://') {
    if (-not $Quiet) { Write-Host "UPDATE: invalid URL '$BaseUrl', skipping." }
    return 0
}
# GitHub raw CDN caches responses for minutes; append a unique query to bust it.
$nc = if ($BaseUrl -match 'raw\.githubusercontent\.com') { "?nc=$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())" } else { '' }
try {
    $raw = (Invoke-WebRequest -Uri "$BaseUrl/manifest.json$nc" -TimeoutSec 12 -UseBasicParsing -Headers @{ 'Cache-Control' = 'no-cache' }).Content
    $manifest = ($raw.TrimStart([char]0xFEFF)) | ConvertFrom-Json
} catch {
    $msg = "UPDATE: server unreachable ($($_.Exception.Message)) - using local build. URL=$BaseUrl"
    try { Add-Content (Join-Path $root 'rdx_update.log') ("{0} {1}" -f (Get-Date -Format s), $msg) } catch {}
    if (-not $Quiet) { Write-Host $msg }
    return 0
}
if (-not $manifest -or -not $manifest.files) {
    if (-not $Quiet) { Write-Host 'UPDATE: bad manifest, using local build.' }
    return 0
}
$localVer = ''
if (Test-Path (Join-Path $root 'version.txt')) { $localVer = (Get-Content (Join-Path $root 'version.txt') -Raw).Trim() }
if ($manifest.version -and $manifest.version -eq $localVer) {
    if (-not $Quiet) { Write-Host "UPDATE: already up to date ($localVer)." }
    return 0
}
$changed = @()
foreach ($f in $manifest.files) {
    if ($f.name -match '[/\\]|\.\.') { continue }
    $local = Join-Path $root $f.name
    $want = ([string]$f.sha256).ToUpperInvariant()
    if ((Test-Path $local) -and $want -and ((Get-FileHash $local -Algorithm SHA256).Hash -ieq $want)) { continue }
    $changed += $f
}
if ($changed.Count -eq 0) {
    if (Test-Path (Join-Path $root 'version.txt')) { Remove-Item (Join-Path $root 'version.txt') -Force }
    if ($manifest.version) { Set-Content (Join-Path $root 'version.txt') -Value $manifest.version -Encoding ASCII }
    if (-not $Quiet) { Write-Host "UPDATE: files match, version $($manifest.version)." }
    return 0
}
if (-not $Quiet) { Write-Host "UPDATE: $($changed.Count) file(s) changed, downloading from $BaseUrl ..." }
# RDXCheat.exe cannot be replaced while running.
$running = Get-Process -Name 'RDXCheat' -ErrorAction SilentlyContinue
if ($running -and ($changed.name -contains 'RDXCheat.exe')) {
    if (-not $Quiet) { Write-Host 'UPDATE: stopping running RDXCheat.exe before replacing.' }
    $running | Stop-Process -Force
    Start-Sleep -Milliseconds 400
}
foreach ($f in $changed) {
    $local = Join-Path $root $f.name
    $tmp = "$local.upd"
    try {
        Invoke-WebRequest -Uri "$BaseUrl/$($f.name)$nc" -OutFile $tmp -TimeoutSec 90 -UseBasicParsing -Headers @{ 'Cache-Control' = 'no-cache' }
        $got = (Get-FileHash $tmp -Algorithm SHA256).Hash.ToUpperInvariant()
        if ($f.sha256 -and $got -ne ([string]$f.sha256).ToUpperInvariant()) {
            throw "SHA-256 mismatch for $($f.name)"
        }
        if (Test-Path $local) { Copy-Item $local "$local.bak" -Force }
        Move-Item $tmp $local -Force
        if (-not $Quiet) { Write-Host "  [OK] $($f.name)" }
    } catch {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        throw "UPDATE failed on $($f.name): $($_.Exception.Message)"
    }
}
if ($manifest.version) { Set-Content (Join-Path $root 'version.txt') -Value $manifest.version -Encoding ASCII }
if (-not $Quiet) { Write-Host "UPDATE: done ($($manifest.version))." }
return 0
