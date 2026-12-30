#Requires -Version 5.1
<#
.SYNOPSIS
    Diagnoses the state of Riot Vanguard (services, driver, registry, files).
.DESCRIPTION
    Writes a full log on the desktop and classifies the installation state.
    Run as Administrator.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "diagnostico.ps1"

$backupDir = Get-VanguardBackupDir
$logFile = Join-Path $backupDir "diagnostico-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
$fallos = @()
$dirVanguard = "C:\Program Files\Riot Vanguard"
$instalacionAusente = -not (Test-Path $dirVanguard)

Write-LogEntry "Starting Riot Vanguard diagnostics" -LogFile $logFile
if ($instalacionAusente) {
    Write-LogEntry "Vanguard is NOT installed (missing $dirVanguard): the warnings below are the expected state after desinstalar-completo.ps1, not a corrupted installation" -Nivel WARN -LogFile $logFile
}

# --- Services and driver ---
Write-LogEntry "--- Services ---" -LogFile $logFile
foreach ($svc in "vgc", "vgk") {
    $query = & sc.exe query $svc 2>&1
    $qc = & sc.exe qc $svc 2>&1
    Write-LogEntry "sc query $svc :" -LogFile $logFile
    $query | ForEach-Object { Write-LogEntry "  $_" -LogFile $logFile }
    Write-LogEntry "sc qc $svc :" -LogFile $logFile
    $qc | ForEach-Object { Write-LogEntry "  $_" -LogFile $logFile }
    $enEjecucion = [bool]($query -match "RUNNING")
    if ($enEjecucion) {
        Write-LogEntry "Service '$svc': running" -Nivel OK -LogFile $logFile
    } elseif ($svc -eq "vgc") {
        Write-LogEntry "Service 'vgc' stopped: normal (demand start, starts only when a match is played)" -Nivel WARN -LogFile $logFile
    } elseif (-not $instalacionAusente) {
        $fallos += "Driver 'vgk' is NOT running (run: sc start vgk)"
        Write-LogEntry "Driver 'vgk' is NOT running" -Nivel ERROR -LogFile $logFile
    } else {
        Write-LogEntry "Driver 'vgk' missing: expected after desinstalar-completo.ps1" -Nivel WARN -LogFile $logFile
    }
}

# --- Registry ---
Write-LogEntry "--- Registry ---" -LogFile $logFile
$regVgc = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" -ErrorAction SilentlyContinue
$regVgk = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgk" -ErrorAction SilentlyContinue
if ($regVgc) { Write-LogEntry "vgc Start=$($regVgc.Start) ImagePath=$($regVgc.ImagePath)" -LogFile $logFile }
elseif ($instalacionAusente) { Write-LogEntry "Registry key for 'vgc' missing: expected after desinstalar-completo.ps1" -Nivel WARN -LogFile $logFile }
else { $fallos += "Missing registry key HKLM\...\Services\vgc" }
if ($regVgk) { Write-LogEntry "vgk Start=$($regVgk.Start) ImagePath=$($regVgk.ImagePath)" -LogFile $logFile }
elseif ($instalacionAusente) { Write-LogEntry "Registry key for 'vgk' missing: expected after desinstalar-completo.ps1" -Nivel WARN -LogFile $logFile }
else { $fallos += "Missing registry key HKLM\...\Services\vgk" }
$regRiot = Get-ItemProperty "HKLM:\SOFTWARE\Riot Games\Riot Vanguard" -ErrorAction SilentlyContinue
if ($regRiot) { Write-LogEntry "Riot Vanguard (SOFTWARE): present" -LogFile $logFile }
else { Write-LogEntry "Riot Vanguard (SOFTWARE): not found" -Nivel WARN -LogFile $logFile }

# --- Files ---
Write-LogEntry "--- Files ---" -LogFile $logFile
$archivos = @{
    "vgc.exe"            = "C:\Program Files\Riot Vanguard\vgc.exe"
    "vgk.sys"            = "C:\Program Files\Riot Vanguard\vgk.sys"
    "vgtray.exe"         = "C:\Program Files\Riot Vanguard\vgtray.exe"
}
$archivosFaltan = @()
foreach ($par in $archivos.GetEnumerator()) {
    $existe = Test-Path $par.Value
    $tam = if ($existe) { (Get-Item $par.Value).Length } else { 0 }
    Write-LogEntry "$($par.Key): exists=$existe size=$tam" -LogFile $logFile
    if (-not $existe -or $tam -eq 0) { $archivosFaltan += $par.Key }
}
if ($instalacionAusente) {
    Write-LogEntry "Vanguard files missing: expected after desinstalar-completo.ps1" -Nivel WARN -LogFile $logFile
} elseif ($archivosFaltan.Count -gt 0) {
    $fallos += "Corrupt or missing files: $($archivosFaltan -join ', ')"
}

# --- Uninstall entry ---
Write-LogEntry "--- Uninstall entry ---" -LogFile $logFile
$uninstall = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -like "*Vanguard*" }
if ($uninstall) { Write-LogEntry "UninstallString: $($uninstall.UninstallString)" -LogFile $logFile }
else { Write-LogEntry "No uninstall entry registered" -Nivel WARN -LogFile $logFile }

# --- IFEO ---
Write-LogEntry "--- IFEO ---" -LogFile $logFile
$ifeo = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options" -Name DevOverrideEnable -ErrorAction SilentlyContinue
if ($ifeo) { Write-LogEntry "DevOverrideEnable=$($ifeo.DevOverrideEnable)" -LogFile $logFile }
else { Write-LogEntry "DevOverrideEnable not set (OK)" -Nivel OK -LogFile $logFile }

# --- Secure Boot ---
Write-LogEntry "--- Secure Boot ---" -LogFile $logFile
try {
    $sb = Confirm-SecureBootUEFI -ErrorAction Stop
    Write-LogEntry "Confirm-SecureBootUEFI: $sb" -LogFile $logFile
} catch {
    Write-LogEntry "Confirm-SecureBootUEFI: could not be checked (access denied or administrator rights are required, or the system is not UEFI)" -Nivel WARN -LogFile $logFile
}

# --- Final classification ---
Write-LogEntry "--- RESULT ---" -LogFile $logFile
if ($instalacionAusente) {
    $fallos += "Vanguard is not installed (run scripts/instalar-vanguard.ps1 after restarting)"
}
if ($fallos.Count -eq 0) {
    Write-LogEntry "Vanguard installation is in a correct state. Log: $logFile" -Nivel OK
    exit 0
} else {
    Write-LogEntry "Problems detected ($($fallos.Count)):" -Nivel ERROR -LogFile $logFile
    $fallos | ForEach-Object { Write-LogEntry "  - $_" -Nivel ERROR -LogFile $logFile }
    Write-LogEntry "Full log: $logFile" -LogFile $logFile
    exit 2
}
