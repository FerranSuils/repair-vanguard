#Requires -Version 5.1
<#
.SYNOPSIS
    Repara automaticamente Riot Vanguard cuando League of Legends muestra VAN 59.
.DESCRIPTION
    Restaura el driver vgk si falta, usando el backup de registro de
    Desktop\vanguard-backup, y deja vgc en inicio bajo demanda.
    Es idempotente: si vgk ya existe con la configuracion correcta, no lo recrea.
    Si vgk esta instalado pero parado, indica que hace falta reiniciar.
.PARAMETER BackupDir
    Carpeta con HKLM_SYSTEM_CurrentControlSet_Services_vgk.reg y el .reg de vgc.
.PARAMETER DryRun
    Solo muestra lo que haria. No pide elevacion y no cambia nada.
.PARAMETER Reboot
    Al terminar, pregunta si reiniciar Windows (S/N).
.PARAMETER NoPause
    No espera Enter al final.
#>
[CmdletBinding()]
param(
    [string] $BackupDir = 'C:\Users\Ferran Suils\Desktop\vanguard-backup',
    [switch] $DryRun,
    [switch] $Reboot,
    [switch] $NoPause
)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

$InstallDir = 'C:\Program Files\Riot Vanguard'
$VgkKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk'
$VgcKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\vgc'
$VgkImage = '\??\C:\Program Files\Riot Vanguard\vgk.sys'
$VgcImage = 'C:\Program Files\Riot Vanguard\vgc.exe'
$script:Failed = $false
$script:NeedsReboot = $false
$script:Changed = $false
$script:TranscriptStarted = $false

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-Info([string] $Message) { Write-Host $Message }
function Write-Ok([string] $Message) { Write-Host $Message -ForegroundColor Green }
function Write-WarnLine([string] $Message) { Write-Host $Message -ForegroundColor Yellow }
function Write-ErrLine([string] $Message) { Write-Host $Message -ForegroundColor Red }

function Convert-NativeLine($Line) {
    if ($null -eq $Line) { return '' }
    if ($Line -is [System.Management.Automation.ErrorRecord]) {
        if ($Line.Exception -and $Line.Exception.Message) { return [string] $Line.Exception.Message }
        return [string] $Line
    }
    return [string] $Line
}

function Invoke-Native {
    param(
        [Parameter(Mandatory)] [string] $FilePath,
        [string[]] $ArgumentList = @()
    )
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $raw = & $FilePath @ArgumentList 2>&1
        $code = $LASTEXITCODE
        $lines = @()
        foreach ($item in @($raw)) {
            $text = Convert-NativeLine $item
            if ($text -ne '') { $lines += $text }
        }
        return [pscustomobject]@{ ExitCode = $code; Lines = $lines }
    } finally {
        $ErrorActionPreference = $previous
    }
}

function Write-NativeResult($Result) {
    foreach ($line in @($Result.Lines)) {
        if ($line -and $line -ne 'System.Management.Automation.RemoteException') {
            Write-Host ("  " + $line)
        }
    }
}

function Get-ServiceQuery([string] $Name) {
    $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
    $result = Invoke-Native -FilePath $sc -ArgumentList @('query', $Name)
    $text = ($result.Lines -join "`n")
    $state = 'unknown'
    if ($result.ExitCode -eq 1060) { $state = 'missing' }
    elseif ($text -match 'RUNNING') { $state = 'running' }
    elseif ($text -match 'STOPPED') { $state = 'stopped' }
    elseif ($text -match 'STOP_PENDING') { $state = 'stop_pending' }
    elseif ($result.ExitCode -eq 0) { $state = 'present' }
    $exitCode = $null
    if ($text -match '1077') { $exitCode = 1077 }
    elseif ($text -match '(?m)SERVICIO\s*:\s*59\b' -or $text -match '0x3b') { $exitCode = 59 }
    return [pscustomobject]@{
        Name = $Name
        ExitCode = $result.ExitCode
        State = $state
        Text = $text
        ServiceExit = $exitCode
    }
}

function Get-RegValue([string] $Key, [string] $Name) {
    try {
        if (-not (Test-Path -LiteralPath $Key)) { return $null }
        $item = Get-ItemProperty -LiteralPath $Key -ErrorAction Stop
        if ($item.PSObject.Properties.Name -contains $Name) { return $item.$Name }
        return $null
    } catch {
        return $null
    }
}

