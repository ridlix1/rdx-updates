# language: PowerShell, file: RDX_Setup.ps1, target: Windows 11 x64 (ROB RUN build 27650318)
# RDX Cheat setup for a friend's PC:
#   - copies pack to C:\RDXCheat
#   - installs/starts Gh0stRW driver (test-signed; needs Test Signing + Secure Boot OFF)
#   - applies EAC 30007 bypass (eac_prep.exe), strips TESTSIGNING, launches ROB RUN + RDXCheat
# Run ELEVATED. First run may enable Test Signing and ask for a reboot; run again after reboot.
$ErrorActionPreference = 'Continue'
$root = $PSScriptRoot
$target = 'C:\RDXCheat'

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}
if ($root.TrimEnd('\') -ne $target) {
    Write-Host "Copying RDX pack to $target ..."
    New-Item -ItemType Directory -Force -Path $target | Out-Null
    Copy-Item -Path (Join-Path $root '*') -Destination $target -Recurse -Force
    & (Join-Path $target 'RDX_Setup.ps1')
    exit
}
Set-Location $root
try { Start-Transcript -Path (Join-Path $root 'rdx_setup.log') -Append | Out-Null } catch {}

# Auto-update from update_url.txt (non-fatal if offline or no URL configured).
if (Test-Path (Join-Path $root 'RDX_Updater.ps1')) {
    try { & (Join-Path $root 'RDX_Updater.ps1') | Out-Host }
    catch { Write-Host "Auto-update warning: $($_.Exception.Message)" }
}

# Test-signed driver requires its certificate to be trusted locally on every PC.
$cer = Join-Path $root 'Gh0stTest.cer'
if (Test-Path $cer) {
    try {
        Import-Certificate -FilePath $cer -CertStoreLocation 'Cert:\LocalMachine\Root' -ErrorAction Stop | Out-Null
        Import-Certificate -FilePath $cer -CertStoreLocation 'Cert:\LocalMachine\TrustedPublisher' -ErrorAction Stop | Out-Null
        Write-Host 'Gh0stTest certificate installed (Root + TrustedPublisher).'
    } catch { Write-Host "Certificate import warning: $($_.Exception.Message)" }
}

$sys = Join-Path $root 'ghost_rw.sys'
$svc = Get-Service -Name Gh0stRW -ErrorAction SilentlyContinue
$needCreate = (-not $svc)
if ($svc) {
    $qc = (sc.exe qc Gh0stRW | Out-String)
    if ($qc -notmatch [regex]::Escape($sys)) { $needCreate = $true }
}
if ($needCreate) {
    if (Get-Service -Name Gh0stRW -ErrorAction SilentlyContinue) {
        sc.exe stop Gh0stRW | Out-Null
        Start-Sleep -Milliseconds 300
        sc.exe delete Gh0stRW | Out-Null
        Start-Sleep -Milliseconds 500
    }
    Write-Host "Installing Gh0stRW service -> $sys"
    sc.exe create Gh0stRW type= kernel start= demand binPath= "$sys" DisplayName= "Gh0stRW" | Out-Host
    Start-Sleep -Milliseconds 300
}

sc.exe query Gh0stRW | Out-Host
$q = (sc.exe query Gh0stRW | Out-String)
if ($q -notmatch 'RUNNING') {
    sc.exe start Gh0stRW | Out-Host
    Start-Sleep -Milliseconds 900
    $q = (sc.exe query Gh0stRW | Out-String)
}

if ($q -notmatch 'RUNNING') {
    Write-Host ''
    Write-Host 'Driver did not start (error 577 = unsigned/test-signed blocked, 52 = untrusted cert).'
    Write-Host '--- diagnostics ---'
    try { Write-Host ("SecureBoot: " + (Confirm-SecureBootUEFI -ErrorAction Stop)) } catch { Write-Host ("SecureBoot: unknown (" + $_.Exception.Message + ")") }
    & C:\Windows\System32\bcdedit.exe /enum '{current}' 2>&1 | Select-String 'testsigning|nointegritychecks' | Out-Host
    $certOk = @(Get-ChildItem 'Cert:\LocalMachine\Root' -ErrorAction SilentlyContinue | Where-Object { $_.Thumbprint -eq 'D5983E0AF32405769121EBCCD1AA0D3E87735FB7' }).Count -gt 0
    Write-Host ("Gh0stTest cert trusted: " + $certOk)
    Write-Host '--------------------'
    $sb = $null
    try { $sb = Confirm-SecureBootUEFI -ErrorAction Stop } catch {}
    if ($sb -eq $true) {
        Write-Host '=== SECURE BOOT IS ENABLED ==='
        Write-Host 'Windows blocks Test Signing while Secure Boot is on.'
        Write-Host 'Restart -> BIOS/UEFI -> Secure Boot = Disabled -> Save & Exit -> run RDX_Setup.ps1 again.'
        Write-Host 'If BitLocker is on, suspend it first or keep the recovery key.'
        Read-Host 'Press Enter to close'
        exit 1
    }
    $out = & C:\Windows\System32\bcdedit.exe /set testsigning on 2>&1
    $out | Out-Host
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Could not enable Test Signing (UEFI policy). Disable Secure Boot in BIOS, then rerun.'
        Read-Host 'Press Enter to close'
        exit 1
    }
    Write-Host ''
    Write-Host 'Test Signing enabled. Use Power -> Restart (NOT Shutdown: Fast Startup can ignore BCD changes).'
    Write-Host 'Then run C:\RDXCheat\RDX_Setup.ps1 again as Administrator.'
    Read-Host 'Press Enter to close'
    try { Stop-Transcript | Out-Null } catch {}
    exit 0
}

