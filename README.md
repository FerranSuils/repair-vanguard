# repair-vanguard

Plan y scripts de PowerShell para **reparar instalaciones corruptas de Riot Vanguard** y **reducir el riesgo de bans por falsos positivos** en League of Legends (Windows).

> Un ban ya emitido solo lo levanta soporte de Riot. Este repo limpia el sistema para que Vanguard no de falsos positivos y cumpla sus requisitos.

## Arreglo automatico de VAN 59

Si League of Legends muestra **ERROR DE VANGUARD: VAN 59**, usa el script de la raiz del repo.

Doble clic en:

```
Repair-Vanguard.cmd
```

O, desde PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\Ferran Suils\Documents\repair-vanguard\Repair-Vanguard.ps1"
```

El script se relanza solo como administrador (aparece el aviso de UAC).

Que hace:

- Cierra Riot Client, League Client y vgtray.
- Comprueba la firma de Riot Games de `vgc.exe` y `vgk.sys`.
- Guarda una copia de la instalacion actual en `C:\Program Files\Riot Vanguard.bak-<fecha>` y exporta el registro actual de `vgc` y `vgk`.
- Si falta el driver `vgk`, lo restaura desde `C:\Users\Ferran Suils\Desktop\vanguard-backup\HKLM_SYSTEM_CurrentControlSet_Services_vgk.reg`. Si ese archivo no esta, lo crea con `sc.exe` y los valores de minifiltro del backup (grupo `System Reserved`, altitud `138080`).
- Si `vgk` ya existe con la configuracion correcta, no lo recrea.
- Deja `vgc` en inicio bajo demanda (`Start=3`), como en el backup original.
- No borra la carpeta `vanguard-backup`.

Despues hay que **reiniciar Windows**. `vgk` se carga al arrancar. Si `vgk` ya esta instalado pero parado (codigo 1077), el script lo indica y no lo vuelve a crear.

Opciones:

```powershell
# Solo ver que haria, sin cambiar nada y sin pedir administrador
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -DryRun

# Al terminar, preguntar si reiniciar (S/N)
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -Reboot

# Otra carpeta de backup
powershell -ExecutionPolicy Bypass -File ".\Repair-Vanguard.ps1" -BackupDir "C:\Users\Ferran Suils\Desktop\vanguard-backup"
```

El registro de cada ejecucion queda en `logs\` dentro del repo.

Si despues de reiniciar `vgk` existe pero VAN 59 continua:

1. Desinstala **Riot Vanguard** desde Configuracion > Aplicaciones.
2. Reinicia Windows.
3. Abre el cliente de Riot o League of Legends para que vuelva a instalar Vanguard.

## Uso de los scripts por fases

1. Copia la carpeta `scripts/` al PC con Windows.
2. Clic derecho en `scripts\ejecutar-todo.ps1` → **Ejecutar con PowerShell** (se auto-eleva como Administrador).
3. Sigue las fases: backup → diagnostico → desinstalacion → instalacion → verificacion.
4. Si desinstalaste Vanguard, **reinicia el PC** y ejecuta `scripts\verificar.ps1`.

## Scripts

| Script | Fase | Que hace |
| --- | --- | --- |
| `Repair-Vanguard.ps1` | — | Arreglo automatico de VAN 59: restaura `vgk` si falta y deja `vgc` bajo demanda |
| `Repair-Vanguard.cmd` | — | Lanzador de doble clic de `Repair-Vanguard.ps1` |
| `comun.ps1` | — | Funciones compartidas (admin, log, backup dir) |
| `diagnostico.ps1` | 1 | Volca estado de servicios, driver, registro y archivos a un log |
| `backup-registro.ps1` | 0 | Exporta las claves de registro de Vanguard |
| `restaurar-registro.ps1` | — | Restaura un backup `.reg` |
| `desinstalar-completo.ps1` | 2 | Desinstalacion limpia de vgc/vgk (opcional `-Reboot`) |
| `instalar-vanguard.ps1` | 3 | Guia la instalacion limpia desde el cliente oficial |
| `desbanear-limpieza.ps1` | 5.1 | Detecta software conflictivo; con `-Desinstalar` lo elimina |
| `verificar.ps1` | 6 | Verificacion final (exit 0 = OK, 2 = problemas) |
| `reparar-completo.ps1` | — | Orquestador por fases (`-Fase backup\|diagnostico\|desinstalar\|instalar\|verificar\|todo`) |
| `ejecutar-todo.ps1` | — | Bootstrap que se auto-eleva |

## Requisitos

- Windows 10/11 con PowerShell 5.1+ (o PowerShell 7).
- Ejecutar como **Administrador**.
- Vanguard se instala desde el cliente de League of Legends (no tiene instalador standalone oficial).

## Desarrollo

```powershell
# Lint
Invoke-ScriptAnalyzer -Path scripts -Severity Error, Warning -Recurse

# Tests
Invoke-Pester -Path tests
```

El detalle completo del plan esta en [PLAN.md](PLAN.md).