function Test-VgkConfigOk {
    if (-not (Test-Path -LiteralPath $VgkKey)) { return $false }
    $type = Get-RegValue $VgkKey 'Type'
    $start = Get-RegValue $VgkKey 'Start'
    $image = [string] (Get-RegValue $VgkKey 'ImagePath')
    $group = [string] (Get-RegValue $VgkKey 'Group')
    $instances = Join-Path $VgkKey 'Instances'
    $instance = Join-Path $instances 'vgk Instance'
    $defaultInstance = [string] (Get-RegValue $instances 'DefaultInstance')
    $altitude = [string] (Get-RegValue $instance 'Altitude')
    $imageOk = ($image -eq $VgkImage) -or ($image -eq 'C:\Program Files\Riot Vanguard\vgk.sys')
    return (
        ($type -eq 1) -and
        ($start -eq 1) -and
        $imageOk -and
        ($group -eq 'System Reserved') -and
        ($defaultInstance -eq 'vgk Instance') -and
        ($altitude -eq '138080')
    )
}

function Test-RiotSignature([string] $Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [pscustomobject]@{ Ok = $false; Detail = "No existe $Path" }
    }
    $sig = Get-AuthenticodeSignature -LiteralPath $Path
    $subject = ''
    if ($sig.SignerCertificate) { $subject = [string] $sig.SignerCertificate.Subject }
    $ok = ($sig.Status -eq 'Valid') -and ($subject -match 'Riot Games')
    return [pscustomobject]@{ Ok = $ok; Detail = "Status=$($sig.Status) $subject" }
}

function Get-TargetProcesses {
    $names = @(
        'Riot Client', 'RiotClientServices', 'RiotClientUx', 'RiotClientUxRender',
        'RiotClientCrashHandler', 'RiotClientElectron',
        'LeagueClient', 'LeagueClientUx', 'LeagueClientUxRender',
        'LeagueCrashHandler', 'LeagueCrashHandler64', 'League of Legends',
        'vgtray'
    )
    $found = @()
    foreach ($proc in @(Get-Process -ErrorAction SilentlyContinue)) {
        if ($null -eq $proc) { continue }
        $procName = $null
        try { $procName = [string] $proc.ProcessName } catch { continue }
        if ([string]::IsNullOrEmpty($procName)) { continue }
        $match = $false
        foreach ($name in $names) {
            if ($procName -eq $name) { $match = $true; break }
        }
        if (-not $match -and $procName -like 'RiotClient*') { $match = $true }
        if (-not $match -and $procName -like 'LeagueClient*') { $match = $true }
        if (-not $match -and $procName -like 'LeagueCrashHandler*') { $match = $true }
        if ($match) { $found += $proc }
    }
    return $found
}

function Stop-RiotProcesses {
    $targets = @(Get-TargetProcesses)
    if ($targets.Count -eq 0) {
        Write-Info 'No hay procesos de Riot, League o vgtray abiertos.'
        return
    }
    foreach ($proc in $targets) {
        if ($null -eq $proc) { continue }
        $procName = ''
        $procId = $null
        try { $procName = [string] $proc.ProcessName } catch { $procName = '?' }
        try { $procId = $proc.Id } catch { $procId = $null }
        try {
            if ($null -ne $procId) {
                Stop-Process -Id $procId -Force -ErrorAction SilentlyContinue
            } else {
                Stop-Process -InputObject $proc -Force -ErrorAction SilentlyContinue
            }
            Write-Info "Cerrado: $procName ($procId)"
        } catch {
            Write-WarnLine "No se pudo cerrar $procName : $($_.Exception.Message)"
        }
    }

    $deadline = (Get-Date).AddSeconds(20)
    do {
        $left = @(Get-TargetProcesses)
        if ($left.Count -eq 0) {
            Write-Ok 'Procesos de Riot y League cerrados.'
            return
        }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $deadline)

    $still = @(Get-TargetProcesses | ForEach-Object {
        try { $_.ProcessName } catch { $null }
    } | Where-Object { $_ } | Select-Object -Unique)
    throw "Siguen abiertos procesos de Riot o League: $($still -join ', '). Cierralos y vuelve a ejecutar el script."
}

