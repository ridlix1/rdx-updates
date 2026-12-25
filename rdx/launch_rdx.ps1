# language: PowerShell, file: launch_rdx.ps1, target: Windows 11 x64 (ROB RUN build 27650318)
# Elevated launcher for RDX Cheat: brings ROB RUN to foreground, then starts RDXCheat.exe.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class GameWin {
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
}
'@
$game = Get-Process -Name 'ROB RUN' -ErrorAction Stop | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $game) { throw 'ROB RUN window not found' }
$h = $game.MainWindowHandle
[GameWin]::ShowWindow($h, 9) | Out-Null
[GameWin]::SetWindowPos($h, [IntPtr](-1), 0, 0, 0, 0, 0x0001 -bor 0x0002 -bor 0x0040) | Out-Null
[GameWin]::BringWindowToTop($h) | Out-Null
[GameWin]::SetForegroundWindow($h) | Out-Null
Start-Sleep -Milliseconds 400
$env:GAME_PID = "$($game.Id)"
Get-Process -Name 'RDXCheat' -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Process -FilePath (Join-Path $root 'RDXCheat.exe') -WorkingDirectory $root
Write-Host "RDX Cheat attached to ROB RUN PID $($game.Id)"
