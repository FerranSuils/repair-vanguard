# Plan: Repair a Riot Vanguard installation and review bans

**Goal:** on a Windows PC, repair corrupted, partial, or forced Riot Vanguard installations
(services `vgc` / `vgk`), and review system items that can cause bot/hack detections
and bans in League of Legends.

> Important: a ban already issued by Riot can only be lifted by a support review
> (phase 5). This plan cleans the system so detection is fair and helps avoid future bans,
> but it cannot force an unban from the client.

---

## Phase 0 - Preparation and safety

1. **Create a restore point** (PowerShell as Administrator):
   ```powershell
   Checkpoint-Computer -Description "antes-reparar-vanguard" -RestorePointType MODIFY_SETTINGS
   ```
2. **Export the registry keys** that will be changed (backup):
   ```powershell
   reg export "HKLM\SYSTEM\CurrentControlSet\Services\vgc" "$env:USERPROFILE\Desktop\vgc.reg" /y
   reg export "HKLM\SYSTEM\CurrentControlSet\Services\vgk" "$env:USERPROFILE\Desktop\vgk.reg" /y
   reg export "HKLM\SOFTWARE\Riot Games\Riot Vanguard" "$env:USERPROFILE\Desktop\riot-vanguard.reg" /y
   ```
3. **Close everything from Riot**: LoL client, RiotClientServices, vgtray, vgk.
4. Note the **current Vanguard version** (tray icon or `C:\Program Files\Riot Vanguard`)
   and the LoL client version, so the correct one can be reinstalled.

---

## Phase 1 - Diagnose the current state

Run and save the output (it decides which phase to apply):

```powershell
# Service/driver state
sc.exe query vgc
sc.exe query vgk
sc.exe qc vgc
sc.exe qc vgk

# What start type does it have? (2=auto, 3=manual, 4=disabled)
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" | Select-Object Start, ImagePath
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgk" | Select-Object Start, ImagePath

# Files present
Test-Path "C:\Program Files\Riot Vanguard\vgc.exe"
Test-Path "C:\Program Files\Riot Vanguard\vgk.sys"
Test-Path "C:\Windows\System32\drivers\vgk.sys"

# Uninstall entry
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" |
  Where-Object { $_.DisplayName -like "*Vanguard*" } | Select-Object DisplayName, UninstallString

# IFEO (conflict with debuggers)
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options" -Name DevOverrideEnable -ErrorAction SilentlyContinue

# System integrity
sfc /scannow
DISM /Online /Cleanup-Image /RestoreHealth
```

**Failure classification:**

| Symptom | Diagnosis | Go to |
|---|---|---|
| `vgc` does not exist or is "Disabled", `vgk` starts | Partial installation | Phase 2+3 |
| `sc query vgk` says "marked for deletion" | Partial uninstall | Phase 2 (deletion pending restart) |
| `.sys`/`.exe` files missing or size 0 | Corrupted installation | Phase 2+3 |
| Vanguard installed but the client shows VAN-* | Config/driver conflict | Phase 2+3+4 |
| Active ban on the account | Detection | Phase 5 |

---

## Phase 2 - Complete clean uninstall

Order matters: mark the services for deletion before deleting, and delete the `vgk` driver with `sc delete`
(it stays "pending" until restart).

**Do not use `Stop-Service`**: it waits until the service reaches `STOPPED`, and `vgk` (kernel driver) can
block indefinitely. `sc.exe stop` returns `STOP_PENDING` immediately and does not block.

```powershell
# 1) Stop and delete services (no active wait)
foreach ($svc in "vgc", "vgk") {
    sc.exe stop $svc
    sc.exe delete $svc
    if (Get-Service -Name $svc -ErrorAction SilentlyContinue) {
        Set-Service $svc -StartupType Disabled   # safety net
    }
}
```

A stopped `vgc` is normal (demand start, it only starts when playing): treat it as WARN, not as a failure.
`vgk` stays loaded in memory until the PC is restarted.

