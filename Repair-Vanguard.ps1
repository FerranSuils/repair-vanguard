#Requires -Version 5.1
<#
.SYNOPSIS
    Repairs or diagnoses Riot Vanguard VAN errors.
.DESCRIPTION
    Restores the vgk driver if it is missing, using the registry backup in
    Desktop\vanguard-backup, and sets vgc to demand start.
    Idempotent: if vgk already exists with the correct configuration, it is not recreated.
    If vgk is installed but stopped, it says that a reboot is required.
.PARAMETER BackupDir
    Folder containing HKLM_SYSTEM_CurrentControlSet_Services_vgk.reg and the vgc .reg file.
.PARAMETER DryRun
    Shows what it would do. Does not request elevation and changes nothing.
.PARAMETER Reboot
    When finished, asks whether to restart Windows (Y/N).
.PARAMETER NoPause
    Does not wait for Enter at the end.
.PARAMETER Code
    VAN code to handle, for example 59, -117, or 9001. If omitted, the script tries to detect it.
.PARAMETER Name
    Named VAN error, for example RESTRICTION1, INCOMPATIBLE-SOFTWARE, or OEM-DRIVER.
.PARAMETER List
    Prints every supported VAN code and exits. Does not request elevation.
#>
[CmdletBinding()]
param(
    [string] $BackupDir = 'C:\Users\Ferran Suils\Desktop\vanguard-backup',
    [string] $Code,
    [string] $Name,
    [switch] $List,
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

. (Join-Path $PSScriptRoot 'scripts\VanSupport.ps1')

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
        return [pscustomobject]@{ Ok = $false; Detail = "Does not exist: $Path" }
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
        Write-Info 'No Riot, League, or vgtray processes are running.'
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
            Write-Info "Closed: $procName ($procId)"
        } catch {
            Write-WarnLine "Could not close $procName : $($_.Exception.Message)"
        }
    }

    $deadline = (Get-Date).AddSeconds(20)
    do {
        $left = @(Get-TargetProcesses)
        if ($left.Count -eq 0) {
            Write-Ok 'Riot and League processes closed.'
            return
        }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $deadline)

    $still = @(Get-TargetProcesses | ForEach-Object {
        try { $_.ProcessName } catch { $null }
    } | Where-Object { $_ } | Select-Object -Unique)
    throw "Riot or League processes are still running: $($still -join ', '). Close them and run the script again."
}

