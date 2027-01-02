Import-Module (Join-Path $PSScriptRoot 'Storage.psm1') -ErrorAction Stop

function New-LighterFinding {
    param(
        [string]$Severity,
        [string]$Category,
        [string]$Title,
        [string]$Evidence,
        [string]$Recommendation
    )

    return [pscustomobject]@{
        Severity = $Severity
        Category = $Category
        Title = $Title
        Evidence = $Evidence
        Recommendation = $Recommendation
    }
}

function Get-LighterDoctor {
    [CmdletBinding()]
    param()

    $findings = New-Object System.Collections.Generic.List[object]
    $now = Get-Date
    $since = $now.AddDays(-3)

    # Disabled devices (PnP code 22) are intentional and are not reported as faults.
    try {
        $devices = @(Get-CimInstance -ClassName Win32_PnPEntity -ErrorAction Stop)
        $deviceIssues = @($devices | Where-Object {
            $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -notin @(0, 22)
        } | Select-Object -First 8)

        foreach ($device in $deviceIssues) {
            $finding = New-LighterFinding -Severity 'warning' -Category 'Drivers' -Title 'Aygıt veya sürücü sorunu|Device or driver issue|Проблема устройства или драйвера' -Evidence ("{0} - configuration code {1}" -f $device.Name, $device.ConfigManagerErrorCode) -Recommendation 'Aygıt Yöneticisi’nde aygıt durumunu ve üreticinin sürücüsünü kontrol et.|Check Device Manager and the manufacturer driver.|Проверьте диспетчер устройств и драйвер производителя.'
            [void]$findings.Add($finding)
        }
    }
    catch {
        # Read-only diagnostics continue if device enumeration is unavailable.
    }

    $eventSpecs = @(
        @{
            LogName = 'System'
            Ids = @(7, 11, 51, 153, 157)
            Category = 'Storage'
            Severity = 'warning'
            Title = 'Depolama olayı|Storage event|Событие хранилища'
            Recommendation = 'Disk bağlantısını ve üreticinin sağlık aracını kontrol et.|Check the drive connection and manufacturer health utility.|Проверьте подключение диска и утилиту производителя.'
        },
        @{
            LogName = 'System'
            Ids = @(41, 6008)
            Category = 'Power'
            Severity = 'info'
            Title = 'Beklenmeyen kapanma kaydı|Unexpected shutdown record|Запись о неожиданном выключении'
            Recommendation = 'Olay zamanındaki güç ve sistem durumunu incele.|Review power and system conditions around this time.|Проверьте питание и состояние системы в это время.'
        },
        @{
            LogName = 'Application'
            Ids = @(1000, 1001)
            Category = 'Applications'
            Severity = 'info'
            Title = 'Uygulama çökmesi kaydı|Application crash record|Запись о сбое приложения'
            Recommendation = 'Tekrarlayan kayıtlar varsa ilgili uygulamayı ve sürücülerini kontrol et.|Review the affected application and its drivers if repeated.|При повторении проверьте приложение и драйверы.'
        }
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
                $evidence = "{0} - Event ID {1} - {2} record(s) in 3 days" -f $first.ProviderName, $first.Id, $group.Count
                $finding = New-LighterFinding -Severity $spec.Severity -Category $spec.Category -Title $spec.Title -Evidence $evidence -Recommendation $spec.Recommendation
                [void]$findings.Add($finding)
            }
        }
        catch {
            # Some Windows event logs may be unavailable or empty.
        }
    }

    foreach ($disk in @(Get-LighterDiskHealth)) {
        $diskIssues = New-Object System.Collections.Generic.List[string]

        if ($disk.HealthStatus -match 'Unhealthy|Warning') {
            [void]$diskIssues.Add("Health status: $($disk.HealthStatus)")
        }
        if ($null -ne $disk.TemperatureC -and [double]$disk.TemperatureC -ge 70) {
            [void]$diskIssues.Add("Temperature: $($disk.TemperatureC) C")
        }
        if ($null -ne $disk.WearPercent -and [double]$disk.WearPercent -ge 90) {
            [void]$diskIssues.Add("Wear: $($disk.WearPercent)%")
        }

        $hasUncorrectedErrors = $false
        if ($null -ne $disk.ReadErrorsUncorrected -and [double]$disk.ReadErrorsUncorrected -gt 0) {
            $hasUncorrectedErrors = $true
        }
        if ($null -ne $disk.WriteErrorsUncorrected -and [double]$disk.WriteErrorsUncorrected -gt 0) {
            $hasUncorrectedErrors = $true
        }
        if ($hasUncorrectedErrors) {
            [void]$diskIssues.Add('Uncorrected read/write errors were reported')
        }

        if ($diskIssues.Count -gt 0) {
            $severity = 'warning'
            if ($disk.HealthStatus -match 'Unhealthy' -or $hasUncorrectedErrors) {
                $severity = 'critical'
            }

            $evidence = "{0} - {1}" -f $disk.FriendlyName, ($diskIssues -join ', ')
            $finding = New-LighterFinding -Severity $severity -Category 'Storage' -Title 'Disk sağlık verisi incelenmeli|Disk health data needs review|Требуется проверка состояния диска' -Evidence $evidence -Recommendation 'Önemli dosyalarını yedekle ve üretici aracında sağlık kontrolü yap.|Back up important files and run the manufacturer health check.|Сделайте резервную копию и проверьте диск утилитой производителя.'
            [void]$findings.Add($finding)
        }
    }

    if ($findings.Count -eq 0) {
        $finding = New-LighterFinding -Severity 'success' -Category 'General' -Title 'Belirgin bir bulgu yok|No notable findings|Заметных проблем не найдено' -Evidence 'İncelenen aygıt durumlarında, son 3 günlük seçili olay kayıtlarında ve erişilebilen disk sayaçlarında dikkat gerektiren bulgu görülmedi.|No issue requiring attention was found in checked device states, selected event records and available drive counters.|В проверенных состояниях устройств, событиях и доступных счётчиках дисков проблем не найдено.' -Recommendation 'Bu tarama tüm donanım ve Windows sorunlarını dışlamaz.|This scan does not rule out every hardware or Windows issue.|Эта проверка не исключает все проблемы оборудования или Windows.'
        [void]$findings.Add($finding)
    }

    return [pscustomobject]@{
        ScannedAt = $now.ToString('o')
        LookbackHours = 72
        Findings = @($findings)
        IsReadOnly = $true
    }
}

Export-ModuleMember -Function Get-LighterDoctor
