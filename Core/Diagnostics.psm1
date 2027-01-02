Import-Module (Join-Path $PSScriptRoot 'Storage.psm1') -ErrorAction Stop

function Add-LighterDoctorFinding {
    param(
        [System.Collections.Generic.List[object]]$List,
        [string]$Severity,
        [string]$Category,
        [string]$Title,
        [string]$Evidence,
        [string]$Recommendation
    )
    $List.Add([pscustomobject]@{
        Severity = $Severity
        Category = $Category
        Title = $Title
        Evidence = $Evidence
        Recommendation = $Recommendation
    }) | Out-Null
}

function Get-LighterDoctor {
    [CmdletBinding()]
    param()

    $now = Get-Date
    $since = $now.AddDays(-7)
    $findings = New-Object System.Collections.Generic.List[object]
    $driverIssues = New-Object System.Collections.Generic.List[object]
    $eventGroups = New-Object System.Collections.Generic.List[object]
    $services = New-Object System.Collections.Generic.List[object]
    $checks = New-Object System.Collections.Generic.List[object]
    $disks = @()

    # Operating system and resource snapshot.
    $os = $null
    $cpuLoad = $null
    $memoryTotalGb = $null
    $memoryFreeGb = $null
    $memoryUsedPercent = $null
    $uptimeHours = $null
    $osName = ''
    $osVersion = ''
    $osBuild = ''
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $osName = [string]$os.Caption
        $osVersion = [string]$os.Version
        $osBuild = [string]$os.BuildNumber
        $memoryTotalKb = [double]$os.TotalVisibleMemorySize
        $memoryFreeKb = [double]$os.FreePhysicalMemory
        if ($memoryTotalKb -gt 0) {
            $memoryTotalGb = [math]::Round($memoryTotalKb / 1MB, 2)
            $memoryFreeGb = [math]::Round($memoryFreeKb / 1MB, 2)
            $memoryUsedPercent = [math]::Round((($memoryTotalKb - $memoryFreeKb) / $memoryTotalKb) * 100, 1)
        }
        $lastBoot = [datetime]$os.LastBootUpTime
        $uptimeHours = [math]::Round(($now - $lastBoot).TotalHours, 1)
    } catch { }

    try {
        $processors = @(Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop)
        if ($processors.Count -gt 0) {
            $cpuLoad = [math]::Round((($processors | Measure-Object -Property LoadPercentage -Average).Average), 1)
        }
    } catch { }

    $volumes = New-Object System.Collections.Generic.List[object]
    try {
        foreach ($volume in @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop)) {
            if ([double]$volume.Size -le 0) { continue }
            $freePercent = [math]::Round(([double]$volume.FreeSpace / [double]$volume.Size) * 100, 1)
            $row = [pscustomobject]@{
                Drive=[string]$volume.DeviceID
                FileSystem=[string]$volume.FileSystem
                SizeGB=[math]::Round(([double]$volume.Size / 1GB), 1)
                FreeGB=[math]::Round(([double]$volume.FreeSpace / 1GB), 1)
                FreePercent=$freePercent
            }
            $volumes.Add($row)
            if ($freePercent -lt 10 -or [double]$row.FreeGB -lt 10) {
                Add-LighterDoctorFinding -List $findings -Severity 'warning' -Category 'Storage' -Title 'Low free space' -Evidence ("{0} has {1} GB free ({2}%)." -f $row.Drive,$row.FreeGB,$row.FreePercent) -Recommendation 'Review large files and applications before storage becomes critically full.'
            }
        }
    } catch { }

    if ($null -ne $memoryUsedPercent) {
        $memorySeverity = if ($memoryUsedPercent -ge 95) { 'warning' } elseif ($memoryUsedPercent -ge 90) { 'info' } else { 'success' }
        $checks.Add([pscustomobject]@{ Name='Memory'; Status=$memorySeverity; Value=("$memoryUsedPercent% used · $memoryFreeGb GB free") })
        if ($memoryUsedPercent -ge 95) {
            Add-LighterDoctorFinding -List $findings -Severity 'warning' -Category 'Performance' -Title 'High memory usage' -Evidence ("Physical memory usage is {0}%." -f $memoryUsedPercent) -Recommendation 'Check applications using the most memory and repeat the check when the system is under normal load.'
        }
    }
    if ($null -ne $cpuLoad) {
        $checks.Add([pscustomobject]@{ Name='CPU'; Status=$(if ($cpuLoad -ge 95) { 'info' } else { 'success' }); Value=("$cpuLoad% load at scan time") })
    }
    if ($osName) {
        $checks.Add([pscustomobject]@{ Name='Windows'; Status='success'; Value=("$osName · $osVersion · build $osBuild") })
    }

    # Plug and Play devices with Configuration Manager errors.
    $codeText = @{
        1='Device is not configured correctly'
        2='Windows cannot load the device driver'
        3='Driver may be corrupted or system resources may be low'
        10='Device cannot start'
        12='Insufficient system resources'
        14='Device requires a restart'
        18='Driver should be reinstalled'
        19='Registry configuration may be damaged'
        24='Device is not present or is not working correctly'
        28='Driver is not installed'
        31='Windows cannot load the required driver'
        32='A required driver service is disabled'
        37='Driver initialization failed'
        39='Driver may be missing or corrupted'
        40='Driver service entry is invalid'
        48='Driver is blocked by Windows'
        52='Windows cannot verify the driver signature'
        56='Windows is still configuring the device'
    }
    try {
        $devices = @(Get-CimInstance -ClassName Win32_PnPEntity -ErrorAction Stop)
        foreach ($device in $devices) {
            $code = [int]$device.ConfigManagerErrorCode
            if ($code -eq 0 -or $code -eq 22) { continue }
            $description = if ($codeText.ContainsKey($code)) { $codeText[$code] } else { 'Device Manager reported a configuration error' }
            $entry = [pscustomobject]@{
                Name=[string]$device.Name
                Manufacturer=[string]$device.Manufacturer
                Class=[string]$device.PNPClass
                InstanceId=[string]$device.PNPDeviceID
                ErrorCode=$code
                Description=$description
                Status=[string]$device.Status
            }
            $driverIssues.Add($entry)
            $severity = if ($code -in @(10,12,28,31,37,39,52)) { 'warning' } else { 'info' }
            Add-LighterDoctorFinding -List $findings -Severity $severity -Category 'Drivers' -Title 'Device or driver issue' -Evidence ("{0} · code {1}: {2}" -f $entry.Name,$code,$description) -Recommendation 'Open Device Manager, inspect the affected device and use the hardware manufacturer-provided signed driver if an update or reinstall is needed.'
            if ($driverIssues.Count -ge 40) { break }
        }
    } catch {
        $checks.Add([pscustomobject]@{ Name='Device enumeration'; Status='info'; Value='PnP device inventory was unavailable.' })
    }

    # Recent event records: counts and the latest concise message are included.
    $eventSpecs = @(
        @{ LogName='System'; Ids=@(7,11,51,55,98,129,153,157); Category='Storage'; Title='Storage or file-system event' },
        @{ LogName='System'; Ids=@(17,18,19,20,46,47); Category='Hardware'; Title='WHEA hardware event' },
        @{ LogName='System'; Ids=@(41,6008); Category='Power'; Title='Unexpected shutdown' },
        @{ LogName='System'; Ids=@(7000,7001,7009,7011,7023,7031,7034); Category='Services'; Title='Windows service event' },
        @{ LogName='Application'; Ids=@(1000,1001,1026); Category='Applications'; Title='Application crash or hang' },
        @{ LogName='System'; Ids=@(20,25,31,34); Category='Windows Update'; Title='Windows Update event' }
    )

    foreach ($spec in $eventSpecs) {
        try {
            $events = @(Get-WinEvent -FilterHashtable @{
                LogName=$spec.LogName
                Id=$spec.Ids
                StartTime=$since
            } -MaxEvents 120 -ErrorAction Stop)

            $groups = @($events | Group-Object Id, ProviderName | Select-Object -First 12)
            foreach ($group in $groups) {
                $first = $group.Group | Sort-Object TimeCreated -Descending | Select-Object -First 1
                $eventId = [int]$first.Id
                $severity = 'info'
                if ($eventId -eq 18) { $severity='critical' }
                elseif ($eventId -in @(7,11,51,55,98,129,153,7000,7001,7009,7011,7023,7031,7034,1000,1026,20,31,34)) { $severity='warning' }
                elseif ($eventId -in @(17,19,20,41,6008)) { $severity='info' }

                $message = ''
                try { $message = [regex]::Replace([string]$first.Message,'\s+',' ').Trim() } catch { }
                if ($message.Length -gt 420) { $message = $message.Substring(0,420) + '…' }

                $eventRow = [pscustomobject]@{
                    LogName=[string]$first.LogName
                    Category=[string]$spec.Category
                    Provider=[string]$first.ProviderName
                    Id=$eventId
                    Count=[int]$group.Count
                    LastSeen=$first.TimeCreated.ToString('o')
                    Severity=$severity
                    Message=$message
                }
                $eventGroups.Add($eventRow)
                $evidence = "{0} · Event ID {1} · {2} record(s) in 7 days · {3}" -f $eventRow.Provider,$eventId,$group.Count,$first.TimeCreated.ToString('g')
                if ($message) { $evidence += " · " + $message }
                $recommendation = 'Review the event details and check whether the issue repeats. A single event does not always indicate a current fault.'
                if ($spec.Category -eq 'Storage') { $recommendation = 'Back up important files and check drive connections and the manufacturer drive-health utility if these events repeat.' }
                elseif ($spec.Category -eq 'Hardware') { $recommendation = 'Check system stability, temperatures and hardware/driver updates; repeated WHEA events deserve attention.' }
                elseif ($spec.Category -eq 'Power') { $recommendation = 'Review power, thermal and system stability around the recorded time.' }
                elseif ($spec.Category -eq 'Applications') { $recommendation = 'Update or repair the affected application; check its vendor support notes if crashes repeat.' }
                elseif ($spec.Category -eq 'Windows Update') { $recommendation = 'Review Windows Update history and the associated error details before retrying the update.' }
                Add-LighterDoctorFinding -List $findings -Severity $severity -Category $spec.Category -Title $spec.Title -Evidence $evidence -Recommendation $recommendation
            }
        } catch {
            # Empty or inaccessible event logs do not stop the rest of the scan.
        }
    }

    # Disk reliability counters are optional and depend on controller/driver support.
    try { $disks = @(Get-LighterDiskHealth) } catch { $disks = @() }
    foreach ($disk in $disks) {
        $issues = New-Object System.Collections.Generic.List[string]
        if ($disk.HealthStatus -match 'Unhealthy') { $issues.Add("Health status: $($disk.HealthStatus)") }
        elseif ($disk.HealthStatus -match 'Warning') { $issues.Add("Health status: $($disk.HealthStatus)") }
        if ($null -ne $disk.TemperatureC -and [double]$disk.TemperatureC -ge 70) { $issues.Add("Temperature: $($disk.TemperatureC) C") }
        if ($null -ne $disk.WearPercent -and [double]$disk.WearPercent -ge 90) { $issues.Add("Wear: $($disk.WearPercent)%") }
        $uncorrected = $false
        if ($null -ne $disk.ReadErrorsUncorrected -and [double]$disk.ReadErrorsUncorrected -gt 0) { $uncorrected=$true; $issues.Add('Uncorrected read errors reported') }
        if ($null -ne $disk.WriteErrorsUncorrected -and [double]$disk.WriteErrorsUncorrected -gt 0) { $uncorrected=$true; $issues.Add('Uncorrected write errors reported') }
        if ($issues.Count -gt 0) {
            $severity = if ($disk.HealthStatus -match 'Unhealthy' -or $uncorrected) { 'critical' } else { 'warning' }
            Add-LighterDoctorFinding -List $findings -Severity $severity -Category 'Storage' -Title 'Disk health data needs review' -Evidence ("{0} · {1}" -f $disk.FriendlyName,($issues -join ', ')) -Recommendation 'Back up important files and run the drive manufacturer health check. Reliability counters may be unavailable on some storage controllers.'
        }
    }

    # Windows Firewall active profile state.
    $firewallProfiles = @()
    $activeCategories = @()
    try { $activeCategories = @(Get-NetConnectionProfile -ErrorAction Stop | ForEach-Object { [string]$_.NetworkCategory } | Select-Object -Unique) } catch { }
    try {
        $firewallProfiles = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop | ForEach-Object {
            [pscustomobject]@{ Name=[string]$_.Name; Enabled=[bool]$_.Enabled; DefaultInboundAction=[string]$_.DefaultInboundAction; DefaultOutboundAction=[string]$_.DefaultOutboundAction }
        })
        foreach ($profile in $firewallProfiles) {
            $isActive = $activeCategories -contains $profile.Name
            $checks.Add([pscustomobject]@{ Name=("Firewall · "+$profile.Name); Status=$(if ($profile.Enabled) { 'success' } elseif ($isActive) { 'warning' } else { 'info' }); Value=$(if ($profile.Enabled) { 'Enabled' } else { 'Disabled' }) })
            if (-not $profile.Enabled -and $isActive) {
                Add-LighterDoctorFinding -List $findings -Severity 'warning' -Category 'Security' -Title 'Windows Firewall is disabled for an active profile' -Evidence ("The {0} profile is active and its firewall is disabled." -f $profile.Name) -Recommendation 'Review the firewall state in Windows Security unless another managed firewall is intentionally protecting this PC.'
            }
        }
    } catch {
        $checks.Add([pscustomobject]@{ Name='Firewall'; Status='info'; Value='Firewall profile status could not be read.' })
    }

    # Microsoft Defender may be passive or unavailable when another antivirus is installed.
    $defender = [pscustomobject]@{
        Available=$false; AntivirusEnabled=$null; RealTimeProtectionEnabled=$null
        AMServiceEnabled=$null; AntivirusSignatureLastUpdated=$null; QuickScanAge=$null
        Detail='Microsoft Defender status is unavailable or access was denied.'
    }
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        $defender = [pscustomobject]@{
            Available=$true
            AntivirusEnabled=[bool]$mp.AntivirusEnabled
            RealTimeProtectionEnabled=[bool]$mp.RealTimeProtectionEnabled
            AMServiceEnabled=[bool]$mp.AMServiceEnabled
            AntivirusSignatureLastUpdated=$(if ($mp.AntivirusSignatureLastUpdated) { ([datetime]$mp.AntivirusSignatureLastUpdated).ToString('o') } else { '' })
            QuickScanAge=$mp.QuickScanAge
            Detail='Microsoft Defender status was read successfully.'
        }
        if ($mp.AntivirusEnabled -and -not $mp.RealTimeProtectionEnabled) {
            Add-LighterDoctorFinding -List $findings -Severity 'warning' -Category 'Security' -Title 'Defender real-time protection is off' -Evidence 'Microsoft Defender reports Antivirus enabled but real-time protection disabled.' -Recommendation 'Open Windows Security and confirm whether this is intentional or managed by another security product.'
        } elseif (-not $mp.AntivirusEnabled) {
            Add-LighterDoctorFinding -List $findings -Severity 'info' -Category 'Security' -Title 'Microsoft Defender antivirus is not active' -Evidence 'Defender reports its antivirus component is disabled or in passive mode.' -Recommendation 'Check whether another antivirus/security product is installed and actively protecting the PC.'
        }
        if ($mp.AntivirusSignatureLastUpdated -and ((Get-Date)-[datetime]$mp.AntivirusSignatureLastUpdated).TotalDays -gt 14 -and $mp.AntivirusEnabled) {
            Add-LighterDoctorFinding -List $findings -Severity 'warning' -Category 'Security' -Title 'Defender signatures may be outdated' -Evidence ("Last signature update: {0}" -f $mp.AntivirusSignatureLastUpdated) -Recommendation 'Check protection updates in Windows Security.'
        }
    } catch {
        $defender.Detail=$_.Exception.Message
    }
    $checks.Add([pscustomobject]@{ Name='Microsoft Defender'; Status=$(if (-not $defender.Available) { 'info' } elseif ($defender.AntivirusEnabled -and $defender.RealTimeProtectionEnabled) { 'success' } else { 'warning' }); Value=$(if ($defender.Available) { "AV: $($defender.AntivirusEnabled) · real-time: $($defender.RealTimeProtectionEnabled)" } else { 'Status unavailable' }) })

    # Core services: distinguish essential network/firewall services from optional update services.
    $serviceSpecs = @(
        @{ Name='BFE'; Required=$true; Purpose='Base Filtering Engine' },
        @{ Name='MpsSvc'; Required=$true; Purpose='Windows Defender Firewall' },
        @{ Name='Dnscache'; Required=$false; Purpose='DNS Client' },
        @{ Name='NlaSvc'; Required=$false; Purpose='Network Location Awareness' },
        @{ Name='Dhcp'; Required=$false; Purpose='DHCP Client' },
        @{ Name='BITS'; Required=$false; Purpose='Background Intelligent Transfer Service' },
        @{ Name='wuauserv'; Required=$false; Purpose='Windows Update' }
    )
    foreach ($spec in $serviceSpecs) {
        try {
            $service = Get-Service -Name $spec.Name -ErrorAction Stop
            $statusText = [string]$service.Status
            $services.Add([pscustomobject]@{ Name=$spec.Name; Purpose=$spec.Purpose; Status=$statusText; Required=$spec.Required })
            $checkStatus = if ($statusText -eq 'Running') { 'success' } elseif ($spec.Required) { 'warning' } else { 'info' }
            $checks.Add([pscustomobject]@{ Name=$spec.Purpose; Status=$checkStatus; Value=$statusText })
            if ($spec.Required -and $statusText -ne 'Running') {
                Add-LighterDoctorFinding -List $findings -Severity 'warning' -Category 'Services' -Title 'Core Windows service is not running' -Evidence ("{0} ({1}) is {2}." -f $spec.Name,$spec.Purpose,$statusText) -Recommendation 'Check whether the service was intentionally disabled by device policy or security software before changing its startup configuration.'
            }
        } catch {
            $services.Add([pscustomobject]@{ Name=$spec.Name; Purpose=$spec.Purpose; Status='Unavailable'; Required=$spec.Required })
        }
    }

    # TPM and Secure Boot are informational because support depends on firmware and hardware.
    $tpm = [pscustomobject]@{ Present=$null; Ready=$null; Enabled=$null; Activated=$null }
    try {
        $tpmState = Get-Tpm -ErrorAction Stop
        $tpm = [pscustomobject]@{ Present=[bool]$tpmState.TpmPresent; Ready=[bool]$tpmState.TpmReady; Enabled=[bool]$tpmState.TpmEnabled; Activated=[bool]$tpmState.TpmActivated }
    } catch { }
    $secureBoot = $null
    try { $secureBoot = [bool](Confirm-SecureBootUEFI -ErrorAction Stop) } catch { }
    $checks.Add([pscustomobject]@{ Name='TPM'; Status=$(if ($tpm.Present -eq $true -and $tpm.Ready -eq $true) { 'success' } else { 'info' }); Value=$(if ($tpm.Present -eq $true) { "Present · ready: $($tpm.Ready)" } else { 'Not present or not exposed by firmware' }) })
    $checks.Add([pscustomobject]@{ Name='Secure Boot'; Status=$(if ($secureBoot -eq $true) { 'success' } elseif ($secureBoot -eq $false) { 'info' } else { 'info' }); Value=$(if ($null -eq $secureBoot) { 'Not supported or could not be queried' } else { [string]$secureBoot }) })

    if ($eventGroups.Count -eq 0) {
        $checks.Add([pscustomobject]@{ Name='Event logs'; Status='success'; Value='No matching events were found in the selected logs during the last 7 days.' })
    } else {
        $checks.Add([pscustomobject]@{ Name='Event logs'; Status='info'; Value=("$($eventGroups.Count) event groups found in the last 7 days.") })
    }

    if ($findings.Count -eq 0) {
        Add-LighterDoctorFinding -List $findings -Severity 'success' -Category 'General' -Title 'No notable findings' -Evidence 'No issue requiring attention was found in the checks that were available during this scan.' -Recommendation 'This read-only scan does not replace hardware-specific tests or a full Windows integrity check.'
    }

    $summary = [pscustomobject]@{
        Critical=@($findings | Where-Object Severity -eq 'critical').Count
        Warning=@($findings | Where-Object Severity -eq 'warning').Count
        Info=@($findings | Where-Object Severity -eq 'info').Count
        Success=@($findings | Where-Object Severity -eq 'success').Count
        Drivers=$driverIssues.Count
        EventGroups=$eventGroups.Count
        Disks=@($disks).Count
    }

    [pscustomobject]@{
        ScannedAt=$now.ToString('o')
        LookbackDays=7
        IsReadOnly=$true
        Note='Doctor yalnızca mevcut durum ve kayıtları okur; hiçbir şeyi onarmaz veya değiştirmez. Bazı üreticiye özgü disk sayaçları sürücü tarafından sunulmayabilir.|Doctor only reads current state and logs; it does not repair or change anything. Some vendor-specific disk counters may not be exposed by the driver.|Doctor только читает состояние и журналы; ничего не исправляет и не изменяет. Некоторые счётчики дисков могут быть недоступны из-за драйвера.'
        Summary=$summary
        System=[pscustomobject]@{
            Windows=$osName; Version=$osVersion; Build=$osBuild
            CpuLoadPercent=$cpuLoad; MemoryTotalGB=$memoryTotalGb
            MemoryFreeGB=$memoryFreeGb; MemoryUsedPercent=$memoryUsedPercent
            UptimeHours=$uptimeHours; Volumes=$volumes.ToArray()
        }
        Checks=$checks.ToArray()
        Findings=$findings.ToArray()
        DriverIssues=$driverIssues.ToArray()
        EventGroups=$eventGroups.ToArray()
        Services=$services.ToArray()
        Disks=$disks
        FirewallProfiles=$firewallProfiles
        Defender=$defender
        Tpm=$tpm
        SecureBoot=$secureBoot
    }
}

Export-ModuleMember -Function Get-LighterDoctor
