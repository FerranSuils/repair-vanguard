# Plan: Reparación de instalación de Riot Vanguard y revisión de bans

**Objetivo:** en un PC con Windows, reparar instalaciones corruptas, a medias o forzadas de Riot Vanguard
(servicios `vgc` / `vgk`), y analizar/revertir los elementos del sistema que provocan detecciones
por bots/hacks y bans en League of Legends.

> Aviso importante: un ban ya emitido por Riot solo se levanta con una revisión de soporte
> (fase 5). El plan limpia el sistema para que la detección sea justa y evita bans futuros,
> pero no puede forzar el desbanneo desde el cliente.

---

## Fase 0 — Preparación y seguridad

1. **Crear un punto de restauración** (PowerShell como Administrador):
   ```powershell
   Checkpoint-Computer -Description "antes-reparar-vanguard" -RestorePointType MODIFY_SETTINGS
   ```
2. **Exportar las claves de registro** que se van a tocar (backup):
   ```powershell
   reg export "HKLM\SYSTEM\CurrentControlSet\Services\vgc" "$env:USERPROFILE\Desktop\vgc.reg" /y
   reg export "HKLM\SYSTEM\CurrentControlSet\Services\vgk" "$env:USERPROFILE\Desktop\vgk.reg" /y
   reg export "HKLM\SOFTWARE\Riot Games\Riot Vanguard" "$env:USERPROFILE\Desktop\riot-vanguard.reg" /y
   ```
3. **Cerrar todo lo de Riot**: cliente LoL, RiotClientServices, vgtray, vgk.
4. Anotar la **versión actual de Vanguard** (tray icon o `C:\Program Files\Riot Vanguard`)
   y la versión del cliente de LoL, para poder reinstalar la correcta.

---

## Fase 1 — Diagnóstico del estado actual

Ejecutar y guardar la salida (sirve para decidir qué fase aplicar):

```powershell
# Estado de los servicios/driver
sc.exe query vgc
sc.exe query vgk
sc.exe qc vgc
sc.exe qc vgk

# ¿Qué arranque tiene? (2=auto, 3=manual, 4=deshabilitado)
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" | Select-Object Start, ImagePath
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\vgk" | Select-Object Start, ImagePath

# Archivos presentes
Test-Path "C:\Program Files\Riot Vanguard\vgc.exe"
Test-Path "C:\Program Files\Riot Vanguard\vgk.sys"
Test-Path "C:\Windows\System32\drivers\vgk.sys"

# Entrada de desinstalación
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" |
  Where-Object { $_.DisplayName -like "*Vanguard*" } | Select-Object DisplayName, UninstallString

# IFEO (conflicto con depuradores)
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options" -Name DevOverrideEnable -ErrorAction SilentlyContinue

# Integridad del sistema
sfc /scannow
DISM /Online /Cleanup-Image /RestoreHealth
```

**Clasificación del fallo:**

| Síntoma | Diagnóstico | Ir a |
|---|---|---|
| `vgc` no existe o está en "Disabled", `vgk` arranca | Instalación a medias | Fase 2+3 |
| `sc query vgk` dice "marked for deletion" | Desinstalación a medias | Fase 2 (paso de borrado pendiente de reinicio) |
| Archivos `.sys`/`.exe` faltan o con tamaño 0 | Instalación corrupta | Fase 2+3 |
| Vanguard instalado pero el cliente da error VAN-* | Conflicto de config/driver | Fase 2+3+4 |
| Ban activo en la cuenta | Detección | Fase 5 |

---

## Fase 2 — Desinstalación completa y limpia

Orden importa: marcar los servicios para eliminación antes de borrar, y borrar el driver de `vgk` con `sc delete`
(deja el estado "pending" hasta reinicio).

**No usar `Stop-Service`**: espera a que el servicio llegue a `STOPPED`, y `vgk` (kernel driver) puede
bloquearse indefinidamente. `sc.exe stop` devuelve `STOP_PENDING` al instante y no bloquea.

```powershell
# 1) Parar y eliminar servicios (sin espera activa)
foreach ($svc in "vgc", "vgk") {
    sc.exe stop $svc
    sc.exe delete $svc
    if (Get-Service -Name $svc -ErrorAction SilentlyContinue) {
        Set-Service $svc -StartupType Disabled   # red de seguridad
    }
}
```

`vgc` parado es normal (inicio bajo demanda, solo arranca al jugar): tratarlo como WARN, no como fallo.
`vgk` seguirá cargado en memoria hasta reiniciar el PC.

