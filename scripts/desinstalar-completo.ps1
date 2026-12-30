#Requires -Version 5.1
<#
.SYNOPSIS
    Complete clean uninstall of Riot Vanguard (plan phase 2).
.DESCRIPTION
    Stops and deletes the vgc/vgk services, leftover processes, folders, registry
    keys, and startup entries. The PC must be restarted afterwards to
    release vgk.sys. Run as Administrator.
.PARAMETER Reboot
    Restarts the PC automatically when finished.
#>
[CmdletBinding()]
param(
    [switch] $Reboot
)

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "desinstalar-completo.ps1"

$backupDir = Get-VanguardBackupDir
$logFile = Join-Path $backupDir "desinstalacion-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"

Write-LogEntry "Starting complete Vanguard uninstall" -LogFile $logFile

# Automatic registry backup before changing anything
& "$PSScriptRoot\backup-registro.ps1"

# 1) Stop and delete services
# sc.exe stop returns STOP_PENDING immediately; Stop-Service waits for STOPPED and vgk can block indefinitely
Write-LogEntry "Deleting vgc/vgk services..." -LogFile $logFile
foreach ($svc in "vgc", "vgk") {
    & sc.exe stop $svc 2>&1 | Out-Null
    $salida = & sc.exe delete $svc 2>&1
    $texto = ($salida | Out-String).Trim()
    if ($LASTEXITCODE -eq 0) {
        Write-LogEntry "sc delete ${svc}: OK ($texto)" -Nivel OK -LogFile $logFile
    } elseif ($texto -match "marked for deletion|1072") {
        Write-LogEntry "sc delete ${svc}: marked for deletion (the PC must be restarted)" -Nivel OK -LogFile $logFile
    } elseif ($texto -match "1060|does not exist|no longer exist") {
        Write-LogEntry "Service ${svc}: no longer exists" -Nivel OK -LogFile $logFile
    } else {
        Write-LogEntry "sc delete ${svc}: $texto" -Nivel WARN -LogFile $logFile
    }
    if (Get-Service -Name $svc -ErrorAction SilentlyContinue) {
        Set-Service -Name $svc -StartupType Disabled -ErrorAction SilentlyContinue
        Write-LogEntry "Service ${svc}: still present, disabled as a safety net" -Nivel WARN -LogFile $logFile
    }
}
Write-LogEntry "Services processed without waiting: vgk may stay loaded in memory until restart" -Nivel WARN -LogFile $logFile

# 2) Leftover processes
Write-LogEntry "Stopping leftover processes..." -LogFile $logFile
foreach ($proc in "vgtray", "vgc", "vgk", "RiotClientServices") {
    & taskkill /f /im "$proc.exe" 2>$null | Out-Null
}
Write-LogEntry "Processes cleaned" -Nivel OK -LogFile $logFile

# 3) Folders
# Files in use (loaded vgk.sys) are scheduled for deletion on restart via MoveFileEx
if (-not ("RiotVanguard.ArchivoEnReinicio" -as [type])) {
    Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace RiotVanguard {
    public static class ArchivoEnReinicio {
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        public static extern bool MoveFileEx(string lpExistingFileName, string lpNewFileName, int dwFlags);
    }
}
'@
}
$flagBorrarAlReiniciar = 0x4
$pendientesReinicio = @()

Write-LogEntry "Deleting Vanguard folders..." -LogFile $logFile
foreach ($dir in "C:\Program Files\Riot Vanguard", "$env:ProgramData\Riot Games\Vanguard") {
    if (-not (Test-Path $dir)) { continue }
    Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path $dir)) {
        Write-LogEntry "Deleted: $dir" -Nivel OK -LogFile $logFile
        continue
    }
    Write-LogEntry "Locked items remain in $dir (driver in use)" -Nivel WARN -LogFile $logFile
    Get-ChildItem $dir -File -ErrorAction SilentlyContinue | ForEach-Object {
        $programado = [RiotVanguard.ArchivoEnReinicio]::MoveFileEx($_.FullName, $null, $flagBorrarAlReiniciar)
        if ($programado) {
            $pendientesReinicio += $_.FullName
            Write-LogEntry "Scheduled for deletion on restart: $($_.FullName)" -Nivel OK -LogFile $logFile
        } else {
            Write-LogEntry "Could not schedule deletion of $($_.FullName)" -Nivel WARN -LogFile $logFile
        }
    }
}
if ($pendientesReinicio.Count -gt 0) {
    Write-LogEntry "Pending deletion on the next startup: $($pendientesReinicio -join ', ')" -Nivel WARN -LogFile $logFile
}

# 4) Registry
Write-LogEntry "Cleaning registry keys..." -LogFile $logFile
foreach ($clave in "HKLM:\SYSTEM\CurrentControlSet\Services\vgc",
                   "HKLM:\SYSTEM\CurrentControlSet\Services\vgk",
                   "HKLM:\SOFTWARE\Riot Games\Riot Vanguard") {
    if (Test-Path $clave) { Remove-Item $clave -Recurse -Force -ErrorAction SilentlyContinue }
}
Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue |
    Where-Object { $_.PSChildName -like "*Vanguard*" } | ForEach-Object { Remove-Item $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue }
Write-LogEntry "Registry cleaned" -Nivel OK -LogFile $logFile

# 5) Startup
Remove-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "Riot Vanguard" -ErrorAction SilentlyContinue
Write-LogEntry "Startup entry removed" -Nivel OK -LogFile $logFile

Write-LogEntry "Uninstall completed. Log: $logFile" -Nivel OK
if ($pendientesReinicio.Count -gt 0) {
    Write-LogEntry "There are $($pendientesReinicio.Count) file(s) that will only be released after restarting the PC" -Nivel WARN
} else {
    Write-LogEntry "Everything deleted, no files waiting" -Nivel OK
}
Write-LogEntry "IMPORTANT: restart the PC before reinstalling Vanguard" -Nivel WARN

if ($Reboot) {
    Write-LogEntry "Restarting in 10 seconds..." -Nivel WARN
    Start-Sleep -Seconds 10
    Restart-Computer -Force
}
exit 0