```powershell
# 2) Locked files in C:\Program Files\Riot Vanguard
# MoveFileEx only works on files (not directories) and requires
# MOVEFILE_DELAY_UNTIL_REBOOT = 0x4 (0x1 is MOVEFILE_REPLACE_EXISTING)
Remove-Item "C:\Program Files\Riot Vanguard" -Recurse -Force -ErrorAction SilentlyContinue
# if it survives: schedule deletion on restart for each file in use
Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace RiotVanguard {
    public static class ArchivoEnReinicio {
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        public static extern bool MoveFileEx(string lpExistingFileName, string lpNewFileName, int dwFlags);
    }
}
'@
[RiotVanguard.ArchivoEnReinicio]::MoveFileEx($_.FullName, $null, 0x4)
```

```powershell
# 3) Stop leftover processes
taskkill /f /im vgtray.exe 2>$null
taskkill /f /im vgc.exe 2>$null
taskkill /f /im vgk.exe 2>$null
taskkill /f /im RiotClientServices.exe 2>$null

# 4) Delete folders
Remove-Item "C:\Program Files\Riot Vanguard" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$env:ProgramData\Riot Games\Vanguard" -Recurse -Force -ErrorAction SilentlyContinue

# 5) Clean registry (use the backup .reg files if something goes wrong)
Remove-Item "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" -Force -ErrorAction SilentlyContinue
Remove-Item "HKLM:\SYSTEM\CurrentControlSet\Services\vgk" -Force -ErrorAction SilentlyContinue
Remove-Item "HKLM:\SOFTWARE\Riot Games\Riot Vanguard" -Force -ErrorAction SilentlyContinue
Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" |
  Where-Object { $_.PSChildName -like "*Vanguard*" } | Remove-Item -Force

# 6) Remove vgtray from startup
Remove-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "Riot Vanguard" -ErrorAction SilentlyContinue
```

**Restart the PC** (required: `vgk.sys` is only released after a restart).

---

## Phase 3 - Clean installation

1. Download the official League of Legends client installer from
   `https://leagueoflegends.com/` (never from third parties).
2. The client installs Vanguard automatically; if not, from the client itself:
   *Settings -> Riot Client -> Repair*, or reinstall Vanguard from the tray.
3. Verify after installing and **restart**:
   ```powershell
   sc.exe query vgk    # RUNNING
   sc.exe query vgc    # RUNNING
   Get-Service vgc | Select-Object StartType   # Automatic (or On-Demand on Win11)
   ```
4. Check that the Vanguard icon appears in the system tray.

---

## Phase 4 - Special cases / frequent errors

- **Error VAN-100 / VAN-9001 (driver not loaded):** check that
  `HKLM\SYSTEM\CurrentControlSet\Services\vgk` -> `Start = 0` (boot start) and
  `vgc` -> `Start = 2` (automatic). If they are wrong, fix with
  `sc.exe config vgk start= system` / `sc.exe config vgc start= auto` and restart.
- **Conflict with debuggers/overlays:** set `DevOverrideEnable = 0` in
  `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options`
  and close overclock/monitoring software that injects into the kernel during a match.
- **Persistent "Marked for deletion":** boot into safe mode, delete
  `C:\Windows\System32\drivers\vgk.sys` manually, and restart.
- **Secure Boot / virtualization:** Vanguard requires Secure Boot enabled (or on Win11 it allows
  a mode without Secure Boot with conflicting HVCI disabled). Check with
  `msinfo32` -> "Secure Boot State: On".
