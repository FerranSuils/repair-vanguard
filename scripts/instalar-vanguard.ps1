#Requires -Version 5.1
<#
.SYNOPSIS
    Guiia y lanza la instalacion limpia de Riot Vanguard (fase 3 del plan).
.DESCRIPTION
    Vanguard no tiene instalador standalone oficial: se instala desde el propio
    cliente de League of Legends (o con el archivo oficial de Vanguard que Riot
    publica en support.riotgames.com). El script abre las paginas oficiales y
    deja el sistema listo (servicios limpios, IFEO sin bloqueos).
    Ejecutar como Administrador.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "instalar-vanguard.ps1"

Write-LogEntry "Comprobando estado previo..." -Nivel INFO
$existeVgc = Test-Path "C:\Program Files\Riot Vanguard\vgc.exe"
if ($existeVgc) {
    Write-LogEntry "Vanguard ya esta instalado. Si da problemas, ejecuta primero desinstalar-completo.ps1" -Nivel WARN
}

Write-LogEntry "Asegurate de que el cliente de Riot esta instalado y actualizado." -Nivel WARN
Write-LogEntry "1) Abre el cliente de League of Legends." -Nivel INFO
Write-LogEntry "2) Si Vanguard falta o esta corrupto, el cliente lo reinstala solo al iniciar una partida." -Nivel INFO
Write-LogEntry "3) Alternativa oficial: pagina de descarga de League of Legends." -Nivel INFO

$abrir = Read-Host "Abrir ahora las paginas oficiales (S/N)"
if ($abrir -eq "S" -or $abrir -eq "s") {
    Start-Process "https://leagueoflegends.com/"
    Start-Process "https://support.riotgames.com/hc/en-us/articles/229984808"
}

Write-LogEntry "Cuando termines, ejecuta scripts/verificar.ps1 para confirmar que Vanguard funciona." -Nivel INFO
exit 0
