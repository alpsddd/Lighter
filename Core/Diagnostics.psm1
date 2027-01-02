Import-Module (Join-Path $PSScriptRoot "Storage.psm1") -ErrorAction Stop

function Get-LighterDoctor {
    [CmdletBinding()]
    param()

    $findings = New-Object System.Collections.Generic.List[object]
    $now = Get-Date
    $since = $now.AddDays(-3)

    # Ignore PnP error code 22 because it means the device was intentionally disabled.
    try {
        $devices = @(Get-CimInstance -ClassName Win32_PnPEntity -ErrorAction Stop)
        foreach ($device in $devices) {
            $code = [int]$device.ConfigManagerErrorCode
            if ($code -eq 0 -or $code -eq 22) { continue }
            $findings.Add([pscustomobject]@{
                Severity = "warning"
                Category = "Drivers"
                Title = "Device or driver issue"
                Evidence = "$($device.Name) - configuration code $code"
                Recommendation = "Check the device status in Device Manager and review the manufacturer's driver."
            })
            if ($findings.Count -ge 8) { break }
        }
    }
    catch {
        # Continue with the remaining checks if PnP enumeration is unavailable.
    }

    $eventSpecs = @(
        @{ LogName = "System"; Ids = @(7, 11, 51, 153, 157); Category = "Storage"; Severity = "warning"; Title = "Storage event"; Recommendation = "Check the drive connection and the manufacturer's health utility." },
        @{ LogName = "System"; Ids = @(41, 6008); Category = "Power"; Severity = "info"; Title = "Unexpected shutdown record"; Recommendation = "Review power and system conditions around the recorded time." },
        @{ LogName = "Application"; Ids = @(1000, 1001); Category = "Applications"; Severity = "info"; Title = "Application crash record"; Recommendation = "Review the affected application and its drivers if the events repeat." }
    )

    foreach ($spec in $eventSpecs) {
        try {
            $events = @(Get-WinEvent -FilterHashtable @{
                LogName = $spec.LogName
                Id = $spec.Ids
                StartTime = $since
            } -MaxEvents 40 -ErrorAction Stop)

            $groups = @($events | Group-Object Id, ProviderName | Select-Object -First 6)
            foreach ($group in $groups) {
                $first = $group.Group | Select-Object -First 1
                $evidence = "{0} - Event ID {1} - {2} record(s) in the last 3 days" -f $first.ProviderName, $first.Id, $group.Count
                $findings.Add([pscustomobject]@{
                    Severity = $spec.Severity
                    Category = $spec.Category
                    Title = $spec.Title
                    Evidence = $evidence
                    Recommendation = $spec.Recommendation
                })
            }
        }
        catch {
            # Some event logs can be unavailable or empty.
        }
    }

    foreach ($disk in @(Get-LighterDiskHealth)) {
        $diskIssues = New-Object System.Collections.Generic.List[string]

        if ($disk.HealthStatus -match "Unhealthy|Warning") {
            $diskIssues.Add("Health status: $($disk.HealthStatus)")
        }
        if ($null -ne $disk.TemperatureC -and [double]$disk.TemperatureC -ge 70) {
            $diskIssues.Add("Temperature: $($disk.TemperatureC) C")
        }
        if ($null -ne $disk.WearPercent -and [double]$disk.WearPercent -ge 90) {
            $diskIssues.Add("Wear: $($disk.WearPercent)%")
        }

        $hasUncorrectedErrors = $false
        if ($null -ne $disk.ReadErrorsUncorrected -and [double]$disk.ReadErrorsUncorrected -gt 0) {
            $hasUncorrectedErrors = $true
        }
        if ($null -ne $disk.WriteErrorsUncorrected -and [double]$disk.WriteErrorsUncorrected -gt 0) {
            $hasUncorrectedErrors = $true
        }
        if ($hasUncorrectedErrors) {
            $diskIssues.Add("Uncorrected read/write errors were reported")
        }

        if ($diskIssues.Count -gt 0) {
            $severity = "warning"
            if ($disk.HealthStatus -match "Unhealthy" -or $hasUncorrectedErrors) {
                $severity = "critical"
            }

            $evidence = "{0} - {1}" -f $disk.FriendlyName, ($diskIssues -join ", ")
            $findings.Add([pscustomobject]@{
                Severity = $severity
                Category = "Storage"
                Title = "Disk health data needs review"
                Evidence = $evidence
                Recommendation = "Back up important files and run the drive manufacturer's health check."
            })
        }
    }

    if ($findings.Count -eq 0) {
        $findings.Add([pscustomobject]@{
            Severity = "success"
            Category = "General"
            Title = "No notable findings"
            Evidence = "No issue requiring attention was found in the checked device states, selected event records, or available disk counters."
            Recommendation = "This scan does not rule out every hardware or Windows issue. Run focused tests if a problem persists."
        })
    }

    $scanTime = $now.ToString("o")
    return [pscustomobject]@{
        ScannedAt = $scanTime
        LookbackHours = 72
        Findings = $findings.ToArray()
        IsReadOnly = $true
    }
}

Export-ModuleMember -Function Get-LighterDoctor
