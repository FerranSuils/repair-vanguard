# Catalog and check helpers for Riot Vanguard VAN codes.
# Source: https://support.riotgames.com/en-us/riot/performance/vanguard-error-codes

function Get-VanCatalog {
    $path = Join-Path $PSScriptRoot 'VanCodes.psd1'
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Code catalog not found: $path"
    }
    return Import-PowerShellDataFile -LiteralPath $path
}

function Resolve-VanId([string] $Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $v = $Value.Trim().ToUpperInvariant()
    $v = $v -replace '^VAN\s*:?\s*', ''
    $v = $v -replace '^MISSING\s*', ''
    $v = $v -replace '\s+', ''
    $v = $v -replace ':', ''
    switch -Regex ($v) {
        '^RESTRICTION$' { return 'RESTRICTION' }
        '^RESTRICTION1$' { return 'RESTRICTION1' }
        '^RESTRICTION3$' { return 'RESTRICTION3' }
        '^RESTRICTION4$' { return 'RESTRICTION4' }
        '^RESTRICTION5$' { return 'RESTRICTION5' }
        '^(SOFTWARE)?INCOMPATIBLE(SOFTWARE)?$' { return 'INCOMPATIBLE-SOFTWARE' }
        '^INCOMPATIBLE-SOFTWARE$' { return 'INCOMPATIBLE-SOFTWARE' }
        '^(STATUS_)?VMD_?9001$' { return 'STATUS_VMD_9001' }
        '^(CONTROLADOR)?OEM(-?DRIVER)?$' { return 'OEM-DRIVER' }
        '^(STATUS_)?SB_?POLICY$' { return 'STATUS_SB_POLICY' }
        '^-?\d+$' { return $v }
    }
    return $v
}

function Find-VanEntry($Catalog, [string] $Id) {
    if (-not $Id) { return $null }
    foreach ($entry in @($Catalog.Codes)) {
        if ([string]$entry.Id -eq $Id) { return $entry }
    }
    return $null
}

function Show-VanList($Catalog) {
    Write-Host 'Riot Vanguard VAN codes'
    Write-Host ("Source: " + $Catalog.Source)
    Write-Host ''
    Write-Host ('{0,-22} {1,-12} {2}' -f 'Code', 'Type', 'Meaning')
    foreach ($entry in @($Catalog.Codes)) {
        $kind = if ($entry.RepairServices) { 'services' } else { 'check' }
        Write-Host ('{0,-22} {1,-12} {2}' -f $entry.Title, $kind, $entry.Description)
    }
    Write-Host ''
    Write-Host 'Type "services": the script can restore vgk/vgc if they are missing.'
    Write-Host 'Type "check": the script only checks and prints the manual steps from Riot.'
    Write-Host 'Use -Code 59, -Code -117, or -Name RESTRICTION1.'
}


function Get-EnglishErrorText($Text) {
    $t = [string]$Text
    if ($t -match 'privileg|denegado|denied|administrator') { return 'access denied or administrator rights are required' }
    foreach ($ch in $t.ToCharArray()) {
        if ([int]$ch -gt 127) { return 'Windows returned an error' }
    }
    if ($t -match '(?i)\b(no se|pudieron|requiere|ejecutar|comando)\b') { return 'Windows returned an error' }
    return $t
}

function Get-VgcServiceSpecificExit {
    $q = Get-ServiceQuery 'vgc'
    if ($q.State -eq 'missing') { return $null }
    $lines = @($q.Text -split "\r?\n" | Where-Object { $_ -match '\(0x[0-9a-fA-F]+\)' })
    if ($lines.Count -ge 2) {
        if ($lines[1] -match ':\s*(-?\d+)') { return [int]$Matches[1] }
    }
    if ($null -ne $q.ServiceExit) { return [int]$q.ServiceExit }
    return $null
}

