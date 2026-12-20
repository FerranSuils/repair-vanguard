# Desinstalacion completa de Riot Vanguard - ejecutar como Administrador
# Requiere reiniciar el PC al finalizar

Stop-Service vgc -Force -ErrorAction SilentlyContinue
Set-Service vgc -StartupType Disabled
sc.exe delete vgc

Stop-Service vgk -Force -ErrorAction SilentlyContinue
sc.exe delete vgk

taskkill /f /im vgtray.exe 2>$null
taskkill /f /im vgc.exe 2>$null
taskkill /f /im vgk.exe 2>$null
taskkill /f /im RiotClientServices.exe 2>$null

Remove-Item "C:\Program Files\Riot Vanguard" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$env:ProgramData\Riot Games\Vanguard" -Recurse -Force -ErrorAction SilentlyContinue

Remove-Item "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" -Force -ErrorAction SilentlyContinue
Remove-Item "HKLM:\SYSTEM\CurrentControlSet\Services\vgk" -Force -ErrorAction SilentlyContinue
Remove-Item "HKLM:\SOFTWARE\Riot Games\Riot Vanguard" -Force -ErrorAction SilentlyContinue
Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue |
  Where-Object { $_.PSChildName -like "*Vanguard*" } | Remove-Item -Force

Remove-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "Riot Vanguard" -ErrorAction SilentlyContinue

Write-Host "Desinstalacion completa. Reinicia el PC antes de reinstalar."