Write-Host 'Driver RUNNING. Applying EAC 30007 bypass...'
if (Test-Path (Join-Path $root 'eac_prep.exe')) {
    & (Join-Path $root 'eac_prep.exe') | Out-Host
    if ($LASTEXITCODE -ne 0) {
        Write-Host ''
        Write-Host 'EAC 30007 bypass FAILED (CI test-signing bit was not cleared). Game launch aborted.'
        Write-Host 'Make sure ghost_rw.sys and eac_prep.exe in C:\RDXCheat are the latest versions.'
        Read-Host 'Press Enter to close'
        exit 1
    }
}
Start-Sleep -Milliseconds 400

$key = 'HKLM:\SYSTEM\CurrentControlSet\Control'
try {
    $v = (Get-ItemProperty -Path $key -Name SystemStartOptions -ErrorAction Stop).SystemStartOptions
    $new = (($v -split '\s+') | Where-Object { $_ -and $_ -ne 'TESTSIGNING' }) -join ' '
    Set-ItemProperty -Path $key -Name SystemStartOptions -Value $new
} catch {}
& C:\Windows\System32\bcdedit.exe /set testsigning off | Out-Host

if (-not (Get-Process -Name steam -ErrorAction SilentlyContinue)) {
    $steam = $null
    try { $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamExe } catch {}
    if (-not $steam) { try { $steam = Join-Path (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath 'steam.exe' } catch {} }
    if ($steam -and (Test-Path $steam)) { Start-Process $steam; Start-Sleep -Seconds 10 }
}
Start-Process 'steam://rungameid/4262460'

$game = $null
for ($i = 0; $i -lt 120; $i++) {
    $game = Get-Process -Name 'ROB RUN' -ErrorAction SilentlyContinue |
            Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if ($game) { break }
    Start-Sleep -Seconds 2
}
if (-not $game) {
    Write-Host 'ROB RUN window not found. Start the game manually then run C:\RDXCheat\launch_rdx.ps1 as Administrator.'
    Read-Host 'Press Enter'; exit 1
}
Write-Host "ROB RUN started (PID $($game.Id)). Launching RDX Cheat..."
Start-Sleep -Seconds 4
$env:GAME_PID = "$($game.Id)"
Get-Process -Name 'RDXCheat' -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Process -FilePath (Join-Path $root 'RDXCheat.exe') -WorkingDirectory $root
Write-Host 'RDX Cheat attached. In game press F1 for the menu.'
try { Stop-Transcript | Out-Null } catch {}
