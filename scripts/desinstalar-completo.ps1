#Requires -Version 5.1
<#
.SYNOPSIS
    Desinstalacion completa y limpia de Riot Vanguard (fase 2 del plan).
.DESCRIPTION
    Para y elimina los servicios vgc/vgk, procesos residuales, carpetas, claves de
    registro y entradas de arranque. Requiere reiniciar el PC al terminar para
    liberar vgk.sys. Ejecutar como Administrador.
.PARAMETER Reboot
    Reinicia el PC automaticamente al finalizar.
#>
[CmdletBinding()]
param(
    [switch] $Reboot
)

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "desinstalar-completo.ps1"

$backupDir = Get-VanguardBackupDir
$logFile = Join-Path $backupDir "desinstalacion-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"

Write-LogEntry "Iniciando desinstalacion completa de Vanguard" -LogFile $logFile

# Backup automatico de registro antes de tocar nada
& "$PSScriptRoot\backup-registro.ps1"

# 1) Parar y deshabilitar servicios
Write-LogEntry "Parando y eliminando servicios vgc/vgk..." -LogFile $logFile
Stop-Service vgc -Force -ErrorAction SilentlyContinue
Set-Service vgc -StartupType Disabled -ErrorAction SilentlyContinue
& sc.exe delete vgc 2>&1 | Out-Null
Stop-Service vgk -Force -ErrorAction SilentlyContinue
& sc.exe delete vgk 2>&1 | Out-Null
Write-LogEntry "Servicios eliminados (vgk queda 'marked for deletion' hasta reiniciar)" -Nivel OK -LogFile $logFile

# 2) Procesos residuales
Write-LogEntry "Matando procesos residuales..." -LogFile $logFile
foreach ($proc in "vgtray", "vgc", "vgk", "RiotClientServices") {
    & taskkill /f /im "$proc.exe" 2>$null | Out-Null
}
Write-LogEntry "Procesos limpiados" -Nivel OK -LogFile $logFile

# 3) Carpetas
Write-LogEntry "Borrando carpetas de Vanguard..." -LogFile $logFile
foreach ($dir in "C:\Program Files\Riot Vanguard", "$env:ProgramData\Riot Games\Vanguard") {
    if (Test-Path $dir) {
        Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
        Write-LogEntry "Borrado: $dir" -Nivel OK -LogFile $logFile
    }
}

# 4) Registro
Write-LogEntry "Limpiando claves de registro..." -LogFile $logFile
foreach ($clave in "HKLM:\SYSTEM\CurrentControlSet\Services\vgc",
                   "HKLM:\SYSTEM\CurrentControlSet\Services\vgk",
                   "HKLM:\SOFTWARE\Riot Games\Riot Vanguard") {
    if (Test-Path $clave) { Remove-Item $clave -Recurse -Force -ErrorAction SilentlyContinue }
}
Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue |
    Where-Object { $_.PSChildName -like "*Vanguard*" } | ForEach-Object { Remove-Item $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue }
Write-LogEntry "Registro limpiado" -Nivel OK -LogFile $logFile

# 5) Arranque
Remove-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "Riot Vanguard" -ErrorAction SilentlyContinue
Write-LogEntry "Entrada de arranque eliminada" -Nivel OK -LogFile $logFile

Write-LogEntry "Desinstalacion completa. Log: $logFile" -Nivel OK
Write-LogEntry "IMPORTANTE: reinicia el PC antes de reinstalar Vanguard" -Nivel WARN

if ($Reboot) {
    Write-LogEntry "Reiniciando en 10 segundos..." -Nivel WARN
    Start-Sleep -Seconds 10
    Restart-Computer -Force
}
exit 0