function Backup-CurrentState {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $savedDir = "C:\Program Files\Riot Vanguard.bak-$stamp"
    if (Test-Path -LiteralPath $savedDir) {
        $savedDir = "C:\Program Files\Riot Vanguard.bak-$stamp-$PID"
    }
    Write-Info "Saving a copy of the current installation to $savedDir ..."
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
                throw "Could not export the current registry for $name (code $($result.ExitCode))."
            }
        } else {
            Write-Info "There is no $name registry key to export."
        }
    }
    Write-Ok "Backup saved to $savedDir"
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
            Write-Ok 'vgk already exists with the correct configuration. It is not recreated.'
            return
        }
        Write-WarnLine 'vgk exists, but its configuration does not match the backup. It is corrected without deleting it.'
        if ($DryRun) {
            Write-Info 'DryRun: the vgk configuration would be corrected.'
            return
        }
        if ($haveBackup) {
            $code = Import-RegFile $backupFile
            if ($code -ne 0) { Write-WarnLine "Importing the vgk backup returned $code." }
        }
        if (-not (Test-VgkConfigOk)) {
            Set-VgkMinifilterValues
            $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
            $cfg = Invoke-Native -FilePath $sc -ArgumentList @('config', 'vgk', 'start=', 'system', 'type=', 'kernel', 'group=', 'System Reserved', 'binPath=', $VgkImage)
            Write-NativeResult $cfg
        }
        if (Test-VgkConfigOk) {
            Write-Ok 'vgk configuration corrected.'
            $script:Changed = $true
            $script:NeedsReboot = $true
        } else {
            throw 'vgk exists, but it could not be set to the backup configuration.'
        }
        return
    }

    Write-Info 'vgk is not installed. Restoring it.'
    if ($DryRun) {
        if ($haveBackup) {
            Write-Info "DryRun: vgk would be created and $backupFile would be imported"
        } else {
            Write-Info 'DryRun: there is no vgk backup; vgk would be created with sc.exe and the known minifilter values.'
        }
        return
    }

    $created = $false
    if ($haveBackup) {
        Write-Info "Importing vgk backup: $backupFile"
        $importCode = Import-RegFile $backupFile
        $afterImport = Get-ServiceQuery 'vgk'
        if ($importCode -eq 0 -and $afterImport.State -ne 'missing' -and (Test-VgkConfigOk)) {
            Write-Ok 'vgk restored from the registry backup.'
            $created = $true
        } else {
            Write-WarnLine 'The import alone did not register the vgk service. It is created with sc.exe and imported again.'
        }
    } else {
        Write-WarnLine "Could not find $backupFile. Using the fallback creation."
    }

    if (-not $created) {
        $createCode = New-VgkService
        $afterCreate = Get-ServiceQuery 'vgk'
        if ($createCode -ne 0 -and $afterCreate.State -eq 'missing') {
            throw "Could not create vgk (code $createCode)."
        }
        if ($haveBackup) {
            $importCode = Import-RegFile $backupFile
            if ($importCode -ne 0) {
                Write-WarnLine "Could not import the vgk backup (code $importCode). Applying the known values."
                Set-VgkMinifilterValues
            }
        } else {
            Set-VgkMinifilterValues
        }
    }

    if (-not (Test-Path -LiteralPath $VgkKey)) {
        throw 'After the restore, the vgk registry key still does not exist.'
    }
    if (-not (Test-VgkConfigOk)) {
        Write-WarnLine 'vgk was created, but some values are missing. Filling in the backup values.'
        Set-VgkMinifilterValues
    }
    if (-not (Test-VgkConfigOk)) {
        throw 'vgk did not end up with the expected Type=1, Start=1, ImagePath, Group, and Instances.'
    }
    $final = Get-ServiceQuery 'vgk'
    if ($final.State -eq 'missing') {
        throw 'The vgk registry key exists, but the service is not registered. Restart and run the script again.'
    }
    Write-Ok 'vgk restored.'
    $script:Changed = $true
    $script:NeedsReboot = $true
}

function Restore-VgcIfMissing {
    $query = Get-ServiceQuery 'vgc'
    if ($query.State -ne 'missing') {
        Write-Ok 'The vgc service already exists; it is not recreated.'
        return
    }
    Write-Info 'vgc is not installed. Restoring it.'
    if ($DryRun) {
        Write-Info 'DryRun: vgc would be restored.'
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
        throw 'Could not restore the vgc service.'
    }
    Write-Ok 'vgc restored.'
    $script:Changed = $true
}

function Set-VgcDemand {
    $start = Get-RegValue $VgcKey 'Start'
    if ($start -eq 3) {
        Write-Ok 'vgc is already set to demand start (Start=3).'
        return
    }
    if ($DryRun) {
        Write-Info "DryRun: vgc has Start=$start; it would be changed to demand start (Start=3)."
        return
    }
    $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
    $result = Invoke-Native -FilePath $sc -ArgumentList @('config', 'vgc', 'start=', 'demand')
    Write-NativeResult $result
    if ($result.ExitCode -ne 0) {
        throw "Could not set vgc to demand start (code $($result.ExitCode))."
    }
    Write-Ok 'vgc set to demand start.'
    $script:Changed = $true
}

