#Requires -Version 5.1
<#
.SYNOPSIS
    Exporta (backup) las claves de registro usadas por Riot Vanguard.
.DESCRIPTION
    Guarda .reg de vgc, vgk y Riot Games\Vanguard en el escritorio antes de manipularlas.
    Ejecutar como Administrador.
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
        Write-LogEntry "Clave ausente (normal en instalaciones actuales, no hay nada que respaldar): $clave" -Nivel WARN
    } else {
        Write-LogEntry "Backup FALLIDO (la clave existe pero no se pudo exportar): $clave" -Nivel ERROR
        $fallo = $true
    }
}
if (-not $fallo) { Write-LogEntry "Backup completo en: $backupDir" -Nivel OK }
exit $(if ($fallo) { 2 } else { 0 })