```powershell
# 2) Archivos bloqueados en C:\Program Files\Riot Vanguard
# MoveFileEx solo funciona sobre archivos (no sobre directorios) y requiere
# MOVEFILE_DELAY_UNTIL_REBOOT = 0x4 (0x1 es MOVEFILE_REPLACE_EXISTING)
Remove-Item "C:\Program Files\Riot Vanguard" -Recurse -Force -ErrorAction SilentlyContinue
# si sobrevive: programar borrado al reinicio de cada archivo en uso
Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace RiotVanguard {
    public static class ArchivoEnReinicio {
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        public static extern bool MoveFileEx(string lpExistingFileName, string lpNewFileName, int dwFlags);
    }
}
'@
[RiotVanguard.ArchivoEnReinicio]::MoveFileEx($_.FullName, $null, 0x4)
```

```powershell
# 3) Matar procesos residuales
taskkill /f /im vgtray.exe 2>$null
taskkill /f /im vgc.exe 2>$null
taskkill /f /im vgk.exe 2>$null
taskkill /f /im RiotClientServices.exe 2>$null

# 4) Borrar carpetas
Remove-Item "C:\Program Files\Riot Vanguard" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$env:ProgramData\Riot Games\Vanguard" -Recurse -Force -ErrorAction SilentlyContinue

# 5) Limpiar registro (usa los .reg de backup si algo sale mal)
Remove-Item "HKLM:\SYSTEM\CurrentControlSet\Services\vgc" -Force -ErrorAction SilentlyContinue
Remove-Item "HKLM:\SYSTEM\CurrentControlSet\Services\vgk" -Force -ErrorAction SilentlyContinue
Remove-Item "HKLM:\SOFTWARE\Riot Games\Riot Vanguard" -Force -ErrorAction SilentlyContinue
Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" |
  Where-Object { $_.PSChildName -like "*Vanguard*" } | Remove-Item -Force

# 6) Quitar vgtray del arranque
Remove-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "Riot Vanguard" -ErrorAction SilentlyContinue
```

**Reiniciar el PC** (obligatorio: `vgk.sys` solo se libera tras reiniciar).

---

## Fase 3 — Instalación limpia

1. Descargar el instalador oficial del cliente de League of Legends desde
   `https://leagueoflegends.com/` (nunca de terceros).
2. El cliente instalará Vanguard automáticamente; si no, desde el propio cliente:
   *Ajustes → Riot Client → Reparar*, o reinstalar Vanguard desde el tray.
3. Verificar tras instalar y **reiniciar**:
   ```powershell
   sc.exe query vgk    # RUNNING
   sc.exe query vgc    # RUNNING
   Get-Service vgc | Select-Object StartType   # Automatic (o On-Demand en Win11)
   ```
4. Comprobar que el icono de Vanguard aparece en la bandeja del sistema.

---

## Fase 4 — Reparación de casos especiales / errores frecuentes

- **Error VAN-100 / VAN-9001 (driver no cargado):** comprobar que
  `HKLM\SYSTEM\CurrentControlSet\Services\vgk` → `Start = 0` (boot start) y
  `vgc` → `Start = 2` (automatic). Si están mal, corregir con
  `sc.exe config vgk start= system` / `sc.exe config vgc start= auto` y reiniciar.
- **Conflicto con depuradores/overlays:** poner `DevOverrideEnable = 0` en
  `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options`
  y cerrar software de overclock/monitorización que inyecta en el kernel durante la partida.
- **"Marked for deletion" persistente:** arrancar en modo seguro, borrar
  `C:\Windows\System32\drivers\vgk.sys` manualmente y reiniciar.
- **Secure Boot / virtualización:** Vanguard exige Secure Boot activado (o en Win11 admite
  modo sin Secure Boot con desactivación de HVCI conflictivo). Verificar con
  `msinfo32` → "Arranque seguro: Activado".
