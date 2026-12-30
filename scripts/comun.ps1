# Shared functions for the Vanguard repair scripts.
# Dot-sourcing: . "$PSScriptRoot\comun.ps1"

function Test-Admin {
    if ($env:OS -ne "Windows_NT") { return $false }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-Admin {
    param([string] $Nombre = "This script")
    if (-not (Test-Admin)) {
        Write-Error "$Nombre requires PowerShell as ADMINISTRATOR. Right-click PowerShell > 'Run as administrator'."
        exit 1
    }
}

function Write-LogEntry {
    param(
        [Parameter(Mandatory)] [string] $Mensaje,
        [ValidateSet("INFO", "OK", "WARN", "ERROR")] [string] $Nivel = "INFO",
        [string] $LogFile
    )
    $linea = "[{0}] [{1}] {2}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Nivel, $Mensaje
    switch ($Nivel) {
        "OK"    { Write-Host $linea -ForegroundColor Green }
        "WARN"  { Write-Host $linea -ForegroundColor Yellow }
        "ERROR" { Write-Host $linea -ForegroundColor Red }
        default { Write-Host $linea }
    }
    if ($LogFile) { Add-Content -Path $LogFile -Value $linea }
}

function Get-VanguardBackupDir {
    $dir = Join-Path $env:USERPROFILE "Desktop\vanguard-backup"
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    return $dir
}
