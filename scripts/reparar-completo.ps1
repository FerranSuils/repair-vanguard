#Requires -Version 5.1
<#
.SYNOPSIS
    Orquestador: ejecuta las fases del plan de reparacion de Vanguard.
.DESCRIPTION
    Uso: reparar-completo.ps1 [-Fase <nombre>]
    Fases: backup | diagnostico | desinstalar | instalar | verificar | todo
    Por defecto ejecuta 'todo' (backup -> diagnostico -> desinstalar -> instalar -> verificar).
    Ejecutar como Administrador.
#>
[CmdletBinding()]
param(
    [ValidateSet("backup", "diagnostico", "desinstalar", "instalar", "verificar", "todo")]
    [string] $Fase = "todo"
)

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "reparar-completo.ps1"

function Invoke-Fase {
    param([string] $NombreScript, [string[]] $Parametros = @())
    Write-LogEntry "=== Fase: $NombreScript $($Parametros -join ' ') ===" -Nivel INFO
    & "$PSScriptRoot\$NombreScript" @Parametros
    Write-LogEntry "Fin de fase: $NombreScript (exit=$LASTEXITCODE)" -Nivel INFO
}

switch ($Fase) {
    "backup"      { Invoke-Fase "backup-registro.ps1" }
    "diagnostico" { Invoke-Fase "diagnostico.ps1" }
    "desinstalar" { Invoke-Fase "desinstalar-completo.ps1" }
    "instalar"    { Invoke-Fase "instalar-vanguard.ps1" }
    "verificar"   { Invoke-Fase "verificar.ps1" }
    "todo" {
        Invoke-Fase "backup-registro.ps1"
        Invoke-Fase "diagnostico.ps1"
        Invoke-Fase "desinstalar-completo.ps1"
        Invoke-Fase "instalar-vanguard.ps1"
        Write-LogEntry "Si acabas de desinstalar, reinicia el PC y luego ejecuta: reparar-completo.ps1 -Fase verificar" -Nivel WARN
    }
}
exit 0