function Show-FinalStatus {
    Write-Host ''
    Write-Host '=== Result ==='
    $vgk = Get-ServiceQuery 'vgk'
    $vgc = Get-ServiceQuery 'vgc'
    $vgkPresent = Test-Path -LiteralPath $VgkKey
    $vgkOk = Test-VgkConfigOk
    $vgkStart = Get-RegValue $VgkKey 'Start'
    $vgkType = Get-RegValue $VgkKey 'Type'
    $vgkImageValue = Get-RegValue $VgkKey 'ImagePath'
    $vgcStart = Get-RegValue $VgcKey 'Start'

    Write-Info "vgk registry present: $vgkPresent"
    Write-Info "vgk configuration correct: $vgkOk (Type=$vgkType Start=$vgkStart ImagePath=$vgkImageValue)"
    Write-Info "vgk state: $($vgk.State)"
    Write-Info "vgc state: $($vgc.State)"
    Write-Info "vgc Start=$vgcStart (3 = demand start)"

    $vgkRunning = ($vgk.State -eq 'running')
    if ($vgkPresent -and -not $vgkRunning) {
        $script:NeedsReboot = $true
    }

    if ($script:Failed) {
        Write-ErrLine 'The repair did not complete. Review the error above.'
        return
    }

    if ($DryRun) {
        Write-WarnLine 'DryRun: nothing was changed.'
        if ($vgkPresent -and -not $vgkRunning) {
            Write-WarnLine 'vgk is installed but not running. Windows must be restarted to load it.'
        }
        return
    }

    if (-not $vgkPresent) {
        Write-ErrLine 'vgk is still missing from the registry.'
        $script:Failed = $true
        return
    }

    if ($script:NeedsReboot) {
        Write-WarnLine 'A Windows restart is required. vgk loads when the system starts.'
        Write-WarnLine 'After the restart, open League of Legends.'
    } elseif ($vgkRunning) {
        Write-Ok 'vgk is running.'
    }

    if ($vgkRunning -and ($vgc.Text -match '59' -or $vgc.ServiceExit -eq 59)) {
        Write-WarnLine 'vgk is loaded, but vgc still reports code 59 (VAN 59).'
        Write-WarnLine 'Reinstall Riot Vanguard using the official method:'
        Write-WarnLine '  1. Uninstall Riot Vanguard from Settings > Apps.'
        Write-WarnLine '  2. Restart Windows.'
        Write-WarnLine '  3. Open the Riot Client / League of Legends so it reinstalls Vanguard.'
    } elseif ($vgkRunning) {
        Write-Ok 'If League of Legends still shows VAN 59, uninstall Riot Vanguard from Apps and open the Riot Client so it reinstalls Vanguard.'
    } else {
        Write-Info 'If after the restart vgk exists but VAN 59 continues:'
        Write-Info '  1. Uninstall Riot Vanguard from Settings > Apps.'
        Write-Info '  2. Restart Windows.'
        Write-Info '  3. Open the Riot Client / League of Legends so it reinstalls Vanguard.'
    }
}

# --- list, no elevation ---
$catalog = Get-VanCatalog
if ($List) {
    Show-VanList $catalog
    exit 0
}

# --- elevation ---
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
    if ($Code) { $argList += '-Code'; $argList += ('"{0}"' -f $Code) }
    if ($Name) { $argList += '-Name'; $argList += ('"{0}"' -f $Name) }
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList | Out-Null
        exit 0
    } catch {
        Write-ErrLine "Could not elevate the script: $($_.Exception.Message)"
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
    Write-WarnLine "Could not start the session transcript: $($_.Exception.Message)"
}

