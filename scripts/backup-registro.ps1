#Requires -Version 5.1
<#
.SYNOPSIS
    Exports (backs up) the registry keys used by Riot Vanguard.
.DESCRIPTION
    Saves .reg files for vgc, vgk, and Riot Games\Vanguard on the desktop before changing them.
    Run as Administrator.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "backup-registro.ps1"

$backupDir = Get-VanguardBackupDir
$claves = @(
    "HKLM\SYSTEM\CurrentControlSet\Services\vgc",
    "HKLM\SYSTEM\CurrentControlSet\Services\vgk",
    "HKLM\SOFTWARE\Riot Games\Riot Vanguard"
)
$fallo = $false
foreach ($clave in $claves) {
    $destino = Join-Path $backupDir ((($clave -replace '[\\ ]', '_')) + ".reg")
    & reg.exe export $clave $destino /y 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-LogEntry "Backup OK: $clave -> $destino" -Nivel OK
    } elseif (-not (Test-Path ($clave -replace '^(HKLM|HKCU|HKU)\\', '$1:\'))) {
        Write-LogEntry "Key missing (normal on current installations, nothing to back up): $clave" -Nivel WARN
    } else {
        Write-LogEntry "Backup FAILED (the key exists but could not be exported): $clave" -Nivel ERROR
        $fallo = $true
    }
}
if (-not $fallo) { Write-LogEntry "Backup complete in: $backupDir" -Nivel OK }
exit $(if ($fallo) { 2 } else { 0 })
