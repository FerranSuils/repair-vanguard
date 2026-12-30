#Requires -Version 5.1
<#
.SYNOPSIS
    Bootstrap: elevates itself as Administrator and runs reparar-completo.ps1.
.DESCRIPTION
    Right-click > 'Run with PowerShell' works: the script
    relaunches itself elevated automatically.
#>
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
       ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

& "$PSScriptRoot\reparar-completo.ps1" -Fase todo
Read-Host "Press Enter to exit"
