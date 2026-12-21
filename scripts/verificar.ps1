#Requires -Version 5.1
<#
.SYNOPSIS
    Verificacion final tras reparar/reinstalar Vanguard (fase 6 del plan).
.DESCRIPTION
    Comprueba servicios, driver, archivos, Secure Boot y arranque.
    Codigo de salida: 0 = todo OK, 2 = hay problemas.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "verificar.ps1"

$fallos = @()

$vgk = & sc.exe query vgk 2>&1
if ([bool]($vgk -match "RUNNING")) { Write-LogEntry "vgk en ejecucion" -Nivel OK }
else { $fallos += "vgk NO esta en ejecucion (ejecuta: sc start vgk)"; Write-LogEntry "vgk NO en ejecucion" -Nivel ERROR }

$vgc = Get-Service vgc -ErrorAction SilentlyContinue
if ($vgc -and $vgc.Status -eq "Running") { Write-LogEntry "vgc en ejecucion" -Nivel OK }
else { Write-LogEntry "vgc parado: normal si no hay partida en curso (inicio bajo demanda)" -Nivel WARN }

foreach ($par in @{ "vgc.exe"   = "C:\Program Files\Riot Vanguard\vgc.exe";
                    "vgk.sys"    = "C:\Program Files\Riot Vanguard\vgk.sys";
                    "vgtray.exe" = "C:\Program Files\Riot Vanguard\vgtray.exe" }.GetEnumerator()) {
    if (Test-Path $par.Value) { Write-LogEntry "$($par.Key): presente" -Nivel OK }
    else { $fallos += "Falta $($par.Key)"; Write-LogEntry "Falta $($par.Key)" -Nivel ERROR }
}

if (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" -Name Start -ErrorAction SilentlyContinue) {
    Write-LogEntry "Clave de registro vgc: presente" -Nivel OK
} else { $fallos += "Falta clave de registro vgc"; Write-LogEntry "Falta clave vgc" -Nivel ERROR }

$sb = & Confirm-SecureBootUEFI 2>&1
Write-LogEntry "Secure Boot: $sb" -Nivel $(if ($sb -eq $true) { "OK" } else { "WARN" })

if ($fallos.Count -eq 0) {
    Write-LogEntry "Todo correcto. Abre el cliente de LoL y comprueba que Vanguard arranca sin errores." -Nivel OK
    exit 0
} else {
    Write-LogEntry "Problemas ($($fallos.Count)):" -Nivel ERROR
    $fallos | ForEach-Object { Write-LogEntry "  - $_" -Nivel ERROR }
    Write-LogEntry "Ejecuta scripts/diagnostico.ps1 y revisa el log." -Nivel WARN
    exit 2
}