function Backup-CurrentState {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $savedDir = "C:\Program Files\Riot Vanguard.bak-$stamp"
    if (Test-Path -LiteralPath $savedDir) {
        $savedDir = "C:\Program Files\Riot Vanguard.bak-$stamp-$PID"
    }
    Write-Info "Guardando copia de la instalacion actual en $savedDir ..."
    New-Item -ItemType Directory -Path $savedDir -ErrorAction Stop | Out-Null
    if (Test-Path -LiteralPath $InstallDir) {
        Get-ChildItem -LiteralPath $InstallDir -Force -ErrorAction SilentlyContinue |
            Copy-Item -Destination $savedDir -Recurse -Force -ErrorAction Stop
    }
    $reg = Join-Path $env:SystemRoot 'System32\reg.exe'
    foreach ($name in @('vgc', 'vgk')) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
        if (Test-Path -LiteralPath $key) {
            $out = Join-Path $savedDir "_registro-$name.reg"
            $result = Invoke-Native -FilePath $reg -ArgumentList @('export', "HKLM\SYSTEM\CurrentControlSet\Services\$name", $out, '/y', '/reg:64')
            Write-NativeResult $result
            if ($result.ExitCode -ne 0) {
                throw "No se pudo exportar el registro actual de $name (codigo $($result.ExitCode))."
            }
        } else {
            Write-Info "No hay clave de registro de $name que exportar."
        }
    }
    Write-Ok "Copia guardada en $savedDir"
    return $savedDir
}

function Import-RegFile([string] $Path) {
    $reg = Join-Path $env:SystemRoot 'System32\reg.exe'
    $result = Invoke-Native -FilePath $reg -ArgumentList @('import', $Path, '/reg:64')
    Write-NativeResult $result
    return $result.ExitCode
}

function New-VgkService {
    $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
    $result = Invoke-Native -FilePath $sc -ArgumentList @(
        'create', 'vgk',
        'type=', 'kernel',
        'start=', 'system',
        'error=', 'ignore',
        'binPath=', $VgkImage,
        'group=', 'System Reserved',
        'DisplayName=', 'vgk'
    )
    Write-NativeResult $result
    return $result.ExitCode
}

