#Requires -Version 5.1
<#
.SYNOPSIS
    Guides and starts a clean Riot Vanguard installation (plan phase 3).
.DESCRIPTION
    Vanguard has no official standalone installer: it is installed from the
    League of Legends client (or with the official Vanguard file that Riot
    publishes on support.riotgames.com). The script opens the official pages and
    leaves the system ready.
    Run as Administrator.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "instalar-vanguard.ps1"

Write-LogEntry "Checking previous state..." -Nivel INFO
$existeVgc = Test-Path "C:\Program Files\Riot Vanguard\vgc.exe"
if ($existeVgc) {
    Write-LogEntry "Vanguard is already installed. If it has problems, run desinstalar-completo.ps1 first" -Nivel WARN
}

Write-LogEntry "Make sure the Riot Client is installed and up to date." -Nivel WARN
Write-LogEntry "1) Open the League of Legends client." -Nivel INFO
Write-LogEntry "2) If Vanguard is missing or corrupted, the client reinstalls it when a match starts." -Nivel INFO
Write-LogEntry "3) Official alternative: the League of Legends download page." -Nivel INFO

$abrir = Read-Host "Open the official pages now? (Y/N)"
if ($abrir -eq "Y" -or $abrir -eq "y") {
    Start-Process "https://leagueoflegends.com/"
    Start-Process "https://support.riotgames.com/hc/en-us/articles/229984808"
}

Write-LogEntry "When you finish, run scripts/verificar.ps1 to confirm that Vanguard works." -Nivel INFO
exit 0
