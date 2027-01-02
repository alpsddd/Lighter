Import-Module (Join-Path $PSScriptRoot 'Storage.psm1') -ErrorAction Stop
Import-Module (Join-Path $PSScriptRoot 'Diagnostics.psm1') -ErrorAction Stop

function Card($title, $rows) { @{ title = $title; rows = @($rows | ForEach-Object { , @($_.k, $_.v) }) } }
function Row($k, $v) { @{ k = $k; v = "$v" } }

function Get-LighterSystemAnalysis([object[]]$StartupItems = @()) {
  $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem; $cpu = @(Get-CimInstance Win32_Processor)[0]
  $mb = Get-CimInstance Win32_BaseBoard; $bios = Get-CimInstance Win32_BIOS; $gpus = @(Get-CimInstance Win32_VideoController); $mem = @(Get-CimInstance Win32_PhysicalMemory)
  $vol = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  $diskHealth = @(Get-LighterDiskHealth)
  $disks = foreach ($d in $diskHealth) {
    Row "$($d.FriendlyName) · $($d.HealthStatus) · $($d.SizeGB) GB" $d.OperationalStatus
    Row 'Sıcaklık|Temperature|Температура' $(if ($null -ne $d.TemperatureC) { "$($d.TemperatureC) °C" } else { 'Veri sunulmuyor|Not reported|Нет данных' })
    Row 'Aşınma|Wear|Износ' $(if ($null -ne $d.WearPercent) { "$($d.WearPercent)%" } else { 'Veri sunulmuyor|Not reported|Нет данных' })
    if ($null -ne $d.PowerOnHours) { Row 'Çalışma süresi|Power-on hours|Часы работы' $d.PowerOnHours }
    if ($null -ne $d.ReadErrorsTotal) { Row 'Toplam okuma hatası|Total read errors|Всего ошибок чтения' $d.ReadErrorsTotal }
    if ($null -ne $d.WriteErrorsTotal) { Row 'Toplam yazma hatası|Total write errors|Всего ошибок записи' $d.WriteErrorsTotal }
  }
  if (-not $diskHealth.Count) { $disks = @(Row 'Durum|Status|Состояние' 'Fiziksel disk bilgisi alınamadı|Physical disk information unavailable|Нет данных о физических дисках') }
  $free = foreach ($d in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3') { Row "$($d.DeviceID) boş|$($d.DeviceID) free|$($d.DeviceID) свободно" "$([int]($d.FreeSpace / 1GB)) GB" }
  $net = foreach ($n in Get-NetAdapter -Physical | Where-Object Status -eq 'Up') { Row $n.Name $n.LinkSpeed }
  $sb = try { if (Confirm-SecureBootUEFI) { 'On' } else { 'Off' } } catch { '-' }
  $tpm = try { (Get-Tpm).TpmPresent } catch { '-' }
  $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -notin @(0, 22) })
  $missing = @(foreach ($d in $bad | Select-Object -First 5) { Row 'Sürücü sorunu|Driver problem|Проблема драйвера' $d.Name })
  $vcChecks = @(
    @{ Name = 'Visual C++ 2015–2022 (v14) x64'; Path = 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' },
    @{ Name = 'Visual C++ 2015–2022 (v14) x86'; Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x86' }
  )
  foreach ($vc in $vcChecks) {
    $installed = $false
    try { $installed = (Get-ItemProperty -Path $vc.Path -Name Installed -ErrorAction Stop).Installed -eq 1 } catch { }
    if (-not $installed) { $missing += (Row $vc.Name 'Kurulu görünmüyor|Not detected|Не обнаружен') }
  }
  $pf86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
  $desktopRoots = @((Join-Path $env:ProgramFiles 'dotnet\shared\Microsoft.WindowsDesktop.App'))
  if ($pf86) { $desktopRoots += (Join-Path $pf86 'dotnet\shared\Microsoft.WindowsDesktop.App') }
  $desktopVersions = @(
    foreach ($root in $desktopRoots) {
      if (Test-Path -LiteralPath $root) { Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name } }
    }
  ) | Sort-Object -Unique
  if ($desktopVersions.Count) { $missing += (Row '.NET Desktop Runtime sürümleri|.NET Desktop Runtime versions|Версии .NET Desktop Runtime' ($desktopVersions -join ', ')) }
  else { $missing += (Row '.NET Desktop Runtime' 'Kurulu görünmüyor|Not detected|Не обнаружен') }
  if (-not $missing) { $missing = @(Row 'Durum|Status|Состояние' 'Eksik görünmüyor|Nothing missing found|Всё на месте') }
  $doctor = Get-LighterDoctor
  $doctorRows = foreach ($finding in @($doctor.Findings)) {
    $findingTitle = ($finding.Title -split '\|')[0]
    $recommendation = ($finding.Recommendation -split '\|')[0]
    Row "$findingTitle · $($finding.Severity)" "$($finding.Evidence) — $recommendation"
  }
  $gpuRows = foreach ($g in $gpus) { Row $g.Name $g.DriverVersion }
  $v = $gpus | Where-Object CurrentHorizontalResolution | Select-Object -First 1
  @{ cards = @(
      (Card 'İşlemci|Processor|Процессор' @((Row 'Model' $cpu.Name), (Row 'Çekirdek / iş parçacığı|Cores / threads|Ядра / потоки' "$($cpu.NumberOfCores) / $($cpu.NumberOfLogicalProcessors)"), (Row 'Hız|Clock|Частота' "$($cpu.MaxClockSpeed) MHz"))),
      (Card 'Ekran kartı ve sürücü|Graphics and driver|Видеокарта и драйвер' $gpuRows),
      (Card 'Bellek|Memory|Память' @((Row 'Toplam|Total|Всего' "$([math]::Round($cs.TotalPhysicalMemory / 1GB)) GB"), (Row 'Hız|Speed|Частота' "$($mem[0].ConfiguredClockSpeed) MT/s"), (Row 'Modül|Sticks|Модули' $mem.Count))),
      (Card 'Anakart ve BIOS|Motherboard and BIOS|Плата и BIOS' @((Row 'Anakart|Motherboard|Плата' "$($mb.Manufacturer) $($mb.Product)"), (Row 'BIOS' $bios.SMBIOSBIOSVersion), (Row 'BIOS tarihi|BIOS date|Дата BIOS' $bios.ReleaseDate.ToString('dd.MM.yyyy')))),
      (Card 'Windows' @((Row 'Sürüm|Edition|Выпуск' $os.Caption), (Row 'Derleme|Build|Сборка' $os.BuildNumber), (Row 'Açık kalma|Uptime|Время работы' ("{0} h {1} min" -f [math]::Floor(((Get-Date) - $os.LastBootUpTime).TotalHours), ((Get-Date) - $os.LastBootUpTime).Minutes)))),
      (Card 'Güvenlik|Security|Безопасность' @((Row 'Secure Boot' $sb), (Row 'TPM' $tpm))),
      (Card 'Disk sağlığı|Disk health|Здоровье дисков' (@($disks) + @($free))),
      (Card 'Ağ ve ekran|Network and display|Сеть и экран' (@($net) + @((Row 'Ekran|Display|Экран' "$($v.CurrentHorizontalResolution)×$($v.CurrentVerticalResolution) · $($v.CurrentRefreshRate) Hz")))),
      (Card 'Runtime ve sürücü durumu|Runtime and driver status|Состояние сред и драйверов' $missing),
      (Card 'Lighter Doctor' $doctorRows))
    stats = @(@(
      (Row 'CPU kullanımı|CPU usage|Загрузка CPU' "$($cpu.LoadPercentage)%"),
      (Row 'RAM kullanımı|RAM usage|Загрузка RAM' "$([int](100 - 100 * $os.FreePhysicalMemory / $os.TotalVisibleMemorySize))%"),
      (Row 'C: doluluk|C: used|Занято на C:' "$([int](100 - 100 * $vol.FreeSpace / $vol.Size))%")) | ForEach-Object { , @($_.k, $_.v) })
    startup = @($StartupItems) }
}

Export-ModuleMember -Function Get-LighterSystemAnalysis
