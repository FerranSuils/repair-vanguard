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

# 1) Parar y eliminar servicios
# sc.exe stop devuelve STOP_PENDING al instante; Stop-Service espera a STOPPED y vgk puede bloquearse indefinidamente
Write-LogEntry "Eliminando servicios vgc/vgk..." -LogFile $logFile
foreach ($svc in "vgc", "vgk") {
    & sc.exe stop $svc 2>&1 | Out-Null
    $salida = & sc.exe delete $svc 2>&1
    $texto = ($salida | Out-String).Trim()
    if ($LASTEXITCODE -eq 0) {
        Write-LogEntry "sc delete ${svc}: OK ($texto)" -Nivel OK -LogFile $logFile
    } elseif ($texto -match "marked for deletion|1072") {
        Write-LogEntry "sc delete ${svc}: marcado para eliminacion (requiere reiniciar el PC)" -Nivel OK -LogFile $logFile
    } elseif ($texto -match "1060|does not exist|no longer exist") {
        Write-LogEntry "Servicio ${svc}: ya no existe" -Nivel OK -LogFile $logFile
    } else {
        Write-LogEntry "sc delete ${svc}: $texto" -Nivel WARN -LogFile $logFile
    }
    if (Get-Service -Name $svc -ErrorAction SilentlyContinue) {
        Set-Service -Name $svc -StartupType Disabled -ErrorAction SilentlyContinue
        Write-LogEntry "Servicio ${svc}: sigue presente, se ha deshabilitado como red de seguridad" -Nivel WARN -LogFile $logFile
    }
}
Write-LogEntry "Servicios procesados sin espera activa: vgk puede seguir cargado en memoria hasta reiniciar" -Nivel WARN -LogFile $logFile

# 2) Procesos residuales
Write-LogEntry "Matando procesos residuales..." -LogFile $logFile
foreach ($proc in "vgtray", "vgc", "vgk", "RiotClientServices") {
    & taskkill /f /im "$proc.exe" 2>$null | Out-Null
}
Write-LogEntry "Procesos limpiados" -Nivel OK -LogFile $logFile

# 3) Carpetas
# Los archivos en uso (vgk.sys cargado) se programan para borrarse en el reinicio via MoveFileEx
if (-not ("RiotVanguard.ArchivoEnReinicio" -as [type])) {
    Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace RiotVanguard {
    public static class ArchivoEnReinicio {
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        public static extern bool MoveFileEx(string lpExistingFileName, string lpNewFileName, int dwFlags);
    }
}
'@
}
$flagBorrarAlReiniciar = 0x4
$pendientesReinicio = @()

Write-LogEntry "Borrando carpetas de Vanguard..." -LogFile $logFile
foreach ($dir in "C:\Program Files\Riot Vanguard", "$env:ProgramData\Riot Games\Vanguard") {
    if (-not (Test-Path $dir)) { continue }
    Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path $dir)) {
        Write-LogEntry "Borrado: $dir" -Nivel OK -LogFile $logFile
        continue
    }
    Write-LogEntry "Quedan elementos bloqueados en $dir (driver en uso)" -Nivel WARN -LogFile $logFile
    Get-ChildItem $dir -File -ErrorAction SilentlyContinue | ForEach-Object {
        $programado = [RiotVanguard.ArchivoEnReinicio]::MoveFileEx($_.FullName, $null, $flagBorrarAlReiniciar)
        if ($programado) {
            $pendientesReinicio += $_.FullName
            Write-LogEntry "Programado para borrar al reiniciar: $($_.FullName)" -Nivel OK -LogFile $logFile
        } else {
            Write-LogEntry "No se pudo programar el borrado de $($_.FullName)" -Nivel WARN -LogFile $logFile
        }
    }
}
if ($pendientesReinicio.Count -gt 0) {
    Write-LogEntry "Pendientes de borrado en el proximo arranque: $($pendientesReinicio -join ', ')" -Nivel WARN -LogFile $logFile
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

Write-LogEntry "Desinstalacion completada. Log: $logFile" -Nivel OK
if ($pendientesReinicio.Count -gt 0) {
    Write-LogEntry "Hay $($pendientesReinicio.Count) archivo(s) que solo se liberaran tras reiniciar el PC" -Nivel WARN
} else {
    Write-LogEntry "Todo borrado sin archivos en espera" -Nivel OK
}
Write-LogEntry "IMPORTANTE: reinicia el PC antes de reinstalar Vanguard" -Nivel WARN

if ($Reboot) {
    Write-LogEntry "Reiniciando en 10 segundos..." -Nivel WARN
    Start-Sleep -Seconds 10
    Restart-Computer -Force
}
exit 0
