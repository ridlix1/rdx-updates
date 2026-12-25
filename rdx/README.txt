RDX CHEAT - friend pack (ROB RUN build 27650318)
=================================================
Files:
  RDX_Setup.ps1     - elevated setup: auto-update + driver + EAC 30007 bypass + launches ROB RUN + RDXCheat
  RDX_Updater.ps1   - downloads changed files from update_url.txt and verifies SHA-256
  RDXCheat.exe      - cheat client
  launch_rdx.ps1    - quick elevated launcher (run once game is already open and driver is running)
  ghost_rw.sys      - signed Gh0stRW driver (kernel memory reads)
  Gh0stTest.cer     - test-signing cert, auto-installed by RDX_Setup.ps1 (Root + TrustedPublisher)
  eac_prep.exe      - clears live CI test-signing bit (EAC 30007 bypass)
  offsets.ini / menu.ini

Requirements: Windows 10/11 x64, Steam + ROB RUN, admin rights, Secure Boot OFF (for the test-signed driver).

Steps (first time):
  1. Extract this zip to any folder.
  2. Right-click RDX_Setup.ps1 -> Run with PowerShell (as Administrator).
     - If it says "Test Signing enabled. Reboot Windows..." -> Restart the PC (Power -> Restart),
       then run C:\RDXCheat\RDX_Setup.ps1 as Administrator again.
     - When driver is RUNNING it applies the EAC bypass. Expected:
         CI options before: 0x280203
         CI options after:  0x280201
         OK: EAC 30007 bypass active
       Then it opens Steam + ROB RUN and launches RDXCheat automatically.
  3. In game: F1 / Insert / F3 opens/closes the menu (ESC or click outside also closes it).
     Keep the menu CLOSED while playing.
     Tabs: AIMBOT / PLAYER ESP / RADAR / ROLES / CONFIG.

After the first setup, next sessions:
  - Driver must be running: C:\RDXCheat\RDX_Setup.ps1 does everything (starts driver, applies bypass, launches game + cheat).
  - If game is already open and driver is running: run C:\RDXCheat\launch_rdx.ps1 as Administrator.
  - If driver fails with error 577 after a Windows update/reboot: run RDX_Setup.ps1 again -> enable Test Signing -> Restart -> run again.

Auto-update (no need to resend the zip):
  - Put the update base URL in C:\RDXCheat\update_url.txt (one line, e.g. https://.../rdx).
  - Every run of RDX_Setup.ps1 calls RDX_Updater.ps1 first: it fetches <URL>/manifest.json,
    downloads only files whose SHA-256 differs, backs up replaced files as *.bak, and continues.
  - Offline or missing URL = non-fatal, the local build is used.
  - To update manually: powershell -ExecutionPolicy Bypass -File C:\RDXCheat\RDX_Updater.ps1

Note: this pack is the cheat only (no HWID spoofer). Use SPOOFER_ONLY separately if needed.