function Find-VanInEvent($Catalog) {
    $known = @{}
    foreach ($entry in @($Catalog.Codes)) { $known[[string]$entry.Id] = $true }
    try {
        $events = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; StartTime = (Get-Date).AddDays(-2) } -MaxEvents 300 -ErrorAction Stop)
    } catch {
        return $null
    }
    foreach ($ev in $events) {
        $msg = [string]$ev.Message
        if ($msg -notmatch 'VAN') { continue }
        if ($msg -match 'VAN\s*(?:Missing\s*)?(-?\d+)') {
            $id = $Matches[1]
            if ($known.ContainsKey($id)) {
                return [pscustomobject]@{ Id = $id; Detail = "event $($ev.Id) $($ev.TimeCreated)" }
            }
        }
    }
    return $null
}

function Get-DetectedVan($Catalog) {
    $vgcExit = Get-VgcServiceSpecificExit
    $vgk = Get-ServiceQuery 'vgk'
    if ($null -ne $vgcExit -and $vgcExit -ne 0) {
        $id = [string]$vgcExit
        if (Find-VanEntry $Catalog $id) {
            return [pscustomobject]@{ Id = $id; Reason = "vgc service-specific exit code: $vgcExit" }
        }
    }
    $fromEvent = Find-VanInEvent $Catalog
    if ($fromEvent) {
        return [pscustomobject]@{ Id = $fromEvent.Id; Reason = "System event log: $($fromEvent.Detail)" }
    }
    if ($vgk.State -eq 'missing') {
        return [pscustomobject]@{ Id = '59'; Reason = 'vgk is not installed; using the VAN 59 flow' }
    }
    return [pscustomobject]@{ Id = $null; Reason = 'could not infer the VAN code' }
}

function Write-Check([string] $Text) {
    Write-Host ("  - " + $Text)
}

