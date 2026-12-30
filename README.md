# repair-vanguard

PowerShell plan and scripts to **repair corrupted Riot Vanguard installations** and **reduce the risk of false-positive bans** in League of Legends (Windows).

> A ban already issued can only be lifted by Riot support. This repo cleans the system so Vanguard does not raise false positives and meets its requirements.

## Automatic VAN repair

If League of Legends shows a **VAN** error, use the script in the repo root. With no parameters it tries to detect the code. Use `-List` to see every code.

Double-click:

```
Repair-Vanguard.cmd
```

Or, from PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\Ferran Suils\Documents\repair-vanguard\Repair-Vanguard.ps1"
```

The script relaunches itself as administrator (the UAC prompt appears).

What the service repair does:

- Closes Riot Client, League Client, and vgtray.
- Checks the Riot Games signature of `vgc.exe` and `vgk.sys`.
- Saves a copy of the current installation to `C:\Program Files\Riot Vanguard.bak-<date>` and exports the current `vgc` and `vgk` registry.
- If the `vgk` driver is missing, restores it from `C:\Users\Ferran Suils\Desktop\vanguard-backup\HKLM_SYSTEM_CurrentControlSet_Services_vgk.reg`. If that file is missing, creates it with `sc.exe` and the minifilter values from the backup (group `System Reserved`, altitude `138080`).
- If `vgk` already exists with the correct configuration, it is not recreated.
- Sets `vgc` to demand start (`Start=3`), matching the original backup.
- Does not delete the `vanguard-backup` folder.

Afterwards you must **restart Windows**. `vgk` loads at startup. If `vgk` is already installed but stopped (code 1077), the script says so and does not create it again.

Options:

```powershell
# Show what it would do, without changing anything and without asking for administrator
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -DryRun

# When finished, ask whether to restart (Y/N)
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -Reboot

# Another backup folder
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -BackupDir "C:\Users\Ferran Suils\Desktop\vanguard-backup"

# List every supported VAN code
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -List