function Set-VgkMinifilterValues {
    $instances = Join-Path $VgkKey 'Instances'
    $instance = Join-Path $instances 'vgk Instance'
    if (-not (Test-Path -LiteralPath $instances)) {
        New-Item -Path $instances -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $instances -Name 'DefaultInstance' -Value 'vgk Instance' -PropertyType String -Force | Out-Null
    if (-not (Test-Path -LiteralPath $instance)) {
        New-Item -Path $instance -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $instance -Name 'Altitude' -Value '138080' -PropertyType String -Force | Out-Null
    New-ItemProperty -LiteralPath $instance -Name 'Flags' -Value 0 -PropertyType DWord -Force | Out-Null
    if (-not (Get-RegValue $VgkKey 'Group')) {
        New-ItemProperty -LiteralPath $VgkKey -Name 'Group' -Value 'System Reserved' -PropertyType String -Force | Out-Null
    }
}

function Restore-Vgk {
    $backupFile = Join-Path $BackupDir 'HKLM_SYSTEM_CurrentControlSet_Services_vgk.reg'
    $haveBackup = Test-Path -LiteralPath $backupFile -PathType Leaf
    $query = Get-ServiceQuery 'vgk'
    $keyExists = Test-Path -LiteralPath $VgkKey

    if ($query.State -ne 'missing' -or $keyExists) {
        if (Test-VgkConfigOk) {
            Write-Ok 'vgk ya existe con la configuracion correcta. No se recrea.'
            return
        }
        Write-WarnLine 'vgk existe, pero su configuracion no coincide con el backup. Se corrige sin borrarlo.'
        if ($DryRun) {
            Write-Info 'DryRun: se corregiria la configuracion de vgk.'
            return
        }
        if ($haveBackup) {
            $code = Import-RegFile $backupFile
            if ($code -ne 0) { Write-WarnLine "La importacion del backup de vgk devolvio $code." }
        }
        if (-not (Test-VgkConfigOk)) {
            Set-VgkMinifilterValues
            $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
            $cfg = Invoke-Native -FilePath $sc -ArgumentList @('config', 'vgk', 'start=', 'system', 'type=', 'kernel', 'group=', 'System Reserved', 'binPath=', $VgkImage)
            Write-NativeResult $cfg
        }
        if (Test-VgkConfigOk) {
            Write-Ok 'Configuracion de vgk corregida.'
            $script:Changed = $true
            $script:NeedsReboot = $true
        } else {
            throw 'vgk existe, pero no se pudo dejar con la configuracion del backup.'
        }
        return
    }

    Write-Info 'vgk no esta instalado. Se restaura.'
    if ($DryRun) {
        if ($haveBackup) {
            Write-Info "DryRun: se crearia vgk y se importaria $backupFile"
        } else {
            Write-Info 'DryRun: no hay backup de vgk; se crearia con sc.exe y los valores de minifiltro conocidos.'
        }
        return
    }

    $created = $false
    if ($haveBackup) {
        Write-Info "Importando backup de vgk: $backupFile"
        $importCode = Import-RegFile $backupFile
        $afterImport = Get-ServiceQuery 'vgk'
        if ($importCode -eq 0 -and $afterImport.State -ne 'missing' -and (Test-VgkConfigOk)) {
            Write-Ok 'vgk restaurado desde el backup del registro.'
            $created = $true
        } else {
            Write-WarnLine 'La importacion sola no dejo el servicio vgk registrado. Se crea con sc.exe y se vuelve a importar.'
        }
    } else {
        Write-WarnLine "No se encontro $backupFile. Se usa la creacion de respaldo."
    }

    if (-not $created) {
        $createCode = New-VgkService
        $afterCreate = Get-ServiceQuery 'vgk'
        if ($createCode -ne 0 -and $afterCreate.State -eq 'missing') {
            throw "No se pudo crear vgk (codigo $createCode)."
        }
        if ($haveBackup) {
            $importCode = Import-RegFile $backupFile
            if ($importCode -ne 0) {
                Write-WarnLine "No se pudo importar el backup de vgk (codigo $importCode). Se aplican los valores conocidos."
                Set-VgkMinifilterValues
            }
        } else {
            Set-VgkMinifilterValues
        }
    }

    if (-not (Test-Path -LiteralPath $VgkKey)) {
        throw 'Tras la restauracion, la clave de registro de vgk sigue sin existir.'
    }
    if (-not (Test-VgkConfigOk)) {
        Write-WarnLine 'vgk quedo creado, pero faltan valores. Se completan los del backup.'
        Set-VgkMinifilterValues
    }
    if (-not (Test-VgkConfigOk)) {
        throw 'vgk no quedo con Type=1, Start=1, ImagePath, Group e Instances esperados.'
    }
    $final = Get-ServiceQuery 'vgk'
    if ($final.State -eq 'missing') {
        throw 'El registro de vgk existe, pero el servicio no esta registrado. Reinicia y vuelve a ejecutar el script.'
    }
    Write-Ok 'vgk restaurado.'
    $script:Changed = $true
    $script:NeedsReboot = $true
}

function Restore-VgcIfMissing {
    $query = Get-ServiceQuery 'vgc'
    if ($query.State -ne 'missing') {
        Write-Ok 'El servicio vgc ya existe; no se recrea.'
        return
    }
    Write-Info 'vgc no esta instalado. Se restaura.'
    if ($DryRun) {
        Write-Info 'DryRun: se restauraria vgc.'
        return
    }
    $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
    $create = Invoke-Native -FilePath $sc -ArgumentList @(
        'create', 'vgc',
        'type=', 'own',
        'start=', 'demand',
        'error=', 'ignore',
        'binPath=', $VgcImage,
        'DisplayName=', 'vgc',
        'obj=', 'LocalSystem'
    )
    Write-NativeResult $create
    $backupFile = Join-Path $BackupDir 'HKLM_SYSTEM_CurrentControlSet_Services_vgc.reg'
    if (Test-Path -LiteralPath $backupFile -PathType Leaf) {
        $null = Import-RegFile $backupFile
    }
    $after = Get-ServiceQuery 'vgc'
    if ($after.State -eq 'missing') {
        throw 'No se pudo restaurar el servicio vgc.'
    }
    Write-Ok 'vgc restaurado.'
    $script:Changed = $true
}

function Set-VgcDemand {
    $start = Get-RegValue $VgcKey 'Start'
    if ($start -eq 3) {
        Write-Ok 'vgc ya esta en inicio bajo demanda (Start=3).'
        return
    }
    if ($DryRun) {
        Write-Info "DryRun: vgc tiene Start=$start; se cambiaria a demanda (Start=3)."
        return
    }
    $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
    $result = Invoke-Native -FilePath $sc -ArgumentList @('config', 'vgc', 'start=', 'demand')
    Write-NativeResult $result
    if ($result.ExitCode -ne 0) {
        throw "No se pudo configurar vgc como inicio bajo demanda (codigo $($result.ExitCode))."
    }
    Write-Ok 'vgc configurado como inicio bajo demanda.'
    $script:Changed = $true
}

function Show-FinalStatus {
    Write-Host ''
    Write-Host '=== Resultado ==='
    $vgk = Get-ServiceQuery 'vgk'
    $vgc = Get-ServiceQuery 'vgc'
    $vgkPresent = Test-Path -LiteralPath $VgkKey
    $vgkOk = Test-VgkConfigOk
    $vgkStart = Get-RegValue $VgkKey 'Start'
    $vgkType = Get-RegValue $VgkKey 'Type'
    $vgkImageValue = Get-RegValue $VgkKey 'ImagePath'
    $vgcStart = Get-RegValue $VgcKey 'Start'

    Write-Info "vgk registro presente: $vgkPresent"
    Write-Info "vgk configuracion correcta: $vgkOk (Type=$vgkType Start=$vgkStart ImagePath=$vgkImageValue)"
    Write-Info "vgk estado: $($vgk.State)"
    Write-Info "vgc estado: $($vgc.State)"
    Write-Info "vgc Start=$vgcStart (3 = bajo demanda)"

    $vgkRunning = ($vgk.State -eq 'running')
    if ($vgkPresent -and -not $vgkRunning) {
        $script:NeedsReboot = $true
    }

    if ($script:Failed) {
        Write-ErrLine 'La reparacion no se ha completado. Revisa el error anterior.'
        return
    }

    if ($DryRun) {
        Write-WarnLine 'DryRun: no se ha cambiado nada.'
        if ($vgkPresent -and -not $vgkRunning) {
            Write-WarnLine 'vgk esta instalado pero no esta en ejecucion. Hace falta reiniciar Windows para cargarlo.'
        }
        return
    }

    if (-not $vgkPresent) {
        Write-ErrLine 'vgk sigue sin estar en el registro.'
        $script:Failed = $true
        return
    }

    if ($script:NeedsReboot) {
        Write-WarnLine 'Hace falta reiniciar Windows. vgk se carga al arrancar el sistema.'
        Write-WarnLine 'Despues del reinicio, abre League of Legends.'
    } elseif ($vgkRunning) {
        Write-Ok 'vgk esta en ejecucion.'
    }

    if ($vgkRunning -and ($vgc.Text -match '59' -or $vgc.ServiceExit -eq 59)) {
        Write-WarnLine 'vgk ya esta cargado, pero vgc sigue con el codigo 59 (VAN 59).'
        Write-WarnLine 'Reinstala Riot Vanguard de forma oficial:'
        Write-WarnLine '  1. Desinstala Riot Vanguard desde Configuracion > Aplicaciones.'
        Write-WarnLine '  2. Reinicia Windows.'
        Write-WarnLine '  3. Abre el cliente de Riot / League of Legends para que vuelva a instalar Vanguard.'
    } elseif ($vgkRunning) {
        Write-Ok 'Si League of Legends sigue mostrando VAN 59, desinstala Riot Vanguard desde Aplicaciones y abre el cliente de Riot para que lo reinstale.'
    } else {
        Write-Info 'Si despues de reiniciar vgk existe pero VAN 59 continua:'
        Write-Info '  1. Desinstala Riot Vanguard desde Configuracion > Aplicaciones.'
        Write-Info '  2. Reinicia Windows.'
        Write-Info '  3. Abre el cliente de Riot / League of Legends para que vuelva a instalar Vanguard.'
    }
}

# --- elevacion ---
$isAdmin = Test-IsAdmin
if (-not $isAdmin -and -not $DryRun) {
    $self = $PSCommandPath
    if (-not $self) { $self = $MyInvocation.MyCommand.Path }
    $argList = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', ('"{0}"' -f $self)
    )
    if ($Reboot) { $argList += '-Reboot' }
    if ($NoPause) { $argList += '-NoPause' }
    if ($BackupDir) { $argList += '-BackupDir'; $argList += ('"{0}"' -f $BackupDir) }
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList | Out-Null
        exit 0
    } catch {
        Write-ErrLine "No se pudo elevar el script: $($_.Exception.Message)"
        exit 1
    }
}