try {
    Write-Info "Repair-Vanguard  $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Write-Info "Admin=$isAdmin DryRun=$DryRun BackupDir=$BackupDir"
    Write-Info "Log: $logFile"

    $selected = $null
    $selectionReason = ''
    $runRepair = $true
    if ($Code -or $Name) {
        $raw = if ($Code) { $Code } else { $Name }
        $id = Resolve-VanId $raw
        $selected = Find-VanEntry $catalog $id
        if (-not $selected) { throw "Unrecognized VAN code: $raw. Use -List to see the codes." }
        $selectionReason = "specified by the user: $raw"
    } else {
        $detected = Get-DetectedVan $catalog
        $selectionReason = $detected.Reason
        if ($detected.Id) { $selected = Find-VanEntry $catalog $detected.Id }
    }

    if ($selected) {
        Write-Info "Code: $($selected.Title) ($selectionReason)"
        $runRepair = [bool]$selected.RepairServices
        $vgkNow = Get-ServiceQuery 'vgk'
        if (-not $runRepair -and $vgkNow.State -eq 'missing') {
            Write-WarnLine 'vgk is not installed. The service repair is also applied.'
            $runRepair = $true
        }
    } else {
        Write-WarnLine "Could not infer the code ($selectionReason). Running the generic repair and all checks."
        $runRepair = $true
    }

    if (-not $isAdmin -and $DryRun) {
        Write-WarnLine 'DryRun without administrator rights: read-only. Nothing is changed.'
    }

    if ($runRepair) {
    foreach ($file in @('vgc.exe', 'vgk.sys')) {
        $path = Join-Path $InstallDir $file
        $sig = Test-RiotSignature $path
        if (-not $sig.Ok) {
            throw "The Riot Games signature of $file is not valid or the file is missing. $($sig.Detail)"
        }
        Write-Ok "OK: $file (valid Riot Games signature)"
    }

    $vgkBefore = Get-ServiceQuery 'vgk'
    $vgcBefore = Get-ServiceQuery 'vgc'
    Write-Info "Initial vgk state: $($vgkBefore.State)"
    Write-Info "Initial vgc state: $($vgcBefore.State)"

    if (-not $DryRun) {
        Stop-RiotProcesses
        $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
        $stop = Invoke-Native -FilePath $sc -ArgumentList @('stop', 'vgc')
        if ($stop.ExitCode -eq 0) {
            Write-Info 'vgc stopped.'
        } else {
            Write-Info "sc stop vgc was not needed or could not stop it (code $($stop.ExitCode)). Continuing."
        }
        $null = Backup-CurrentState
    } else {
        $targets = @(Get-TargetProcesses)
        Write-Info "DryRun: open Riot/League processes: $($targets.Count). They are not closed."
        Write-Info 'DryRun: the installation backup is not created.'
    }

    Restore-Vgk
    Restore-VgcIfMissing
    Set-VgcDemand

    if (-not $DryRun) {
        $vgcNow = Get-ServiceQuery 'vgc'
        if ($vgcNow.State -eq 'running') {
            Write-Ok 'vgc is already running.'
        } elseif ($vgcNow.State -ne 'missing') {
            $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
            $start = Invoke-Native -FilePath $sc -ArgumentList @('start', 'vgc')
            Write-NativeResult $start
            if ($start.ExitCode -ne 0) {
                Write-WarnLine "vgc did not start now (code $($start.ExitCode)). This is normal if vgk has not loaded yet; it loads on restart."
            } else {
                Write-Ok 'vgc started.'
            }
        }
    }
    } else {
        Write-Info 'This code is not repaired by changing services. Processes are not closed and Vanguard is not modified.'
    }

    if ($selected) {
        Show-VanGuidance $selected
        Invoke-VanCheck @($selected.Checks)
    } else {
        Write-Host ''
        Write-Host '=== General checks ==='
        Invoke-VanCheck @('services', 'signatures', 'windows', 'secureboot', 'tpm', 'hvci', 'time', 'drives', 'vm', 'crashdump', 'killer', 'oemdrivers', 'bootstatus')
    }
} catch {
    $script:Failed = $true
    Write-ErrLine "ERROR: $($_.Exception.Message)"
} finally {
    try { Show-FinalStatus } catch { Write-ErrLine "Could not show the result: $($_.Exception.Message)" }
}

$doReboot = $false
if ($Reboot -and -not $DryRun -and -not $script:Failed -and $isAdmin) {
    $answer = Read-Host 'Restart Windows now? (Y/N)'
    if ($answer -match '^[yY]') { $doReboot = $true }
} elseif ($Reboot -and $DryRun) {
    Write-Info 'DryRun: the restart is not offered and Windows is not restarted.'
}

if ($script:TranscriptStarted) {
    try { Stop-Transcript | Out-Null } catch { }
}

if ($doReboot) {
    Write-WarnLine 'Restarting in 10 seconds...'
    shutdown.exe /r /t 10 /c "Restart after repairing Riot Vanguard"
}

if (-not $NoPause -and -not $DryRun) {
    try { Read-Host 'Press Enter to exit' | Out-Null } catch { }
}

if ($script:Failed) { exit 1 }
exit 0
