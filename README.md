# remove-ban-vanguard

Plan y scripts de PowerShell para **reparar instalaciones corruptas de Riot Vanguard** y **reducir el riesgo de bans por falsos positivos** en League of Legends (Windows).

> Un ban ya emitido solo lo levanta soporte de Riot. Este repo limpia el sistema para que Vanguard no dé falsos positivos y cumpla sus requisitos.

## Uso rápido

1. Copia la carpeta `scripts/` al PC con Windows.
2. Clic derecho en `scripts\ejecutar-todo.ps1` → **Ejecutar con PowerShell** (se auto-eleva como Administrador).
3. Sigue las fases: backup → diagnóstico → desinstalación → instalación → verificación.
4. Si desinstalaste Vanguard, **reinicia el PC** y ejecuta `scripts\verificar.ps1`.

## Scripts

| Script | Fase | Qué hace |
| --- | --- | --- |
| `comun.ps1` | — | Funciones compartidas (admin, log, backup dir) |
| `diagnostico.ps1` | 1 | Volca estado de servicios, driver, registro y archivos a un log |
| `backup-registro.ps1` | 0 | Exporta las claves de registro de Vanguard |
| `restaurar-registro.ps1` | — | Restaura un backup `.reg` |
| `desinstalar-completo.ps1` | 2 | Desinstalación limpia de vgc/vgk (opcional `-Reboot`) |
| `instalar-vanguard.ps1` | 3 | Guía la instalación limpia desde el cliente oficial |
| `desbanear-limpieza.ps1` | 5.1 | Detecta software conflictivo; con `-Desinstalar` lo elimina |
| `verificar.ps1` | 6 | Verificación final (exit 0 = OK, 2 = problemas) |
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

El detalle completo del plan está en [PLAN.md](PLAN.md).