- **Antivirus de terceros:** excluir `C:\Program Files\Riot Vanguard\` y
  `vgk.sys` en el AV; los falsos positivos corruptan la instalación.
- **Windows N/EDU sin Media Feature Pack** o imágenes "lite" donde falta algún componente:
  instalar Media Feature Pack y reintentar.

---

## Fase 5 — Bans por bots/hacks: limpieza del sistema y revisión

Los bans de Vanguard se emitan por detección en el lado de Riot, pero las detecciones falsas
suelen venir de software del PC. Plan:

### 5.1 Eliminar todo lo que dispara detecciones

```powershell
# Desinstalar software de automatización/cheats y hooks conocidos:
# - AutoHotkey scripts, clickers, " scripting" de LoL
# - Overlays: MSI Afterburner/RTSS, Discord overlay (durante partidas), OBS game capture con hook
# - Cheat Engine, WeMod, trainers, parseadores de memoria
# - RGB/monitorización con drivers de kernel: iCUE, SignalRGB antiguo, Fan controllers
Get-Package -Name "*Cheat Engine*","*WeMod*" -ErrorAction SilentlyContinue | Uninstall-Package
```

- Desinstalar (no solo cerrar) cualquier herramienta de bots/scripting de LoL
  (p. ej. scripts de auto-pilot, ward-hoppers, "Elo boosting tools").
- Quitar plugins/injectores del cliente LoL (Skins por terceros, custom maps no oficiales,
  plugins de LCS en el cliente).
- Dejar solo software firmado: drivers de GPU/ chipset oficiales de Windows Update o del fabricante.

### 5.2 Revisar el ban

1. **Comprobar estado del ban** en `https://account.leagueoflegends.com/` →
   sección de sanciones, o en el cliente al iniciar sesión.
2. **Apelar vía soporte de Riot** (`https://support.riotgames.com/`):
   - Categoría: *Sanciones → Appeal / Ban Appeal*.
   - Explicar el caso: "baneo por detección de Vanguard, creemos que es falso positivo".
   - Adjuntar: captura del mensaje de ban, lista de software instalado,
     resultado de `sc query vgk`/`vgc`, y fecha/hora del ban.
   - Si hubo formateo/reinstalación reciente, mencionarlo (los bans de hardware son raros;
     un falso positivo tras reinstalación suele revisarse).
3. **Si el ban es por hardware (HWID ban):** requiere revisión de soporte; el plan de
   fases 2-3 garantiza que el sistema limpio no vuelva a generar detecciones.
4. **No usar** durante la revisión: ningún script, macro o inyección en el cliente.

### 5.3 Prevención

- Mantener Vanguard y cliente siempre actualizados (actualizaciones automáticas).
- No ejecutar dos clientes/launchers de LoL a la vez.
- Evitar instalar cheat tools "de prueba" en el mismo PC donde se juega en ranked.

---

## Fase 6 — Verificación final

```powershell
# Todo en verde:
sc.exe query vgk   # STATE: 4 RUNNING, START_TYPE: SYSTEM/BOOT
sc.exe query vgc   # STATE: 4 RUNNING, START_TYPE: AUTO
Get-Service vgc | Select-Object StartType
```

1. Abrir el cliente de LoL y entrar en partida de práctica (sin scripts ni overlays).
2. Comprobar que no aparece el aviso de Vanguard en la bandeja.
3. Jugar 1-2 partidas normal draft y confirmar que no hay sanción nueva.
4. Guardar un punto de restauración con el sistema sano:
   `Checkpoint-Computer -Description "vanguard-sano"`.

---

## Scripts auxiliares (implementados)

| Script | Fase | Descripción |
| --- | --- | --- |
| `scripts/comun.ps1` | — | Funciones compartidas: `Test-Admin`, `Assert-Admin`, `Write-LogEntry`, `Get-VanguardBackupDir` |
| `scripts/backup-registro.ps1` | 0 | Exporta `vgc`, `vgk` y `Riot Games\Riot Vanguard` a `Desktop\vanguard-backup\` |
| `scripts/restaurar-registro.ps1` | — | Restaura un backup `.reg` (por defecto el más reciente) |
| `scripts/diagnostico.ps1` | 1 | Diagnóstico completo a log con clasificación de fallos (exit 0/2) |
| `scripts/desinstalar-completo.ps1` | 2 | Desinstalación limpia completa (opcional `-Reboot`) |
| `scripts/instalar-vanguard.ps1` | 3 | Guía la instalación oficial desde el cliente |
| `scripts/desbanear-limpieza.ps1` | 5.1 | Detecta software conflictivo; `-Desinstalar` lo elimina |
| `scripts/verificar.ps1` | 6 | Verificación final con códigos de salida |
| `scripts/reparar-completo.ps1` | — | Orquestador por fases (`-Fase backup\|diagnostico\|desinstalar\|instalar\|verificar\|todo`) |
| `scripts/ejecutar-todo.ps1` | — | Bootstrap que se auto-eleva como Administrador |

*Última actualización del plan: 2026-12-20.*
