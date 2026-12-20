# Diagnostico de Riot Vanguard - ejecutar como Administrador
$log = "$env:USERPROFILE\Desktop\vanguard-diagnostico.log"
"=== Diagnostico Vanguard $(Get-Date) ===" | Out-File $log

"--- Servicios ---" | Out-File $log -Append
sc.exe query vgc  2>&1 | Out-File $log -Append
sc.exe query vgk  2>&1 | Out-File $log -Append
sc.exe qc vgc     2>&1 | Out-File $log -Append
sc.exe qc vgk     2>&1 | Out-File $log -Append

"--- Registro ---" | Out-File $log -Append
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" -ErrorAction SilentlyContinue | Out-File $log -Append
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgk" -ErrorAction SilentlyContinue | Out-File $log -Append
Get-ItemProperty "HKLM:\SOFTWARE\Riot Games\Riot Vanguard" -ErrorAction SilentlyContinue | Out-File $log -Append

"--- Archivos ---" | Out-File $log -Append
"vgc.exe: " + (Test-Path "C:\Program Files\Riot Vanguard\vgc.exe") | Out-File $log -Append
"vgk.sys: " + (Test-Path "C:\Program Files\Riot Vanguard\vgk.sys") | Out-File $log -Append
"drivers\vgk.sys: " + (Test-Path "C:\Windows\System32\drivers\vgk.sys") | Out-File $log -Append

"--- Uninstall entry ---" | Out-File $log -Append
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
  Where-Object { $_.DisplayName -like "*Vanguard*" } | Select-Object DisplayName, UninstallString | Out-File $log -Append

"--- IFEO DevOverrideEnable ---" | Out-File $log -Append
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options" -Name DevOverrideEnable -ErrorAction SilentlyContinue | Out-File $log -Append

"--- Secure Boot ---" | Out-File $log -Append
Confirm-SecureBootUEFI 2>&1 | Out-File $log -Append

"Log guardado en: $log"
