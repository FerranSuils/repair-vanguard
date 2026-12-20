# Verificacion final de Vanguard - ejecutar como Administrador
$ok = $true

$vgk = sc.exe query vgk
if ($vgk -match "RUNNING") { Write-Host "[OK] vgk en ejecucion" } else { Write-Host "[FAIL] vgk NO esta en ejecucion"; $ok = $false }

$vgc = Get-Service vgc -ErrorAction SilentlyContinue
if ($vgc -and $vgc.Status -eq "Running") { Write-Host "[OK] vgc en ejecucion" } else { Write-Host "[FAIL] vgc NO esta en ejecucion"; $ok = $false }

if ($ok) { Write-Host "Todo correcto. Abre el cliente de LoL y comprueba que no hay sancion activa." -ForegroundColor Green }
else { Write-Host "Hay problemas. Ejecuta scripts/diagnostico.ps1 y revisa el log." -ForegroundColor Red }
