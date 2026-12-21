#Requires -Version 5.1
<#
.SYNOPSIS
    Diagnostica el estado de Riot Vanguard (servicios, driver, registro, archivos).
.DESCRIPTION
    Genera un log completo en el escritorio y clasifica el estado de la instalacion.
    Ejecutar como Administrador.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "diagnostico.ps1"

$backupDir = Get-VanguardBackupDir
$logFile = Join-Path $backupDir "diagnostico-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
$fallos = @()

Write-LogEntry "Iniciando diagnostico de Riot Vanguard" -LogFile $logFile

# --- Servicios y driver ---
Write-LogEntry "--- Servicios ---" -LogFile $logFile
foreach ($svc in "vgc", "vgk") {
    $query = & sc.exe query $svc 2>&1
    $qc = & sc.exe qc $svc 2>&1
    Write-LogEntry "sc query $svc :" -LogFile $logFile
    $query | ForEach-Object { Write-LogEntry "  $_" -LogFile $logFile }
    Write-LogEntry "sc qc $svc :" -LogFile $logFile
    $qc | ForEach-Object { Write-LogEntry "  $_" -LogFile $logFile }
    $enEjecucion = [bool]($query -match "RUNNING")
    if ($enEjecucion) {
        Write-LogEntry "Servicio '$svc': en ejecucion" -Nivel OK -LogFile $logFile
    } elseif ($svc -eq "vgc") {
        Write-LogEntry "Servicio 'vgc' parado: normal (inicio bajo demanda, arranca solo al jugar una partida)" -Nivel WARN -LogFile $logFile
    } else {
        $fallos += "Driver 'vgk' NO esta en ejecucion (ejecuta: sc start vgk)"
        Write-LogEntry "Driver 'vgk' NO en ejecucion" -Nivel ERROR -LogFile $logFile
    }
}

# --- Registro ---
Write-LogEntry "--- Registro ---" -LogFile $logFile
$regVgc = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" -ErrorAction SilentlyContinue
$regVgk = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgk" -ErrorAction SilentlyContinue
if ($regVgc) { Write-LogEntry "vgc Start=$($regVgc.Start) ImagePath=$($regVgc.ImagePath)" -LogFile $logFile }
else { $fallos += "Falta la clave de registro HKLM\...\Services\vgc" }
if ($regVgk) { Write-LogEntry "vgk Start=$($regVgk.Start) ImagePath=$($regVgk.ImagePath)" -LogFile $logFile }
else { $fallos += "Falta la clave de registro HKLM\...\Services\vgk" }
$regRiot = Get-ItemProperty "HKLM:\SOFTWARE\Riot Games\Riot Vanguard" -ErrorAction SilentlyContinue
if ($regRiot) { Write-LogEntry "Riot Vanguard (SOFTWARE): presente" -LogFile $logFile }
else { Write-LogEntry "Riot Vanguard (SOFTWARE): no encontrado" -Nivel WARN -LogFile $logFile }

# --- Archivos ---
Write-LogEntry "--- Archivos ---" -LogFile $logFile
$archivos = @{
    "vgc.exe"            = "C:\Program Files\Riot Vanguard\vgc.exe"
    "vgk.sys"            = "C:\Program Files\Riot Vanguard\vgk.sys"
    "vgtray.exe"         = "C:\Program Files\Riot Vanguard\vgtray.exe"
}
foreach ($par in $archivos.GetEnumerator()) {
    $existe = Test-Path $par.Value
    $tam = if ($existe) { (Get-Item $par.Value).Length } else { 0 }
    Write-LogEntry "$($par.Key): existe=$existe tamano=$tam" -LogFile $logFile
    if (-not $existe -or $tam -eq 0) { $fallos += "Archivo corrupto/ausente: $($par.Key)" }
}

# --- Entrada de desinstalacion ---
Write-LogEntry "--- Entrada de desinstalacion ---" -LogFile $logFile
$uninstall = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -like "*Vanguard*" }
if ($uninstall) { Write-LogEntry "UninstallString: $($uninstall.UninstallString)" -LogFile $logFile }
else { Write-LogEntry "Sin entrada de desinstalacion registrada" -Nivel WARN -LogFile $logFile }

# --- IFEO ---
Write-LogEntry "--- IFEO ---" -LogFile $logFile
$ifeo = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options" -Name DevOverrideEnable -ErrorAction SilentlyContinue
if ($ifeo) { Write-LogEntry "DevOverrideEnable=$($ifeo.DevOverrideEnable)" -LogFile $logFile }
else { Write-LogEntry "DevOverrideEnable no definido (correcto)" -Nivel OK -LogFile $logFile }

# --- Secure Boot ---
Write-LogEntry "--- Secure Boot ---" -LogFile $logFile
$sb = & Confirm-SecureBootUEFI 2>&1
Write-LogEntry "Confirm-SecureBootUEFI: $sb" -LogFile $logFile

# --- Clasificacion final ---
Write-LogEntry "--- RESULTADO ---" -LogFile $logFile
if ($fallos.Count -eq 0) {
    Write-LogEntry "Instalacion de Vanguard en estado correcto. Log: $logFile" -Nivel OK
    exit 0
} else {
    Write-LogEntry "Problemas detectados ($($fallos.Count)):" -Nivel ERROR -LogFile $logFile
    $fallos | ForEach-Object { Write-LogEntry "  - $_" -Nivel ERROR -LogFile $logFile }
    Write-LogEntry "Log completo: $logFile" -LogFile $logFile
    exit 2
}
