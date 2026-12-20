#Requires -Version 5.1
<#
.SYNOPSIS
    Restaura un backup de registro de Vanguard creado por backup-registro.ps1.
.PARAMETER Archivo
    Ruta al .reg a importar. Si se omite, usa el backup mas reciente del escritorio.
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
    Write-LogEntry "No se encontro ningun backup .reg" -Nivel ERROR
    exit 1
}

$salida = & reg.exe import $Archivo 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-LogEntry "Restauracion OK: $Archivo" -Nivel OK
    Write-LogEntry "Reinicia el PC para aplicar los cambios de servicio/driver" -Nivel WARN
    exit 0
} else {
    Write-LogEntry "Restauracion FALLIDA: $salida" -Nivel ERROR
    exit 2
}
