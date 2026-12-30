#Requires -Version 5.1
<#
.SYNOPSIS
    Restores a Vanguard registry backup created by backup-registro.ps1.
.PARAMETER Archivo
    Path to the .reg file to import. If it is missing, the newest desktop backup is used.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Archivo
)

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "restaurar-registro.ps1"

if (-not (Test-Path $Archivo)) {
    $backupDir = Get-VanguardBackupDir
    $candidatos = Get-ChildItem $backupDir -Filter *.reg -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
    if ($candidatos) { $Archivo = $candidatos[0].FullName }
}
if (-not (Test-Path $Archivo)) {
    Write-LogEntry "No .reg backup was found" -Nivel ERROR
    exit 1
}

$salida = & reg.exe import $Archivo 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-LogEntry "Restore OK: $Archivo" -Nivel OK
    Write-LogEntry "Restart the PC to apply the service/driver changes" -Nivel WARN
    exit 0
} else {
    Write-LogEntry "Restore FAILED: $salida" -Nivel ERROR
    exit 2
}
