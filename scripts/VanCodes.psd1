@{
    Source = 'https://support.riotgames.com/en-us/riot/performance/vanguard-error-codes'
    Codes = @(
        @{
            Id = 'RESTRICTION'
            Title = 'VAN: RESTRICTION'
            Description = 'Vanguard currently requires a Windows update or security setting change before the game can launch. It is not an account ban or a Hardware ID (HWID) ban.'
            RepairServices = $false
            Checks = @('services', 'windows', 'secureboot', 'tpm', 'hvci')
            Auto = 'None. Checks Windows, Secure Boot, TPM, and Memory Integrity.'
            Manual = @(
                'Read the exact error message. It says which requirement is pending.'
                'If it says Windows needs an update, install all available Windows updates, restart your PC, then launch the game again. Riot cites Windows build 19045 or newer as a minimum. If the message asks for build 26100 or newer, that requirement is only supported on Windows 11.'
                'If it names a security feature, enable it with Riot''s guide: TPM 2.0, Secure Boot, Memory Integrity (HVCI/VBS), or IOMMU.'
                'After the change, restart your PC and launch the game again.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/penalties/error-van-restriction'
        }
        @{
            Id = 'RESTRICTION1'
            Title = 'VAN: RESTRICTION 1'
            Description = 'Vanguard couldn''t verify that Secure Boot is enabled and working correctly. Secure Boot may be disabled, the system may not be using UEFI, or the BIOS may need an update.'
            RepairServices = $false
            Checks = @('secureboot')
            Auto = 'None. Checks Secure Boot and whether the firmware is UEFI.'
            Manual = @(
                'Enable Secure Boot using Riot''s guide, restart your PC, and launch the game again.'
                'If Secure Boot is already enabled and the restriction remains, update the BIOS using Riot''s guide, then launch the game again.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/penalties/error-van-restriction-1'
        }
        @{
            Id = 'RESTRICTION3'
            Title = 'VAN: RESTRICTION 3'
            Description = 'Vanguard couldn''t verify the game from the drive where it is installed. The game must be on the same internal drive as Windows.'
            RepairServices = $false
            Checks = @('drives')
            Auto = 'None. Compares the Windows drive with the game drive.'
            Manual = @(
                'Identify the drive where Windows is installed. For most players this is C:\, and it contains the Windows folder.'
                'If the game is on an external USB drive or a different internal drive, uninstall and reinstall it on the same internal drive as Windows.'
                'After reinstalling, restart your PC and launch the game again.'
                'If the game is already on the same internal drive as Windows and the restriction remains, contact Player Support.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/penalties/error-van-restriction-3'
        }
        @{
            Id = 'RESTRICTION4'
            Title = 'VAN: RESTRICTION 4'
            Description = 'Riot Vanguard couldn''t verify the PC''s Secure Boot configuration.'
            RepairServices = $false
            Checks = @('secureboot')
            Auto = 'None. Checks Secure Boot.'
            Manual = @(
                'Enable Secure Boot using Riot''s guide, restart your PC, and launch the game again.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/penalties/error-van-restriction-4'
        }
        @{
            Id = 'RESTRICTION5'
            Title = 'VAN: RESTRICTION 5'
            Description = 'Vanguard couldn''t verify that Memory Integrity, also known as HVCI/VBS, is enabled and running correctly.'
            RepairServices = $false
            Checks = @('hvci')
            Auto = 'None. Checks Memory Integrity and virtualization.'
            Manual = @(
                'Enable Memory Integrity using Riot''s instructions, including the Windows, virtualization, and BIOS/UEFI checks for HVCI/VBS.'
                'Restart your PC and launch the game again.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/penalties/error-van-restriction-5'
        }
        @{
            Id = 'INCOMPATIBLE-SOFTWARE'
            Title = 'VAN: INCOMPATIBLE SOFTWARE'
            Description = 'Riot Vanguard detected software or a driver that isn''t compatible with its security requirements. The error message shows the file path.'
            RepairServices = $false
            Checks = @('services')
            Auto = 'None. Does not uninstall software or delete files.'
            Manual = @(
                'Note the file path shown in the error message.'
                'Uninstall the associated software from Settings > Apps > Installed apps, or Control Panel > Programs and Features, then restart.'
                'If the software cannot be uninstalled, go to the path shown and delete the flagged .sys file if necessary, then restart.'
                'If the error persists, configure DNS using Riot''s guide.'
                'Disable any VPN or proxy.'
                'If it persists, reinstall Vanguard: manually uninstall it, restart, then launch the game to reinstall Vanguard.'
                'If it persists, contact Player Support.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-incompatible-software'
        }
        @{
            Id = 'STATUS_VMD_9001'
            Title = 'VAN: STATUS_VMD_9001'
            Description = 'Riot Vanguard detected an issue communicating with the Intel Volume Management Device (VMD) controller, most commonly on systems using Intel Rapid Storage Technology (RST).'
            RepairServices = $false
            Checks = @('oemdrivers')
            Auto = 'None. Looks for the Intel VMD/RST driver.'
            Manual = @(
                'Download the compatible Intel VMD/RST driver, open the installer, and follow the instructions.'
                'Restart the computer, then launch the game again.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-status-vmd-9001'
        }
        @{
            Id = 'OEM-DRIVER'
            Title = 'VAN: INCOMPATIBLE OEM DRIVER'
            Description = 'Vanguard detected a driver that doesn''t meet its security requirements. This can affect Intel VMD/RST, NVMe or SATA drivers, and some Wi-Fi drivers.'
            RepairServices = $false
            Checks = @('oemdrivers')
            Auto = 'None. Looks for the drivers named by Riot.'
            Manual = @(
                'Note the driver named in the error message.'
                'If it is iastorvd.sys, download the compatible Intel VMD/RST driver, install it, restart, and launch the game again.'
                'If it is secnvme.sys or solidnvm.sys, in Device Manager update the driver and choose the Microsoft NVM Express Controller, then restart.'
                'If it is asstahci64.sys, in Device Manager update the driver and choose the Standard SATA AHCI Controller from Microsoft, then restart.'
                'If it is mtkwl6ex.sys or the MediaTek RZ616 Wi-Fi 6E adapter, the driver version must be 3.5 or higher. Update it from Windows Update > Advanced options > Optional updates, or from the Microsoft Update Catalog, then restart.'
                'If the error names a different driver or persists, contact Player Support and include the driver name.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/van-incompatible-oem-driver'
        }
        @{
            Id = 'STATUS_SB_POLICY'
            Title = 'VAN: STATUS_SB_POLICY'
            Description = 'Riot Vanguard detected a problem with the Secure Boot configuration. Even if Secure Boot is enabled, Riot says to reset the Secure Boot keys to factory settings.'
            RepairServices = $false
            Checks = @('secureboot')
            Auto = 'None. Checks whether Secure Boot is enabled. Does not change BIOS keys.'
            Manual = @(
                'Reset the Secure Boot keys to factory settings, even if Secure Boot is enabled.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-status-sb-policy'
        }
        @{
            Id = '-117'
            Title = 'VAN Missing -117'
            Description = 'Riot Vanguard isn''t running, and since it is required for the game, the client closes automatically.'
            RepairServices = $true
            Checks = @('services', 'signatures')
            Auto = 'Repairs services if they are missing: restores vgk from the backup if it does not exist, and sets vgc to demand start.'
            Manual = @(
                'Restart your PC so Vanguard starts again.'
                'If it continues, reinstall Vanguard: manually uninstall it, restart, then launch the game to reinstall Vanguard.'
                'Perform a clean boot to identify background apps or services that interfere.'
                'If it continues, reinstall the game.'
                'If it persists, contact Player Support.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-missing--117'
        }
        @{
            Id = '-104'
            Title = 'VAN -104'
            Description = 'Riot Vanguard is having trouble starting, staying connected, or confirming everything is ready while the game is launching or running.'
            RepairServices = $false
            Checks = @('services', 'time')
            Auto = 'None for the connection itself. Checks services and date/time.'
            Manual = @(
                'Restart your PC. This gives Vanguard a fresh startup and can resolve many temporary connection issues.'
                'Check your Windows date, time, and time zone settings. Incorrect settings can cause services and secure connections to fail before the game fully launches.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files. Follow Riot''s guide to uninstall and reinstall the game.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--104'
        }
        @{
            Id = '-102'
            Title = 'VAN -102'
            Description = 'Riot Vanguard is having trouble starting, staying connected, or confirming everything is ready while the game is launching or running.'
            RepairServices = $false
            Checks = @('services', 'time')
            Auto = 'None for the connection itself. Checks services and date/time.'
            Manual = @(
                'Restart your PC. This gives Vanguard a fresh startup and can resolve many temporary connection issues.'
                'Check your Windows date, time, and time zone settings. Incorrect settings can cause services and secure connections to fail before the game fully launches.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files. Follow Riot''s guide to uninstall and reinstall the game.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--102'
        }
        @{
            Id = '-101'
            Title = 'VAN -101'
            Description = 'Riot Vanguard detected an unsupported system configuration: the system does not meet the League of Legends system requirements.'
            RepairServices = $false
            Checks = @('windows')
            Auto = 'None. Reports the Windows version.'
            Manual = @(
                'If the computer does not meet the League of Legends system requirements, use a compatible computer or operating system before playing again.'
                'If the computer does meet the requirements and the error remains, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--101'
        }
        @{
            Id = '-92'
            Title = 'VAN -92'
            Description = 'Riot Vanguard is having trouble starting, staying connected, or confirming everything is ready while the game is launching or running.'
            RepairServices = $false
            Checks = @('services', 'time')
            Auto = 'None for the connection itself. Checks services and date/time.'
            Manual = @(
                'Restart your PC. This gives Vanguard a fresh startup and can resolve many temporary connection issues.'
                'Check your Windows date, time, and time zone settings. Incorrect settings can cause services and secure connections to fail before the game fully launches.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files. Follow Riot''s guide to uninstall and reinstall the game.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--92'
        }
        @{
            Id = '-83'
            Title = 'VAN -83'
            Description = 'Riot Vanguard is having trouble starting, staying connected, or confirming everything is ready while the game is launching or running.'
            RepairServices = $false
            Checks = @('services', 'time')
            Auto = 'None for the connection itself. Checks services and date/time.'
            Manual = @(
                'Restart your PC. This gives Vanguard a fresh startup and can resolve many temporary connection issues.'
                'Check your Windows date, time, and time zone settings. Incorrect settings can cause services and secure connections to fail before the game fully launches.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files. Follow Riot''s guide to uninstall and reinstall the game.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--83'
        }
        @{
            Id = '-81'
            Title = 'VAN -81'
            Description = 'Riot Vanguard is having trouble starting, staying connected, or confirming everything is ready while the game is launching or running.'
            RepairServices = $false
            Checks = @('services', 'time')
            Auto = 'None for the connection itself. Checks services and date/time.'
            Manual = @(
                'Restart your PC. This gives Vanguard a fresh startup and can resolve many temporary connection issues.'
                'Check your Windows date, time, and time zone settings. Incorrect settings can cause services and secure connections to fail before the game fully launches.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files. Follow Riot''s guide to uninstall and reinstall the game.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--81'
        }
        @{
            Id = '-79'
            Title = 'VAN -79'
            Description = 'Riot Vanguard is having trouble starting, staying connected, or confirming everything is ready while the game is launching or running.'
            RepairServices = $false
            Checks = @('services', 'time')
            Auto = 'None for the connection itself. Checks services and date/time.'
            Manual = @(
                'Restart your PC. This gives Vanguard a fresh startup and can resolve many temporary connection issues.'
                'Check your Windows date, time, and time zone settings. Incorrect settings can cause services and secure connections to fail before the game fully launches.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files. Follow Riot''s guide to uninstall and reinstall the game.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--79'
        }
        @{
            Id = '-72'
            Title = 'VAN -72'
            Description = 'Riot Vanguard is having trouble starting, staying connected, or confirming everything is ready while the game is launching or running.'
            RepairServices = $false
            Checks = @('services', 'time')
            Auto = 'None for the connection itself. Checks services and date/time.'
            Manual = @(
                'Restart your PC. This gives Vanguard a fresh startup and can resolve many temporary connection issues.'
                'Check your Windows date, time, and time zone settings. Incorrect settings can cause services and secure connections to fail before the game fully launches.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files. Follow Riot''s guide to uninstall and reinstall the game.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--72'
        }
        @{
            Id = '-1'
            Title = 'VAN -1'
            Description = 'Riot Vanguard was unable to start correctly, or one of its required services is unavailable.'
            RepairServices = $true
            Checks = @('services', 'signatures')
            Auto = 'Repairs services if they are missing: restores vgk from the backup if it does not exist, and sets vgc to demand start.'
            Manual = @(
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van--1'
        }
        @{
            Id = '0'
            Title = 'VAN 0'
            Description = 'Riot Vanguard couldn''t verify that the PC is ready to run the game, or a problem occurred during initialization.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-0'
        }
        @{
            Id = '6'
            Title = 'VAN 6'
            Description = 'Riot Vanguard couldn''t verify that the PC is ready to run the game, or a problem occurred during initialization.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-6'
        }
        @{
            Id = '25'
            Title = 'VAN 25'
            Description = 'Riot Vanguard couldn''t complete one of its startup or system trust checks.'
            RepairServices = $false
            Checks = @('services', 'windows', 'secureboot', 'hvci')
            Auto = 'None. Checks services, Windows, and security settings.'
            Manual = @(
                'Restore Windows security to its normal state using Riot''s guide.'
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-25'
        }
        @{
            Id = '57'
            Title = 'VAN 57'
            Description = 'Riot Vanguard isn''t running or couldn''t start correctly.'
            RepairServices = $true
            Checks = @('services', 'signatures')
            Auto = 'Repairs services if they are missing: restores vgk from the backup if it does not exist, and sets vgc to demand start.'
            Manual = @(
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand. If you change this, restart.'
                'If it was already set to Automatic, restart your PC.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-57'
        }
        @{
            Id = '59'
            Title = 'VAN 59'
            Description = 'Vanguard ran into an unexpected issue while starting or communicating with the Riot Client.'
            RepairServices = $true
            Checks = @('services', 'signatures')
            Auto = 'Existing repair flow: closes Riot and League processes, checks signatures, saves a backup, restores vgk from the backup if it is missing, and sets vgc to demand start.'
            Manual = @(
                'Restart the Riot Client. Fully close it, open it again, and try launching the game.'
                'If it continues, remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'If it continues, reinstall the game.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-59'
        }
        @{
            Id = '68'
            Title = 'VAN 68'
            Description = 'Vanguard lost the connection or session it needs while the game was launching or running.'
            RepairServices = $false
            Checks = @('services', 'time', 'killer')
            Auto = 'None. Checks services, date/time, and Killer Network Service.'
            Manual = @(
                'Restart your PC.'
                'Check your Windows date, time, and time zone settings.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot.'
                'Reinstall your game if the error continues.'
                'Disable Killer Network Service and launch the game again.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-68'
        }
        @{
            Id = '84'
            Title = 'VAN 84'
            Description = 'Riot Vanguard couldn''t verify that the PC is ready to run the game, or a problem occurred during initialization.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-84'
        }
        @{
            Id = '128'
            Title = 'VAN 128'
            Description = 'Riot Vanguard couldn''t complete one of its startup or system trust checks.'
            RepairServices = $false
            Checks = @('services', 'windows', 'crashdump')
            Auto = 'None. Checks services, Windows, and memory dump debugging.'
            Manual = @(
                'Restore Windows security to its normal state using Riot''s guide.'
                'Disable memory dump debugging: press Windows, type sysdm.cpl, then Advanced > Startup and Recovery > Settings. Write debugging information must be (none). Click OK and restart.'
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-128'
        }
        @{
            Id = '133'
            Title = 'VAN 133'
            Description = 'Riot Vanguard couldn''t verify that the PC is ready to run the game, or a problem occurred during initialization.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-133'
        }
        @{
            Id = '135'
            Title = 'VAN 135'
            Description = 'Riot Vanguard couldn''t verify that the PC is ready to run the game, or a problem occurred during initialization.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-135'
        }
        @{
            Id = '138'
            Title = 'VAN 138'
            Description = 'The game or Riot Vanguard is running from a virtual machine or unsupported virtualized environment.'
            RepairServices = $false
            Checks = @('vm')
            Auto = 'None. Reports whether the computer looks like a virtual machine.'
            Manual = @(
                'Use a regular Windows installation. Install and run the game and Riot Vanguard on a standard Windows PC.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot.'
                'Configure the firewall using Riot''s guide if it is blocking the Riot Client from reaching the servers.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-138'
        }
        @{
            Id = '140'
            Title = 'VAN 140'
            Description = 'A startup or connection problem related to VALORANT, the Riot Client, and Riot Vanguard.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Change the compatibility settings of the game shortcut: disable fullscreen optimizations, check Run this program as an administrator, and in high DPI settings override scaling and set it to Application. Repeat for RiotClientServices.exe.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-140'
        }
        @{
            Id = '148'
            Title = 'VAN 148'
            Description = 'Riot Vanguard ran into an unexpected issue while starting or checking the system.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Run the Riot Client as administrator, then launch the game again.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Perform a clean boot.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-148'
        }
        @{
            Id = '152'
            Title = 'VAN 152'
            Description = 'This device is restricted from the game because of a Hardware ID (HWID) ban. It is not a Vanguard installation or connection problem.'
            RepairServices = $false
            Checks = @()
            Auto = 'None. Riot says reinstalling Vanguard, reinstalling the game, changing the connection, or restarting will not remove the restriction.'
            Manual = @(
                'Do not try to remove the restriction by reinstalling Vanguard or the game, changing the connection, or restarting. Riot says those steps will not remove it.'
                'Read Riot''s article about Hardware ID (HWID) bans to learn how they work and when they can be reviewed.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-152'
        }
        @{
            Id = '185'
            Title = 'VAN 185'
            Description = 'A session or connection problem between the game, the Riot Client, and Riot Vanguard.'
            RepairServices = $false
            Checks = @('services')
            Auto = 'None. Checks service state.'
            Manual = @(
                'Check that the PC meets the game''s minimum system requirements.'
                'Disconnect controllers or other unnecessary USB devices and launch the game again.'
                'Restart the Riot Client. Fully close it, open it again, and try launching the game.'
                'If you are signed in to the Riot Client on another PC, sign out there.'
                'Restart your PC.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-185'
        }
        @{
            Id = '193'
            Title = 'VAN 193'
            Description = 'Riot Vanguard had a problem starting or communicating correctly with the Riot Client.'
            RepairServices = $false
            Checks = @('services', 'bootstatus')
            Auto = 'None. Checks services and whether vgkbootstatus.dat exists. Does not delete that file.'
            Manual = @(
                'Close other Riot Client instances and keep only one running.'
                'Restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Restore Windows security to its normal state using Riot''s guide.'
                'If the Vanguard boot status file is corrupted, Riot says deleting vgkbootstatus.dat can let Vanguard recreate it the next time the game starts.'
                'Perform a clean boot.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-193'
        }
        @{
            Id = '1067'
            Title = 'VAN 1067'
            Description = 'Riot Vanguard ran into an unexpected issue while starting or checking the system.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Disconnect controllers or other unnecessary USB devices and launch the game again.'
                'Run the Riot Client as administrator, then launch the game again.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Perform a clean boot.'
                'Scan the PC for malware with Windows Security or another trusted antivirus, remove detected threats, and restart.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'Reinstall your game if the error continues.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-1067'
        }
        @{
            Id = '2266'
            Title = 'VAN 2266'
            Description = 'Riot Vanguard couldn''t verify that the PC is ready to run the game, or a problem occurred during initialization.'
            RepairServices = $false
            Checks = @('services', 'windows')
            Auto = 'None. Checks services and the Windows version.'
            Manual = @(
                'Update Windows. Install all available Windows updates and restart your PC.'
                'Set the Vanguard (vgc) service to start automatically, unless you use Vanguard Pre-Check to let Vanguard run on demand.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'Perform a clean boot. Background apps or services may interfere with Riot Vanguard.'
                'Reinstall your game. This can replace corrupted or missing game files.'
                'Check your connection using Riot''s PC Connection Troubleshooting Guide.'
                'If the error persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/performance/error-van-2266'
        }
        @{
            Id = '9001'
            Title = 'VAN 9001'
            Description = 'Vanguard requires TPM 2.0, but it does not detect that TPM 2.0 is enabled.'
            RepairServices = $false
            Checks = @('tpm')
            Auto = 'None. Checks the TPM.'
            Manual = @(
                'Enable TPM 2.0 using Riot''s guide, then launch the game again.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9001'
        }
        @{
            Id = '9002'
            Title = 'VAN 9002'
            Description = 'Windows Exploit Protection is turned off. Vanguard requires Exploit Protection to be enabled.'
            RepairServices = $false
            Checks = @('exploit')
            Auto = 'None. Reports exploit protection if it can be read.'
            Manual = @(
                'Open Windows Security Exploit Protection.'
                'On System settings, set these to Use default: Control flow guard (CFG), Data Execution Prevention (DEP), Force randomization for images (Mandatory ASLR), Randomize memory allocations (Bottom-up ASLR), High-entropy ASLR, Validate exception chains (SEHOP), and Validate heap integrity. Do not restart yet.'
                'On Program settings, remove entries related to Riot Games, Riot Vanguard, or any Riot title.'
                'Restart the device.'
                'If it persists, contact Player Support.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9002'
        }
        @{
            Id = '9003'
            Title = 'VAN 9003'
            Description = 'Secure Boot is not enabled, and Vanguard requires it.'
            RepairServices = $false
            Checks = @('secureboot')
            Auto = 'None. Checks Secure Boot.'
            Manual = @(
                'Enable Secure Boot using Riot''s instructions.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9003'
        }
        @{
            Id = '9004'
            Title = 'VAN 9004'
            Description = 'Vanguard requires Windows 10 20H1 or newer, but it does not detect that Windows version.'
            RepairServices = $false
            Checks = @('windows')
            Auto = 'None. Reports the Windows version.'
            Manual = @(
                'Install all available Windows updates, restart your PC, and launch the game again.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9004'
        }
        @{
            Id = '9005'
            Title = 'VAN 9005'
            Description = 'Vanguard requires TPM 2.0 and UEFI-compatible firmware to use Virtualization-Based Security (VBS), but it does not detect the required security configuration.'
            RepairServices = $false
            Checks = @('tpm', 'secureboot', 'hvci')
            Auto = 'None. Checks TPM, Secure Boot, and Memory Integrity.'
            Manual = @(
                'Enable TPM 2.0 using Riot''s guide.'
                'Enable Secure Boot using Riot''s guide.'
                'Check Memory Integrity using Riot''s Memory Integrity troubleshooting guide.'
                'After any change, restart your PC and launch the game again.'
                'If TPM 2.0, Secure Boot, and Memory Integrity are configured correctly and the error remains, contact Player Support.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9005'
        }
        @{
            Id = '9006'
            Title = 'VAN 9006'
            Description = 'Vanguard requires Windows 10 20H1 or newer, but it does not detect that Windows version.'
            RepairServices = $false
            Checks = @('windows')
            Auto = 'None. Reports the Windows version.'
            Manual = @(
                'Install all available Windows updates, restart your PC, and launch the game again.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9006'
        }
        @{
            Id = '9051'
            Title = 'VAN 9051'
            Description = 'Vanguard detected an internal error it couldn''t recover from and had to close. The client closes so Vanguard can restart cleanly.'
            RepairServices = $true
            Checks = @('services', 'signatures')
            Auto = 'Repairs services if they are missing: restores vgk from the backup if it does not exist, and sets vgc to demand start.'
            Manual = @(
                'Restart your PC.'
                'If it persists, remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'If it persists, submit a ticket to Player Support and attach your logs.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9051'
        }
        @{
            Id = '9090'
            Title = 'VAN 9090'
            Description = 'Vanguard requires TPM 2.0, but TPM 2.0 couldn''t initialize correctly. It may have been cleared recently or may need to be set up again.'
            RepairServices = $false
            Checks = @('tpm')
            Auto = 'None. Checks the TPM.'
            Manual = @(
                'Enable TPM 2.0 using Riot''s guide, restart your PC, and launch the game again.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9090'
        }
        @{
            Id = '9100'
            Title = 'VAN 9100'
            Description = 'Vanguard detected that the game is running in a virtual machine or unsupported virtualized environment.'
            RepairServices = $false
            Checks = @('vm')
            Auto = 'None. Reports whether the computer looks like a virtual machine.'
            Manual = @(
                'Use a regular Windows installation instead of a virtual machine or unsupported virtualized environment.'
                'Remove and reinstall Vanguard: manually uninstall it, restart your PC, then launch the game again to reinstall Vanguard.'
                'If Windows is a standard installation and the error remains, contact Player Support.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9100'
        }
        @{
            Id = '9101'
            Title = 'VAN 9101'
            Description = 'Vanguard couldn''t fully verify the PC''s current system state. Drivers, connected devices, or background software can interfere with the checks Vanguard needs.'
            RepairServices = $false
            Checks = @('windows', 'oemdrivers')
            Auto = 'None. Checks Windows and the drivers Riot names in related articles.'
            Manual = @(
                'Update graphics, chipset, storage, and other device drivers using the official software from the PC or hardware manufacturer.'
                'Disconnect non-essential USB devices, adapters, controllers, or external hardware, restart, and try launching the game again.'
                'Perform a clean boot.'
                'Make sure the Windows installation has not been modified and that the Windows security features required by Riot Vanguard are enabled. Install any available Windows updates.'
                'If it persists, contact Player Support.'
            )
            Source = 'https://support.riotgames.com/en-us/riot/client/error-van-9101'
        }
    )
}
