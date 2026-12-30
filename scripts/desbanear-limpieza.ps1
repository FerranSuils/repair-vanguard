#Requires -Version 5.1
<#
.SYNOPSIS
    Plan phase 5.1: detects software that can cause Vanguard false positives or bans
    and offers to uninstall it.
.DESCRIPTION
    By default it only REPORTS. With -Desinstalar it asks and removes
    matching software from the list. Run as Administrator.
.PARAMETER Desinstalar
    Enables the interactive uninstall mode.
#>
[CmdletBinding()]
param(
    [switch] $Desinstalar
)

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "desbanear-limpieza.ps1"

# Software patterns known to cause false positives with Vanguard
$patrones = @(
    "Cheat Engine", "WeMod", "Cheat Happens", "ArtMoney",
    "AutoHotkey", "Punto & Click", "AutoIt",
    "MSI Afterburner", "RTSS", "RivaTuner",
    "Overwolf", "Discord"
)

Write-LogEntry "Scanning installed software..." -Nivel INFO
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
        Write-LogEntry "Detected: $patron" -Nivel WARN
        $encontrados += $coincidencias
    }
}

if ($encontrados.Count -eq 0) {
    Write-LogEntry "No conflicting software found." -Nivel OK
    exit 0
}

if (-not $Desinstalar) {
    Write-LogEntry "Report mode. Run with -Desinstalar to uninstall the detected software." -Nivel INFO
    exit 0
}

foreach ($app in $encontrados) {
    $responder = Read-Host "Uninstall '$($app.DisplayName)'? (Y/N)"
    if ($responder -ne "Y" -and $responder -ne "y") { continue }
    if (-not $app.UninstallString) {
        Write-LogEntry "No uninstall string for '$($app.DisplayName)', uninstall it manually" -Nivel WARN
        continue
    }
    Write-LogEntry "Uninstalling '$($app.DisplayName)'..." -Nivel INFO
    try {
        $argsDesinst = if ($app.UninstallString -match 'MsiExec\.exe') { "/quiet /norestart" } else { "/S" }
        Start-Process -FilePath "cmd.exe" -ArgumentList "/c `"$($app.UninstallString)`" $argsDesinst" -Wait
        Write-LogEntry "Uninstalled: $($app.DisplayName)" -Nivel OK
    } catch {
        Write-LogEntry "Failed to uninstall '$($app.DisplayName)': $_" -Nivel ERROR
    }
}
Write-LogEntry "Uninstall process finished" -Nivel OK
exit 0
