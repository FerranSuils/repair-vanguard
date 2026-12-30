#Requires -Version 5.1
<#
.SYNOPSIS
    Orchestrator: runs the phases of the Vanguard repair plan.
.DESCRIPTION
    Usage: reparar-completo.ps1 [-Fase <name>]
    Phases: backup | diagnostico | desinstalar | instalar | verificar | todo
    By default it runs 'todo' (backup -> diagnostico; if Vanguard is healthy, it stops;
    if there are problems, desinstalar -> instalar).
    Run as Administrator.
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
    Write-LogEntry "=== Phase: $NombreScript $($Parametros -join ' ') ===" -Nivel INFO
    & "$PSScriptRoot\$NombreScript" @Parametros
    Write-LogEntry "End of phase: $NombreScript (exit=$LASTEXITCODE)" -Nivel INFO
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
        if ($LASTEXITCODE -eq 0) {
            Write-LogEntry "Vanguard is healthy: no repair is needed. If you still want a clean reinstall: reparar-completo.ps1 -Fase desinstalar" -Nivel OK
            exit 0
        }
        Invoke-Fase "desinstalar-completo.ps1"
        Invoke-Fase "instalar-vanguard.ps1"
        Write-LogEntry "If you just uninstalled, restart the PC and then run: reparar-completo.ps1 -Fase verificar" -Nivel WARN
    }
}
exit 0
