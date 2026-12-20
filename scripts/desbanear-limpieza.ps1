#Requires -Version 5.1
<#
.SYNOPSIS
    Fase 5.1 del plan: detecta software que puede provocar falsos positivos/bans
    por Vanguard y ofrece desinstalarlo.
.DESCRIPTION
    Por defecto solo INFORMA (modo reporte). Con -Desinstalar pregunta y elimina
    el software compatible de la lista. Ejecutar como Administrador.
.PARAMETER Desinstalar
    Habilita el modo interactivo de desinstalacion.
#>
[CmdletBinding()]
param(
    [switch] $Desinstalar
)

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "desbanear-limpieza.ps1"

# Patrones de software conocido por causar falsos positivos con Vanguard
$patrones = @(
    "Cheat Engine", "WeMod", "Cheat Happens", "ArtMoney",
    "AutoHotkey", "Punto & Click", "AutoIt",
    "MSI Afterburner", "RTSS", "RivaTuner",
    "Overwolf", "Discord"
)

Write-LogEntry "Escaneando software instalado..." -Nivel INFO
$uninstallRoots = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
)
$todos = Get-ItemProperty $uninstallRoots -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName } | Select-Object DisplayName, DisplayVersion, UninstallString, PSPath

$encontrados = @()
foreach ($patron in $patrones) {
    $coincidencias = $todos | Where-Object { $_.DisplayName -like "*$patron*" }
    if ($coincidencias) {
        Write-LogEntry "Detectado: $patron" -Nivel WARN
        $encontrados += $coincidencias
    }
}

if ($encontrados.Count -eq 0) {
    Write-LogEntry "No se encontro software conflictivo. Listo para jugar sin riesgo de falsos positivos." -Nivel OK
    exit 0
}

if (-not $Desinstalar) {
    Write-LogEntry "Modo reporte. Ejecuta con -Desinstalar para desinstalar el software detectado." -Nivel INFO
    exit 0
}

foreach ($app in $encontrados) {
    $responder = Read-Host "¿Desinstalar '$($app.DisplayName)'? (S/N)"
    if ($responder -ne "S" -and $responder -ne "s") { continue }
    if (-not $app.UninstallString) {
        Write-LogEntry "Sin uninstallString para '$($app.DisplayName)', desinstala manualmente" -Nivel WARN
        continue
    }
    Write-LogEntry "Desinstalando '$($app.DisplayName)'..." -Nivel INFO
    try {
        $argsDesinst = if ($app.UninstallString -match 'MsiExec\.exe') { "/quiet /norestart" } else { "/S" }
        Start-Process -FilePath "cmd.exe" -ArgumentList "/c `"$($app.UninstallString)`" $argsDesinst" -Wait
        Write-LogEntry "Desinstalado: $($app.DisplayName)" -Nivel OK
    } catch {
        Write-LogEntry "Fallo al desinstalar '$($app.DisplayName)': $_" -Nivel ERROR
    }
}
Write-LogEntry "Proceso de desinstalacion finalizado" -Nivel OK
exit 0