- **Third-party antivirus:** exclude `C:\Program Files\Riot Vanguard\` and
  `vgk.sys` in the AV; false positives can corrupt the installation.
- **Windows N/EDU without Media Feature Pack** or "lite" images missing a component:
  install Media Feature Pack and try again.

---

## Phase 5 - Bot/hack bans: system cleanup and review

Vanguard bans are issued by detection on Riot's side, but false detections
often come from software on the PC. Plan:

### 5.1 Remove everything that triggers detections

```powershell
# Uninstall automation/cheat software and known hooks:
# - AutoHotkey scripts, clickers, LoL scripting
# - Overlays: MSI Afterburner/RTSS, Discord overlay (during matches), OBS game capture with hook
# - Cheat Engine, WeMod, trainers, memory parsers
# - RGB/monitoring with kernel drivers: iCUE, old SignalRGB, fan controllers
Get-Package -Name "*Cheat Engine*","*WeMod*" -ErrorAction SilentlyContinue | Uninstall-Package
```

- Uninstall (not just close) any LoL bot/scripting tool
  (for example auto-pilot scripts, ward-hoppers, "Elo boosting tools").
- Remove plugins/injectors from the LoL client (third-party skins, unofficial custom maps,
  client plugins).
- Keep only signed software: official GPU/chipset drivers from Windows Update or the manufacturer.

### 5.2 Review the ban

1. **Check the ban status** at `https://account.leagueoflegends.com/` ->
   penalties section, or in the client when signing in.
2. **Appeal through Riot support** (`https://support.riotgames.com/`):
   - Category: *Penalties -> Appeal / Ban Appeal*.
   - Explain the case: "ban for a Vanguard detection, we believe it is a false positive".
   - Attach: screenshot of the ban message, list of installed software,
     result of `sc query vgk`/`vgc`, and date/time of the ban.
   - If there was a recent format/reinstall, mention it (hardware bans are rare;
     a false positive after a reinstall is often reviewed).
3. **If the ban is a hardware ban (HWID ban):** it requires a support review; phases 2-3
   make sure a clean system does not generate detections again.
4. **Do not use** during the review: any script, macro, or injection in the client.

### 5.3 Prevention

- Keep Vanguard and the client always updated (automatic updates).
- Do not run two LoL clients/launchers at the same time.
- Avoid installing cheat tools "to try" on the same PC used for ranked play.

---

## Phase 6 - Final verification

```powershell
# All green:
sc.exe query vgk   # STATE: 4 RUNNING, START_TYPE: SYSTEM/BOOT
sc.exe query vgc   # STATE: 4 RUNNING, START_TYPE: AUTO
Get-Service vgc | Select-Object StartType
```

1. Open the LoL client and enter a practice game (no scripts or overlays).
2. Check that the Vanguard warning does not appear in the tray.
3. Play 1-2 normal draft games and confirm there is no new penalty.
4. Save a restore point with the healthy system:
   `Checkpoint-Computer -Description "vanguard-sano"`.

---

## Helper scripts (implemented)

| Script | Phase | Description |
| --- | --- | --- |
| `scripts/comun.ps1` | - | Shared functions: `Test-Admin`, `Assert-Admin`, `Write-LogEntry`, `Get-VanguardBackupDir` |
| `scripts/backup-registro.ps1` | 0 | Exports `vgc`, `vgk`, and `Riot Games\Riot Vanguard` to `Desktop\vanguard-backup\` |
| `scripts/restaurar-registro.ps1` | - | Restores a `.reg` backup (newest by default) |
| `scripts/diagnostico.ps1` | 1 | Full diagnostics to a log, with failure classification (exit 0/2) |
| `scripts/desinstalar-completo.ps1` | 2 | Complete clean uninstall (optional `-Reboot`) |
| `scripts/instalar-vanguard.ps1` | 3 | Guides the official installation from the client |
| `scripts/desbanear-limpieza.ps1` | 5.1 | Detects conflicting software; `-Desinstalar` removes it |
| `scripts/verificar.ps1` | 6 | Final verification with exit codes |
| `scripts/reparar-completo.ps1` | - | Phase orchestrator (`-Fase backup\|diagnostico\|desinstalar\|instalar\|verificar\|todo`) |
| `scripts/ejecutar-todo.ps1` | - | Bootstrap that elevates itself as Administrator |

*Plan last updated: 2026-12-20.*