# Handle one code
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -Code 59
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -Code -117
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -Name RESTRICTION1
```

Each run writes a log to `logs\` inside the repo. `-DryRun` writes its log to `%TEMP%`.

If after the restart `vgk` exists but VAN 59 continues:

1. Uninstall **Riot Vanguard** from Settings > Apps.
2. Restart Windows.
3. Open the Riot Client or League of Legends so it reinstalls Vanguard.

## All VAN codes

Official source: https://support.riotgames.com/en-us/riot/performance/vanguard-error-codes

Each code links to its Riot article. The script uses only what those articles say.

- `-List` prints every code without asking for administrator.
- `-Code 59` or `-Code -117` selects a numeric code.
- `-Name RESTRICTION1` selects a named error.
- If no code is given, the script reads the vgc service-specific exit code and, if needed, the System event log. If it cannot infer the code, it runs the generic service repair and all checks.

Service codes can restore `vgk` if it is missing and set `vgc` to demand start, the same as the VAN 59 repair. The other codes only check what can be read and print Riot's manual steps. The script does not change the BIOS, uninstall programs, or delete `vgkbootstatus.dat`.

Several Riot articles say to set `vgc` to Automatic unless Vanguard Pre-Check is used to run it on demand. On this PC the original `vgc` backup is demand start, and the script keeps that.

| Code | Meaning | What the script does | What you must do |
| --- | --- | --- | --- |
| VAN: RESTRICTION | A Windows update or security feature is required. Not a ban. | Checks Windows, Secure Boot, TPM, and Memory Integrity. | Follow the requirement in the message: update Windows, or enable TPM 2.0, Secure Boot, Memory Integrity, or IOMMU. Restart. |
| VAN: RESTRICTION 1 | Secure Boot could not be verified. | Checks Secure Boot and UEFI. | Enable Secure Boot. If it is already enabled, update the BIOS. |
| VAN: RESTRICTION 3 | The game is not on the same internal drive as Windows. | Compares the Windows drive and the game drive. | Reinstall the game on the same internal drive as Windows and restart. |
| VAN: RESTRICTION 4 | The Secure Boot configuration could not be verified. | Checks Secure Boot. | Enable Secure Boot, restart, and launch the game again. |
| VAN: RESTRICTION 5 | Memory Integrity (HVCI/VBS) could not be verified. | Checks HVCI and VBS. | Enable Memory Integrity and restart. |
| VAN: INCOMPATIBLE SOFTWARE | Incompatible software or driver. The message gives the path. | Does not uninstall anything. | Uninstall the associated software or delete the indicated .sys file, then restart. If it continues: DNS, disable VPN/proxy, reinstall Vanguard. |
| VAN: STATUS_VMD_9001 | Problem with the Intel VMD/RST driver. | Looks for the Intel VMD/RST driver. | Reinstall or update the Intel VMD/RST driver and restart. |
| VAN: INCOMPATIBLE OEM DRIVER | An OEM driver does not meet the requirements. | Looks for iastorvd.sys, secnvme.sys, solidnvm.sys, asstahci64.sys, and mtkwl6ex.sys. | Update Intel VMD/RST, switch storage to the Microsoft driver, or update MediaTek RZ616 Wi-Fi to 3.5 or higher, depending on the driver in the message. |
| VAN: STATUS_SB_POLICY | Problem with the Secure Boot policy. | Checks whether Secure Boot is enabled. | Reset the Secure Boot keys to factory settings. |
| VAN Missing -117 | Vanguard is not running and the client closes. | Repairs services if they are missing. | Restart. If it continues, reinstall Vanguard, do a clean boot, or reinstall the game. |
| VAN -104 | Trouble starting, staying connected, or confirming it is ready. | Checks services and date/time. | Restart, check date and time, check vgc start type, reinstall Vanguard, clean boot, reinstall the game, check the connection. |
| VAN -102 | Same as VAN -104. | Checks services and date/time. | Same steps as VAN -104. |
| VAN -101 | The system does not meet the League of Legends requirements. | Reports the Windows version. | Use a compatible computer or system. If it does meet them, contact support. |
| VAN -92 | Same as VAN -104. | Checks services and date/time. | Same steps as VAN -104. |
| VAN -83 | Same as VAN -104. | Checks services and date/time. | Same steps as VAN -104. |
| VAN -81 | Same as VAN -104. | Checks services and date/time. | Same steps as VAN -104. |
| VAN -79 | Same as VAN -104. | Checks services and date/time. | Same steps as VAN -104. |
| VAN -72 | Same as VAN -104. | Checks services and date/time. | Same steps as VAN -104. |
| VAN -1 | Vanguard could not start, or a required service is unavailable. | Repairs services if they are missing. | Reinstall Vanguard and check the vgc start type. |
| VAN 0 | Could not verify that the PC is ready, or initialization failed. | Checks services and Windows. | Update Windows, check vgc start type, reinstall Vanguard, clean boot, reinstall the game, check the connection. |
| VAN 6 | Same as VAN 0. | Checks services and Windows. | Same steps as VAN 0. |
| VAN 25 | Could not complete a startup or trust check. | Checks services, Windows, and security. | Restore Windows security to its normal state, then the usual Vanguard steps. |
| VAN 57 | Vanguard is not running or could not start. | Repairs services if they are missing. | Check the vgc start type, restart, reinstall Vanguard, clean boot, reinstall the game. |
| VAN 59 | Unexpected problem while starting or communicating with the Riot Client. | Service repair flow: processes, signatures, backup, restore vgk if missing, vgc demand start. | Restart the Riot Client. If it continues, reinstall Vanguard and, if needed, the game. |
| VAN 68 | Vanguard lost the connection or session. | Checks services, date/time, and Killer Network Service. | Restart, check date and time, vgc start type, reinstall Vanguard, clean boot, reinstall the game, disable Killer Network Service, check the connection. |
| VAN 84 | Same as VAN 0. | Checks services and Windows. | Same steps as VAN 0. |
| VAN 128 | Could not complete a startup or trust check. | Checks services, Windows, and memory dumps. | Restore Windows security, set memory dump debugging to (none), then the usual steps. |
| VAN 133 | Same as VAN 0. | Checks services and Windows. | Same steps as VAN 0. |
| VAN 135 | Same as VAN 0. | Checks services and Windows. | Same steps as VAN 0. |
| VAN 138 | The game or Vanguard is running in an unsupported virtual machine. | Reports whether the computer looks like a virtual machine. | Use a regular Windows installation. Then reinstall Vanguard, clean boot, firewall, reinstall the game. |
| VAN 140 | Startup or connection problem with the Riot Client and Vanguard. | Checks services and Windows. | Update Windows, change compatibility settings of the shortcut and RiotClientServices.exe, check vgc start type, reinstall Vanguard or the game. |
| VAN 148 | Unexpected problem while starting or checking the system. | Checks services and Windows. | Update Windows, run the Riot Client as administrator, check vgc start type, clean boot, reinstall Vanguard, check the connection, reinstall the game. |
| VAN 152 | Hardware ID (HWID) ban. | Repairs nothing: Riot says reinstalling or restarting does not remove the restriction. | Read Riot's article about HWID bans. |
| VAN 185 | Session or connection problem between the game, the client, and Vanguard. | Checks services. | Check requirements, disconnect controllers, restart the client, sign out on other PCs, restart, reinstall Vanguard, clean boot, connection, reinstall the game. |
| VAN 193 | Problem starting or communicating with the Riot Client. | Checks services and whether vgkbootstatus.dat exists. Does not delete it. | Keep one Riot Client, restart, check vgc start type, restore Windows security, delete vgkbootstatus.dat if it is corrupted, clean boot, reinstall Vanguard or the game. |
| VAN 1067 | Unexpected problem while starting or checking the system. | Checks services and Windows. | Update Windows, disconnect controllers, run the client as administrator, check vgc start type, clean boot, scan for malware, reinstall Vanguard, connection, reinstall the game. |
| VAN 2266 | Same as VAN 0. | Checks services and Windows. | Same steps as VAN 0. |
| VAN 9001 | Vanguard requires TPM 2.0 and does not detect it enabled. | Checks the TPM. | Enable TPM 2.0 using Riot's guide. |
| VAN 9002 | Windows Exploit Protection is disabled. | Tries to read that protection. | Set the system options to the default, remove Riot entries under program settings, and restart. |
| VAN 9003 | Secure Boot is not enabled. | Checks Secure Boot. | Enable Secure Boot using Riot's instructions. |
| VAN 9004 | Windows 10 20H1 or newer is required. | Reports the Windows version. | Install all Windows updates, restart, and launch the game again. |
| VAN 9005 | TPM 2.0, UEFI, and VBS are required. | Checks TPM, Secure Boot, and Memory Integrity. | Enable TPM 2.0, enable Secure Boot, and check Memory Integrity. Restart. |
| VAN 9006 | Windows 10 20H1 or newer is required. | Reports the Windows version. | Install all Windows updates, restart, and launch the game again. |
| VAN 9051 | Internal Vanguard error; the client closes. | Repairs services if they are missing. | Restart. If it persists, reinstall Vanguard. |
| VAN 9090 | TPM 2.0 could not initialize. | Checks the TPM. | Enable or reconfigure TPM 2.0, restart, and launch the game again. |
| VAN 9100 | The game is running in an unsupported virtual machine. | Reports whether the computer looks like a virtual machine. | Use a regular Windows installation and, if needed, reinstall Vanguard. |
| VAN 9101 | Could not verify the system state because of drivers, devices, or software. | Checks Windows and known drivers. | Update drivers, disconnect non-essential devices, clean boot, check that Windows is not modified, and update it. |

## Phase scripts

1. Copy the `scripts/` folder to the Windows PC.
2. Right-click `scripts\ejecutar-todo.ps1` -> **Run with PowerShell** (it elevates itself as Administrator).
3. Follow the phases: backup -> diagnostics -> uninstall -> install -> verification.
4. If you uninstalled Vanguard, **restart the PC** and run `scripts\verificar.ps1`.

## Scripts

| Script | Phase | What it does |
| --- | --- | --- |
| `Repair-Vanguard.ps1` | - | Automatic VAN repair and diagnostics for every listed code |
| `Repair-Vanguard.cmd` | - | Double-click launcher for `Repair-Vanguard.ps1` |
| `scripts/VanCodes.psd1` | - | Catalog of VAN codes, Riot descriptions, checks, and manual steps |
| `scripts/VanSupport.ps1` | - | Catalog loading, detection, and checks |
| `comun.ps1` | - | Shared functions (admin, log, backup dir) |
| `diagnostico.ps1` | 1 | Writes service, driver, registry, and file state to a log |
| `backup-registro.ps1` | 0 | Exports the Vanguard registry keys |
| `restaurar-registro.ps1` | - | Restores a `.reg` backup |
| `desinstalar-completo.ps1` | 2 | Clean uninstall of vgc/vgk (optional `-Reboot`) |
| `instalar-vanguard.ps1` | 3 | Guides the clean installation from the official client |
| `desbanear-limpieza.ps1` | 5.1 | Detects conflicting software; with `-Desinstalar` it removes it |
| `verificar.ps1` | 6 | Final verification (exit 0 = OK, 2 = problems) |
| `reparar-completo.ps1` | - | Phase orchestrator (`-Fase backup\|diagnostico\|desinstalar\|instalar\|verificar\|todo`) |
| `ejecutar-todo.ps1` | - | Bootstrap that elevates itself |

## Requirements

- Windows 10/11 with PowerShell 5.1+ (or PowerShell 7).
- Run as **Administrator**.
- Vanguard is installed from the League of Legends client (there is no official standalone installer).

## Development

```powershell
# Lint
Invoke-ScriptAnalyzer -Path scripts -Severity Error, Warning -Recurse

# Tests
Invoke-Pester -Path tests
```

The full plan is in [PLAN.md](PLAN.md).
