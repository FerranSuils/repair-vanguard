#Requires -Version 5.1
<#
.SYNOPSIS
    Bootstrap: se auto-eleva como Administrador y ejecuta reparar-completo.ps1.
.DESCRIPTION
    Doble clic derecho > 'Ejecutar con PowerShell' funciona: el script se
    relanza elevado automaticamente.
#>
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
       ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

& "$PSScriptRoot\reparar-completo.ps1" -Fase todo
Read-Host "Pulsa Enter para salir"
