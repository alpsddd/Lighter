Import-Module (Join-Path $PSScriptRoot 'Storage.psm1') -ErrorAction Stop

function New-LighterFinding {
  param([string]$Severity,[string]$Category,[string]$Title,[string]$Evidence,[string]$Recommendation)
  [pscustomobject]@{ Severity=$Severity; Category=$Category; Title=$Title; Evidence=$Evidence; Recommendation=$Recommendation }
}

function Get-LighterDoctor {
  [CmdletBinding()]
  param()
  $findings = New-Object System.Collections.Generic.List[object]
  $now = Get-Date
  $since = $now.AddDays(-3)

  try {
    $issues = @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -notin @(0, 22) } | Select-Object -First 8)
    foreach ($device in $issues) {
      $findings.Add((New-LighterFinding 'warning' 'Drivers' 'Aygıt veya sürücü sorunu|Device or driver issue|Проблема устройства или драйвера' ("{0} · yapılandırma kodu {1}" -f $device.Name,$device.ConfigManagerErrorCode) 'Aygıt Yöneticisi’nde aygıt durumunu ve üreticinin sürücüsünü kontrol et.|Check Device Manager and the manufacturer driver.|Проверьте диспетчер устройств и драйвер производителя.'))
    }
  } catch { }

  $specs = @(
    @{ Log='System'; Ids=@(7,11,51,153,157); Category='Storage'; Severity='warning'; Title='Depolama olayı|Storage event|Событие хранилища'; Recommendation='Disk bağlantısını ve üreticinin sağlık aracını kontrol et.|Check the drive connection and manufacturer health utility.|Проверьте подключение диска и утилиту производителя.' },
    @{ Log='System'; Ids=@(41,6008); Category='Power'; Severity='info'; Title='Beklenmeyen kapanma kaydı|Unexpected shutdown record|Запись о неожиданном выключении'; Recommendation='Olay zamanındaki güç ve sistem durumunu incele.|Review power and system conditions around this time.|Проверьте питание и состояние системы в это время.' },
    @{ Log='Application'; Ids=@(1000,1001); Category='Applications'; Severity='info'; Title='Uygulama çökmesi kaydı|Application crash record|Запись о сбое приложения'; Recommendation='Tekrarlayan kayıtlar varsa ilgili uygulamayı ve sürücülerini kontrol et.|Review the affected application and its drivers if repeated.|При повторении проверьте приложение и драйверы.' }
  )
  foreach ($spec in $specs) {
    try {
      $events = @(Get-WinEvent -FilterHashtable @{LogName=$spec.Log;Id=$spec.Ids;StartTime=$since} -MaxEvents 40 -ErrorAction Stop)
      foreach ($group in @($events | Group-Object Id,ProviderName | Select-Object -First 6)) {
        $first = $group.Group | Select-Object -First 1
        $evidence = "{0} · Event ID {1} · son 3 günde {2} kayıt" -f $first.ProviderName,$first.Id,$group.Count
        $findings.Add((New-LighterFinding $spec.Severity $spec.Category $spec.Title $evidence $spec.Recommendation))
      }
    } catch { }
  }

  foreach ($disk in @(Get-LighterDiskHealth)) {
    $issues = @()
    if ($disk.HealthStatus -match 'Unhealthy|Warning') { $issues += "HealthStatus: $($disk.HealthStatus)" }
    if ($null -ne $disk.TemperatureC -and [double]$disk.TemperatureC -ge 70) { $issues += "Sıcaklık: $($disk.TemperatureC) °C" }
    if ($null -ne $disk.WearPercent -and [double]$disk.WearPercent -ge 90) { $issues += "Aşınma: $($disk.WearPercent)%" }
    if (($null -ne $disk.ReadErrorsUncorrected -and [double]$disk.ReadErrorsUncorrected -gt 0) -or ($null -ne $disk.WriteErrorsUncorrected -and [double]$disk.WriteErrorsUncorrected -gt 0)) { $issues += 'Düzeltilemeyen okuma/yazma hatası bildirildi' }
    if ($issues.Count -gt 0) {
      $severity = if ($disk.HealthStatus -match 'Unhealthy' -or (($null -ne $disk.ReadErrorsUncorrected -and [double]$disk.ReadErrorsUncorrected -gt 0) -or ($null -ne $disk.WriteErrorsUncorrected -and [double]$disk.WriteErrorsUncorrected -gt 0))) { 'critical' } else { 'warning' }
      $evidence = "{0} · {1}" -f $disk.FriendlyName,($issues -join '; ')
      $findings.Add((New-LighterFinding $severity 'Storage' 'Disk sağlık verisi incelenmeli|Disk health data needs review|Требуется проверка состояния диска' $evidence 'Önemli dosyalarını yedekle ve üretici aracında sağlık kontrolü yap.|Back up important files and run the manufacturer health check.|Сделайте резервную копию и проверьте диск утилитой производителя.'))
    }
  }

  if ($findings.Count -eq 0) {
    $findings.Add((New-LighterFinding 'success' 'General' 'Belirgin bir bulgu yok|No notable findings|Заметных проблем не найдено' 'İncelenen aygıt durumlarında, son 3 günlük seçili olay kayıtlarında ve erişilebilen disk sayaçlarında dikkat gerektiren bulgu görülmedi.|No issue requiring attention was found in the checked device states, selected event records and available drive counters.|В проверенных состояниях устройств, событиях и доступных счётчиках дисков проблем не найдено.' 'Bu tarama tüm donanım ve Windows sorunlarını dışlamaz.|This scan does not rule out every hardware or Windows issue.|Эта проверка не исключает все проблемы оборудования или Windows.'))
  }

  [pscustomobject]@{ ScannedAt=$now.ToString('o'); LookbackHours=72; Findings=@($findings); IsReadOnly=$true }
}

Export-ModuleMember -Function Get-LighterDoctor