function Invoke-VanCheck([string[]] $Checks) {
    $wanted = @($Checks | Where-Object { $_ })
    if ($wanted.Count -eq 0) {
        Write-Info 'This code has no automatic checks.'
        return
    }
    Write-Host ''
    Write-Host '=== Checks ==='

    if ($wanted -contains 'services' -or $wanted -contains 'signatures') {
        $vgk = Get-ServiceQuery 'vgk'
        $vgc = Get-ServiceQuery 'vgc'
        $vgcStart = Get-RegValue $VgcKey 'Start'
        $vgkStart = Get-RegValue $VgkKey 'Start'
        Write-Check "vgk: $($vgk.State); Start=$vgkStart (1 = system start)"
        Write-Check "vgc: $($vgc.State); Start=$vgcStart (2 = automatic, 3 = demand, 4 = disabled)"
        $svcExit = Get-VgcServiceSpecificExit
        Write-Check "vgc service-specific exit code: $svcExit"
        if ($vgcStart -eq 4) {
            Write-WarnLine '  vgc is disabled. Riot says Vanguard must be able to start.'
        }
    }

    if ($wanted -contains 'signatures') {
        foreach ($file in @('vgc.exe', 'vgk.sys')) {
            $path = Join-Path $InstallDir $file
            $sig = Test-RiotSignature $path
            if ($sig.Ok) { Write-Check "$file : valid Riot Games signature" }
            else { Write-Check "$file : $($sig.Detail)" }
        }
    }

    if ($wanted -contains 'windows') {
        try {
            $cv = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
            $build = [int]$cv.CurrentBuild
            $ubr = $cv.UBR
            $display = $cv.DisplayVersion
            $product = $cv.ProductName
            Write-Check "Windows: $product $display build $build.$ubr"
            if ($build -ge 19041) { Write-Check 'Build is Windows 10 20H1 (19041) or newer.' }
            else { Write-Check 'Build is older than Windows 10 20H1 (19041). Riot says to update Windows.' }
            if ($build -ge 19045) { Write-Check 'Build is 19045 or newer.' }
            else { Write-Check 'Build is older than 19045, the minimum cited for VAN: RESTRICTION.' }
        } catch {
            Write-Check "Could not read the Windows version: $(Get-EnglishErrorText $_.Exception.Message)"
        }
    }

    if ($wanted -contains 'secureboot') {
        try {
            $sb = Confirm-SecureBootUEFI -ErrorAction Stop
            if ($sb) { Write-Check 'Secure Boot: enabled.' }
            else { Write-Check 'Secure Boot: disabled. Enable it in the BIOS/UEFI.' }
        } catch {
            Write-Check "Secure Boot: could not be checked ($(Get-EnglishErrorText $_.Exception.Message)). This may require administrator rights or a system that is not UEFI."
        }
        try {
            $fw = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'PEFirmwareType' -ErrorAction Stop).PEFirmwareType
            if ($fw -eq 2) { Write-Check 'Firmware: UEFI.' }
            elseif ($fw -eq 1) { Write-Check 'Firmware: legacy BIOS, not UEFI.' }
            else { Write-Check "Firmware: type $fw." }
        } catch {
            Write-Check 'Firmware: could not read PEFirmwareType.'
        }
    }

    if ($wanted -contains 'tpm') {
        try {
            $tpm = Get-Tpm -ErrorAction Stop
            if ($tpm -is [string] -or -not ($tpm.PSObject.Properties.Name -contains 'TpmPresent')) {
                Write-Check "TPM: could not be checked ($(Get-EnglishErrorText $tpm))."
            } else {
                Write-Check "TPM present: $($tpm.TpmPresent); ready: $($tpm.TpmReady); enabled: $($tpm.TpmEnabled); activated: $($tpm.TpmActivated)"
            }
        } catch {
            Write-Check "TPM: could not be checked with Get-Tpm ($(Get-EnglishErrorText $_.Exception.Message))."
        }
    }

    if ($wanted -contains 'hvci') {
        $hvci = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled'
        if ($null -eq $hvci) { Write-Check 'Memory integrity (HVCI): no Enabled value in the registry.' }
        elseif ($hvci -eq 1) { Write-Check 'Memory integrity (HVCI): enabled.' }
        else { Write-Check "Memory integrity (HVCI): disabled (Enabled=$hvci)." }
        try {
            $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName 'Win32_DeviceGuard' -ErrorAction Stop
            $running = @($dg.SecurityServicesRunning)
            if ($running -contains 2) { Write-Check 'HVCI is running according to Win32_DeviceGuard.' }
            else { Write-Check 'HVCI is not running according to Win32_DeviceGuard.' }
            Write-Check "VBS status: $($dg.VirtualizationBasedSecurityStatus) (2 = running)"
        } catch {
            Write-Check "DeviceGuard: could not be queried ($(Get-EnglishErrorText $_.Exception.Message))."
        }
    }

    if ($wanted -contains 'time') {
        Write-Check ("Local date and time: " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
        Write-Check ("Time zone: " + [TimeZoneInfo]::Local.Id)
        try {
            $tz = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters' -ErrorAction Stop
            Write-Check "Time service type: $($tz.Type)"
        } catch {
            Write-Check 'Could not read the Windows Time service configuration.'
        }
    }

    if ($wanted -contains 'drives') {
        $winDrive = $env:SystemDrive
        Write-Check "Windows drive: $winDrive"
        $gameRoots = @(
            'C:\Riot Games\League of Legends',
            'C:\Riot Games\VALORANT'
        )
        $foundGame = $false
        foreach ($root in @(Get-PSDrive -PSProvider FileSystem | ForEach-Object { $_.Root })) {
            foreach ($rel in @('Riot Games\League of Legends', 'Riot Games\VALORANT')) {
                $candidate = Join-Path $root $rel
                if (Test-Path -LiteralPath $candidate) {
                    $foundGame = $true
                    $gameDrive = [IO.Path]::GetPathRoot($candidate)
                    $same = ($gameDrive.TrimEnd('\') -eq $winDrive.TrimEnd('\'))
                    Write-Check "Game found at $candidate (drive $gameDrive). Same drive as Windows: $same"
                }
            }
        }
        if (-not $foundGame) { Write-Check 'League of Legends or VALORANT folder was not found on the drives.' }
        $null = $gameRoots
    }

    if ($wanted -contains 'vm') {
        try {
            $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
            Write-Check "Equipo: $($cs.Manufacturer) $($cs.Model)"
            $text = "$($cs.Manufacturer) $($cs.Model)"
            if ($text -match 'VMware|VirtualBox|Virtual Machine|KVM|QEMU|Xen|Hyper-V') {
                Write-Check 'The manufacturer or model looks like a virtual machine.'
            } else {
                Write-Check 'The manufacturer or model does not look like a known virtual machine.'
            }
            Write-Check "Hypervisor present: $($cs.HypervisorPresent)"
        } catch {
            Write-Check "Could not query the computer: $(Get-EnglishErrorText $_.Exception.Message)"
        }
    }

    if ($wanted -contains 'crashdump') {
        $dump = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' 'CrashDumpEnabled'
        if ($null -eq $dump) { Write-Check 'Memory dumps: could not read CrashDumpEnabled.' }
        elseif ($dump -eq 0) { Write-Check 'Memory dumps: disabled (none).' }
        else { Write-Check "Memory dumps: CrashDumpEnabled=$dump. Riot says Write debugging information should be (none)." }
    }

    if ($wanted -contains 'killer') {
        $killer = @(Get-Service -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -match 'Killer' -or $_.DisplayName -match 'Killer'
        })
        if ($killer.Count -eq 0) {
            Write-Check 'Killer Network Service was not found.'
        } else {
            foreach ($svc in $killer) {
                Write-Check "Killer: $($svc.Name) ($($svc.DisplayName)) status $($svc.Status), start $($svc.StartType)"
            }
        }
    }

    if ($wanted -contains 'oemdrivers') {
        $drivers = @(
            @{ File = 'iastorvd.sys'; Note = 'Intel VMD/RST' },
            @{ File = 'secnvme.sys'; Note = 'third-party NVMe' },
            @{ File = 'solidnvm.sys'; Note = 'third-party NVMe' },
            @{ File = 'asstahci64.sys'; Note = 'third-party SATA AHCI' },
            @{ File = 'mtkwl6ex.sys'; Note = 'MediaTek RZ616 Wi-Fi 6E' }
        )
        $dir = Join-Path $env:SystemRoot 'System32\drivers'
        foreach ($d in $drivers) {
            $path = Join-Path $dir $d.File
            if (Test-Path -LiteralPath $path) {
                $ver = [Diagnostics.FileVersionInfo]::GetVersionInfo($path).FileVersion
                Write-Check "$($d.File) present ($($d.Note)), version $ver"
            } else {
                Write-Check "$($d.File) is not in $dir ($($d.Note))"
            }
        }
    }

    if ($wanted -contains 'bootstatus') {
        $candidates = @(
            (Join-Path $InstallDir 'vgkbootstatus.dat'),
            (Join-Path $env:SystemRoot 'vgkbootstatus.dat'),
            (Join-Path $env:SystemRoot 'System32\vgkbootstatus.dat')
        )
        $found = @($candidates | Where-Object { Test-Path -LiteralPath $_ })
        if ($found.Count -eq 0) {
            Write-Check 'vgkbootstatus.dat was not found in the usual locations. The script does not delete it.'
        } else {
            foreach ($f in $found) { Write-Check "Found $f. The script does not delete it; Riot says to delete it manually if it is corrupted." }
        }
    }

    if ($wanted -contains 'exploit') {
        try {
            $mit = Get-ProcessMitigation -System -ErrorAction Stop
            Write-Check ("System exploit protection: DEP=" + $mit.DEP.Enable + " CFG=" + $mit.CFG.Enable)
        } catch {
            Write-Check 'Could not read exploit protection. Check it in Windows Security.'
        }
    }
}

function Show-VanGuidance($Entry) {
    Write-Host ''
    Write-Host ("=== " + $Entry.Title + " ===")
    Write-Host $Entry.Description
    Write-Host ("Article: " + $Entry.Source)
    Write-Host ("Automatic: " + $Entry.Auto)
    Write-Host 'Manual steps according to Riot:'
    $n = 1
    foreach ($step in @($Entry.Manual)) {
        Write-Host ("  $n. $step")
        $n++
    }
}