$logDir = Join-Path $PSScriptRoot 'logs'
if ($DryRun) {
    $logDir = $env:TEMP
} else {
    try {
        if (-not (Test-Path -LiteralPath $logDir)) {
            New-Item -ItemType Directory -Path $logDir -Force | Out-Null
        }
    } catch {
        $logDir = $env:TEMP
    }
}
$logFile = Join-Path $logDir ("Repair-Vanguard-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
try {
    Start-Transcript -Path $logFile -Force | Out-Null
    $script:TranscriptStarted = $true
} catch {
    Write-WarnLine "No se pudo iniciar el registro de la sesion: $($_.Exception.Message)"
}

try {
    Write-Info "Repair-Vanguard  $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Write-Info "Admin=$isAdmin DryRun=$DryRun BackupDir=$BackupDir"
    Write-Info "Log: $logFile"

    if (-not $isAdmin -and $DryRun) {
        Write-WarnLine 'DryRun sin administrador: solo lectura. No se cambia nada.'
    }

    foreach ($file in @('vgc.exe', 'vgk.sys')) {
        $path = Join-Path $InstallDir $file
        $sig = Test-RiotSignature $path
        if (-not $sig.Ok) {
            throw "La firma de Riot Games de $file no es valida o el archivo falta. $($sig.Detail)"
        }
        Write-Ok "OK: $file (firma de Riot Games valida)"
    }

    $vgkBefore = Get-ServiceQuery 'vgk'
    $vgcBefore = Get-ServiceQuery 'vgc'
    Write-Info "Estado inicial vgk: $($vgkBefore.State)"
    Write-Info "Estado inicial vgc: $($vgcBefore.State)"

    if (-not $DryRun) {
        Stop-RiotProcesses
        $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
        $stop = Invoke-Native -FilePath $sc -ArgumentList @('stop', 'vgc')
        if ($stop.ExitCode -eq 0) {
            Write-Info 'vgc detenido.'
        } else {
            Write-Info "sc stop vgc no era necesario o no se pudo detener (codigo $($stop.ExitCode)). Se continua."
        }
        $null = Backup-CurrentState
    } else {
        $targets = @(Get-TargetProcesses)
        Write-Info "DryRun: procesos de Riot/League abiertos: $($targets.Count). No se cierran."
        Write-Info 'DryRun: no se crea la copia de la instalacion.'
    }

    Restore-Vgk
    Restore-VgcIfMissing
    Set-VgcDemand

    if (-not $DryRun) {
        $vgcNow = Get-ServiceQuery 'vgc'
        if ($vgcNow.State -eq 'running') {
            Write-Ok 'vgc ya esta en ejecucion.'
        } elseif ($vgcNow.State -ne 'missing') {
            $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
            $start = Invoke-Native -FilePath $sc -ArgumentList @('start', 'vgc')
            Write-NativeResult $start
            if ($start.ExitCode -ne 0) {
                Write-WarnLine "vgc no ha arrancado ahora (codigo $($start.ExitCode)). Es normal si vgk aun no se ha cargado; se carga al reiniciar."
            } else {
                Write-Ok 'vgc iniciado.'
            }
        }
    }
} catch {
    $script:Failed = $true
    Write-ErrLine "ERROR: $($_.Exception.Message)"
} finally {
    try { Show-FinalStatus } catch { Write-ErrLine "No se pudo mostrar el resultado: $($_.Exception.Message)" }
}

$doReboot = $false
if ($Reboot -and -not $DryRun -and -not $script:Failed -and $isAdmin) {
    $answer = Read-Host 'Reiniciar Windows ahora? (S/N)'
    if ($answer -match '^[sSyY]') { $doReboot = $true }
} elseif ($Reboot -and $DryRun) {
    Write-Info 'DryRun: no se pregunta por el reinicio y no se reinicia.'
}

if ($script:TranscriptStarted) {
    try { Stop-Transcript | Out-Null } catch { }
}

if ($doReboot) {
    Write-WarnLine 'Reiniciando en 10 segundos...'
    shutdown.exe /r /t 10 /c "Reinicio tras reparar Riot Vanguard"
}

if (-not $NoPause -and -not $DryRun) {
    try { Read-Host 'Pulsa Enter para salir' | Out-Null } catch { }
}

if ($script:Failed) { exit 1 }
exit 0
