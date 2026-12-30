#Requires -Version 5.1
<#
.SYNOPSIS
    Final verification after repairing or reinstalling Vanguard (plan phase 6).
.DESCRIPTION
    Checks services, driver, files, Secure Boot, and startup.
    Exit code: 0 = all OK, 2 = problems found.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\comun.ps1"
Assert-Admin -Nombre "verificar.ps1"

$fallos = @()

$vgk = & sc.exe query vgk 2>&1
if ([bool]($vgk -match "RUNNING")) { Write-LogEntry "vgk is running" -Nivel OK }
else { $fallos += "vgk is NOT running (run: sc start vgk)"; Write-LogEntry "vgk is NOT running" -Nivel ERROR }

$vgc = Get-Service vgc -ErrorAction SilentlyContinue
if ($vgc -and $vgc.Status -eq "Running") { Write-LogEntry "vgc is running" -Nivel OK }
else { Write-LogEntry "vgc stopped: normal if no match is in progress (demand start)" -Nivel WARN }

foreach ($par in @{ "vgc.exe"   = "C:\Program Files\Riot Vanguard\vgc.exe";
                    "vgk.sys"    = "C:\Program Files\Riot Vanguard\vgk.sys";
                    "vgtray.exe" = "C:\Program Files\Riot Vanguard\vgtray.exe" }.GetEnumerator()) {
    if (Test-Path $par.Value) { Write-LogEntry "$($par.Key): present" -Nivel OK }
    else { $fallos += "Missing $($par.Key)"; Write-LogEntry "Missing $($par.Key)" -Nivel ERROR }
}

if (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" -Name Start -ErrorAction SilentlyContinue) {
    Write-LogEntry "vgc registry key: present" -Nivel OK
} else { $fallos += "Missing vgc registry key"; Write-LogEntry "Missing vgc key" -Nivel ERROR }

$sb = & Confirm-SecureBootUEFI 2>&1
Write-LogEntry "Secure Boot: $sb" -Nivel $(if ($sb -eq $true) { "OK" } else { "WARN" })

if ($fallos.Count -eq 0) {
    Write-LogEntry "Everything is OK. Open the LoL client and check that Vanguard starts without errors." -Nivel OK
    exit 0
} else {
    Write-LogEntry "Problems ($($fallos.Count)):" -Nivel ERROR
    $fallos | ForEach-Object { Write-LogEntry "  - $_" -Nivel ERROR }
    Write-LogEntry "Run scripts/diagnostico.ps1 and review the log." -Nivel WARN
    exit 2
}
