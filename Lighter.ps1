# Lighter 1.1.0-dev.1 - Windows 11 optimizasyon aracı
$script:LighterVersion = '1.1.0-dev.1'
$ErrorActionPreference = 'Stop'
# Hata olursa pencere kapanmaz; hata ekranda kalır ve dosyaya yazılır
trap {
  $msg = "$(Get-Date -Format s)  Satır $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)"
  Write-Host "`nLighter başlatılamadı:`n$msg" -ForegroundColor Red
  try { Add-Content (Join-Path $env:TEMP 'lighter-hata.txt') $msg -Encoding UTF8 } catch { }
  Read-Host 'Ekran görüntüsünü al, sonra kapatmak için Enter'
  exit 1
}
$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  # İkinci kez yükseltme denenmez; böylece pencere döngüsü oluşmaz
  if ($PSCommandPath -and $args -notcontains '-yukseltildi') {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -yukseltildi"
    return
  }
  Write-Warning 'Yönetici izni alınamadı. PowerShell penceresini yönetici olarak açıp tekrar dene.'
  Read-Host 'Kapatmak için Enter'
  return
}
$dir = Join-Path $env:LOCALAPPDATA 'Lighter'; New-Item $dir -ItemType Directory -Force | Out-Null
$bFile = Join-Path $dir 'yedek.json'; $logFile = Join-Path $dir 'lighter.log'
$backup = @{}
if (Test-Path $bFile) { (Get-Content $bFile -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $backup[$_.Name] = $_.Value } }
function Log($m) { Add-Content $logFile "$(Get-Date -Format s)  $m" -Encoding UTF8 }
function Save-Backup { $backup | ConvertTo-Json -Depth 5 | Set-Content $bFile -Encoding UTF8 }
function Keep($key, $val) { if (-not $backup.ContainsKey($key)) { $backup[$key] = $val; Save-Backup } }
function Run($exe, $a) { $p = Start-Process $exe -ArgumentList $a -Wait -PassThru -WindowStyle Hidden; if ($p.ExitCode -ne 0) { throw "$exe hata kodu $($p.ExitCode)" } }

$C = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'; $A = "$C\Explorer\Advanced"; $CD = "$C\ContentDeliveryManager"
$P = 'HKLM:\SOFTWARE\Policies\Microsoft'; $PW = "$P\Windows"; $CCS = 'HKLM:\SYSTEM\CurrentControlSet'; $E = "$P\Edge"
$T = @{}
function Run-Window($cmd) { Start-Process powershell.exe -ArgumentList "-NoExit -NoProfile -Command $cmd" }
function Add-Reg($name) { $script:T[$name] = @{ reg = @(for ($i = 0; $i -lt $args.Count; $i += 3) { , @($args[$i], $args[$i + 1], $args[$i + 2]) }) } }
function X($name, $on, $off, $save) { $script:T[$name] = @{ on = $on; off = $off; save = $save; name = $name } }
function Svc($name, $services, $mode) { $script:T[$name] = @{ svc = $services; mode = $mode } }
Add-Reg "Reklam kimliğini kapat" "$C\AdvertisingInfo" Enabled 0
Add-Reg "Telemetriyi azalt" "$PW\DataCollection" AllowTelemetry 1
Add-Reg "Etkinlik geçmişi kapalı" "$PW\System" PublishUserActivities 0 "$PW\System" UploadUserActivities 0
Add-Reg "Konumu kapat" "$PW\LocationAndSensors" DisableLocation 1
Add-Reg "Başlat önerilerini gizle" $CD SystemPaneSuggestionsEnabled 0 $A Start_IrisRecommendations 0
Add-Reg "Tüketici özelliklerini kapat" "$PW\CloudContent" DisableWindowsConsumerFeatures 1
Add-Reg "Windows AI kapalı" "$PW\WindowsAI" DisableAIDataAnalysis 1 "$PW\WindowsAI" AllowRecallEnablement 0
function Get-TelemetryTasks {
  # Görev adları Windows sürümüne göre değişir; yalnızca bu bilgisayarda olanlar işlenir
  Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { ($_.TaskPath -eq '\Microsoft\Windows\Application Experience\' -and $_.TaskName -like '*Compatibility Appraiser*') -or ($_.TaskPath -eq '\Microsoft\Windows\Customer Experience Improvement Program\' -and $_.TaskName -in 'Consolidator', 'UsbCeip') }
}
X "Telemetri görevlerini kapat" { Get-TelemetryTasks | Disable-ScheduledTask | Out-Null } { param($old) Get-TelemetryTasks | Where-Object { $null -eq $old -or @($old) -contains $_.TaskName } | Enable-ScheduledTask | Out-Null } { @(Get-TelemetryTasks | Where-Object State -ne 'Disabled' | ForEach-Object TaskName) }
Add-Reg "İpucu ve reklamları kapat" $CD SoftLandingEnabled 0 $CD SubscribedContent-338389Enabled 0
Add-Reg "Cihazımı bul kapalı" "$P\FindMyDevice" AllowFindMyDevice 0
Add-Reg "Ayar eşitlemeyi kapat" "$PW\SettingSync" DisableSettingSync 2 "$PW\SettingSync" DisableSettingSyncUserOverride 1
Add-Reg "Geri bildirim isteklerini kapat" 'HKCU:\Software\Microsoft\Siuf\Rules' NumberOfSIUFInPeriod 0
Add-Reg "Uygulama takibini kapat" $A Start_TrackProgs 0
Add-Reg "Yazma verisi toplamayı kapat" 'HKCU:\Software\Microsoft\InputPersonalization' RestrictImplicitTextCollection 1 'HKCU:\Software\Microsoft\InputPersonalization' RestrictImplicitInkCollection 1
Add-Reg "Pano eşitlemeyi kapat" "$PW\System" AllowCrossDeviceClipboard 0
Add-Reg "Saydamlığı kapat" "$C\Themes\Personalize" EnableTransparency 0
Add-Reg "Animasyonları kapat" 'HKCU:\Control Panel\Desktop\WindowMetrics' MinAnimate '0' $A TaskbarAnimations 0
Add-Reg "Arka plan uygulamaları" "$PW\AppPrivacy" LetAppsRunInBackground 2
X "Hazırda bekletmeyi kapat" { Run powercfg.exe '/h off' } { param($old) if ($null -eq $old -or $old -ne 0) { Run powercfg.exe '/h on' } } { (Get-ItemProperty "$CCS\Control\Power").HibernateEnabled }
Svc "Servisleri elle başlat" @('MapsBroker', 'Fax', 'RetailDemo') 'Manual'
Add-Reg "Görsel efektler: performans" "$C\Explorer\VisualEffects" VisualFXSetting 2
X "Başlangıç programları" { Start-Process taskmgr.exe '/0 /startup' } $null
X "Bellek sıkıştırma kapalı" { Disable-MMAgent -MemoryCompression } { param($old) if ($null -eq $old -or $old) { Enable-MMAgent -MemoryCompression } } { (Get-MMAgent).MemoryCompression }
Add-Reg "Hızlı başlatmayı kapat" "$CCS\Control\Session Manager\Power" HiberbootEnabled 0
function Pow($sub, $set, $v) { Run powercfg.exe "/setacvalueindex SCHEME_CURRENT $sub $set $v"; Run powercfg.exe "/setdcvalueindex SCHEME_CURRENT $sub $set $v"; Run powercfg.exe '/setactive SCHEME_CURRENT' }
function Get-Pow($sub, $set) { $v = [regex]::Matches((powercfg.exe /qh SCHEME_CURRENT $sub $set | Out-String), '0x[0-9a-fA-F]{8}'); if ($v.Count -ge 2) { @([Convert]::ToInt32($v[$v.Count - 2].Value, 16), [Convert]::ToInt32($v[$v.Count - 1].Value, 16)) } }
function Set-Pow($sub, $set, $old) { if ($null -eq $old) { Pow $sub $set 1; return }; Run powercfg.exe "/setacvalueindex SCHEME_CURRENT $sub $set $($old[0])"; Run powercfg.exe "/setdcvalueindex SCHEME_CURRENT $sub $set $($old[1])"; Run powercfg.exe '/setactive SCHEME_CURRENT' }
X "Uykuda ağı kapat" { Pow SUB_NONE CONNECTIVITYINSTANDBY 0 } { param($old) Set-Pow SUB_NONE CONNECTIVITYINSTANDBY $old } { Get-Pow SUB_NONE CONNECTIVITYINSTANDBY }
Add-Reg "Menü gecikmesini azalt" 'HKCU:\Control Panel\Desktop' MenuShowDelay '200'
Add-Reg "Güç kısıtlamasını kapat" "$CCS\Control\Power\PowerThrottling" PowerThrottlingOff 1
Svc "SysMain’i kapat" @('SysMain') 'Disabled'
Svc "Arama dizinini kapat" @('WSearch') 'Disabled'
Add-Reg "Edge arka planda çalışmasın" $E BackgroundModeEnabled 0 $E StartupBoostEnabled 0
Add-Reg "Oyun modunu aç" 'HKCU:\Software\Microsoft\GameBar' AutoGameModeEnabled 1
Add-Reg "Arka plan kaydı kapalı" 'HKCU:\System\GameConfigStore' GameDVR_Enabled 0 "$C\GameDVR" AppCaptureEnabled 0
$M = 'HKCU:\Control Panel\Mouse'
Add-Reg "Fare ivmesini kapat" $M MouseSpeed '0' $M MouseThreshold1 '0' $M MouseThreshold2 '0'
Add-Reg "GPU zamanlaması" "$CCS\Control\GraphicsDrivers" HwSchMode 2
Add-Reg "Yapışkan tuşları kapat" 'HKCU:\Control Panel\Accessibility\StickyKeys' Flags '506'
Add-Reg "Game Bar kapalı" 'HKCU:\Software\Microsoft\GameBar' UseNexusForGameBarEnabled 0 'HKCU:\Software\Microsoft\GameBar' ShowStartupPanel 0
Add-Reg "Pencereli oyun iyileştirme" 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' DirectXUserGlobalSettings 'SwapEffectUpgradeEnable=1;'
Add-Reg "MPO kapalı" 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' OverlayTestMode 5
Add-Reg "Zamanlayıcı çözünürlüğü" "$CCS\Control\Session Manager\kernel" GlobalTimerResolutionRequests 1
$usb = '2a737441-1930-4402-8d77-b2bebba308a3'; $usbS = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
X "USB güç tasarrufunu kapat" { Pow $usb $usbS 0 } { param($old) Set-Pow $usb $usbS $old } { Get-Pow $usb $usbS }
Add-Reg "Tam ekran iyileştirmesi kapalı" 'HKCU:\System\GameConfigStore' GameDVR_FSEBehaviorMode 2
X "Geçici dosyaları sil" { Clear-TempFiles | Out-Null } $null
X "Disk temizleme" { Start-Process cleanmgr.exe } $null
X "Geri dönüşümü boşalt" { Clear-RecycleBin -Force -ErrorAction SilentlyContinue } $null
function Clear-WindowsUpdateCache {
  $service = Get-Service -Name 'wuauserv' -ErrorAction Stop
  $wasRunning = $service.Status -eq 'Running'
  $folder = Join-Path $env:windir 'SoftwareDistribution\Download'
  try {
    if ($wasRunning) {
      Stop-Service -Name 'wuauserv' -Force -ErrorAction Stop
      (Get-Service -Name 'wuauserv').WaitForStatus('Stopped', [TimeSpan]::FromSeconds(30))
    }
    if (Test-Path -LiteralPath $folder) {
      Get-ChildItem -LiteralPath $folder -Force -ErrorAction SilentlyContinue |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
  finally {
    # Restore the service's prior running state; do not start a stopped service.
    if ($wasRunning) {
      Start-Service -Name 'wuauserv' -ErrorAction SilentlyContinue
      try { (Get-Service -Name 'wuauserv').WaitForStatus('Running', [TimeSpan]::FromSeconds(30)) } catch { }
    }
  }
}
X "Güncelleme artıkları" { Clear-WindowsUpdateCache } $null
X "DNS önbelleğini temizle" { Clear-DnsClientCache } $null
Add-Reg "Depolama Algısı" "$C\StorageSense\Parameters\StoragePolicy" '01' 1
X "Ayrılmış depolamayı kapat" { Set-WindowsReservedStorageState -State Disabled | Out-Null } { param($old) if ($old -ne 'Disabled') { Set-WindowsReservedStorageState -State Enabled | Out-Null } } { "$((Get-WindowsReservedStorageState).ReservedStorageState)" }
X "Bileşen deposu temizliği" { Run-Window 'dism /Online /Cleanup-Image /StartComponentCleanup' } $null
X "SSD TRIM çalıştır" { Optimize-Volume -DriveLetter $env:SystemDrive[0] -ReTrim } $null
function Set-Dns($servers) { foreach ($n in Get-NetAdapter -Physical | Where-Object Status -eq 'Up') {
  $old = (Get-ItemProperty "$CCS\Services\Tcpip\Parameters\Interfaces\$($n.InterfaceGuid)" -ErrorAction SilentlyContinue).NameServer
  Keep "dns|$($n.InterfaceGuid)" "$old"; Set-DnsClientServerAddress -InterfaceIndex $n.ifIndex -ServerAddresses $servers } }
function Reset-Dns { foreach ($n in Get-NetAdapter -Physical) { $k = "dns|$($n.InterfaceGuid)"; if ($backup.ContainsKey($k)) {
  if ($backup[$k]) { Set-DnsClientServerAddress -InterfaceIndex $n.ifIndex -ServerAddresses ($backup[$k] -split '[, ]+') } else { Set-DnsClientServerAddress -InterfaceIndex $n.ifIndex -ResetServerAddresses }
  $backup.Remove($k); Save-Backup } } }
X "Cloudflare DNS" { Set-Dns @('1.1.1.1', '1.0.0.1') } { Reset-Dns }
X "Google DNS" { Set-Dns @('8.8.8.8', '8.8.4.4') } { Reset-Dns }
Add-Reg "IPv4 öncelikli" "$CCS\Services\Tcpip6\Parameters" DisabledComponents 32
X "Teredo’yu kapat" { Run netsh.exe 'interface teredo set state disabled' } { param($old) if ($old) { Set-NetTeredoConfiguration -Type $old } else { Run netsh.exe 'interface teredo set state default' } } { "$((Get-NetTeredoConfiguration).Type)" }
Add-Reg "Güncelleme paylaşımı kapalı" "$PW\DeliveryOptimization" DODownloadMode 0
$nicKeys = 'ArpOffload', 'D0PacketCoalescing', 'DeviceSleepOnDisconnect', 'NSOffload', 'RsnRekeyOffload', 'SelectiveSuspend', 'WakeOnMagicPacket', 'WakeOnPattern'
X "Ağ kartı güç tasarrufu" { Get-NetAdapter -Physical | Disable-NetAdapterPowerManagement -ErrorAction SilentlyContinue } {
  param($old)
  if ($null -eq $old) { Get-NetAdapter -Physical | Enable-NetAdapterPowerManagement -ErrorAction SilentlyContinue; return }
  foreach ($a in @($old)) { $p = @{ Name = $a.name }; foreach ($k in @($a.on)) { if ($k) { $p[$k] = $true } }; if ($p.Count -gt 1) { Enable-NetAdapterPowerManagement @p -ErrorAction SilentlyContinue } }
} { @(Get-NetAdapter -Physical | Get-NetAdapterPowerManagement -ErrorAction SilentlyContinue | ForEach-Object { $x = $_; @{ name = $x.Name; on = @($nicKeys | Where-Object { "$($x.$_)" -eq 'Enabled' }) } }) }
Add-Reg "Dosya uzantıları" $A HideFileExt 0
Add-Reg "Gizli dosyalar" $A Hidden 1
$ctx = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
X "Klasik sağ tık" { New-Item "$ctx\InprocServer32" -Force -Value '' | Out-Null } { if (Test-Path $ctx) { Remove-Item $ctx -Recurse -Force } }
Add-Reg "Görev çubuğu solda" $A TaskbarAl 0
X "Araçları kaldır" {
  Get-Process '*Widget*' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Drop-Appx 'Microsoft.WidgetsPlatformRuntime', 'MicrosoftWindows.Client.WebExperience'
} { Run winget.exe 'install --id 9MSSGKG348SP --source msstore --accept-source-agreements --accept-package-agreements --silent' }
Add-Reg "Siyah Windows teması" "$C\Themes\Personalize" AppsUseLightTheme 0 "$C\Themes\Personalize" SystemUsesLightTheme 0
Add-Reg "Sağ tıkla görevi sonlandır" "$A\TaskbarDeveloperSettings" TaskbarEndTask 1
Add-Reg "Kilit ekranını kapat" "$PW\Personalization" NoLockScreen 1
Add-Reg "Açılışta Num Lock" 'Registry::HKEY_USERS\.DEFAULT\Control Panel\Keyboard' InitialKeyboardIndicators '2' 'HKCU:\Control Panel\Keyboard' InitialKeyboardIndicators '2'
# Uygulamayı tüm kullanıcılardan kaldırır ve gerçekten gittiğini kontrol eder
# Uygulamaları mevcut kullanıcı profillerinden ve yeni profiller için hazırlanan paketten kaldırır.
function Drop-Appx($names) {
  foreach ($n in $names) {
    Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue |
      Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue
    Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue |
      Where-Object { $_.DisplayName -like $n } |
      Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
  }
  $left = @(foreach ($n in $names) {
    Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue | ForEach-Object { "installed: $($_.PackageFullName)" }
    Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue |
      Where-Object { $_.DisplayName -like $n } |
      ForEach-Object { "provisioned: $($_.DisplayName)" }
  })
  if ($left) { throw "Bazı paketler tüm kullanıcılar için kaldırılamadı: $($left -join ', ')" }
}
X "OneDrive’ı kaldır" { Run winget.exe 'uninstall --id Microsoft.OneDrive -e --silent' } $null
X "Copilot’u kaldır" {
  Get-Process '*Copilot*' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Process winget.exe -ArgumentList 'uninstall -e --name Copilot --silent --accept-source-agreements' -Wait -WindowStyle Hidden -ErrorAction SilentlyContinue
  $pol = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; if (-not (Test-Path $pol)) { New-Item $pol -Force | Out-Null }
  New-ItemProperty $pol -Name TurnOffWindowsCopilot -Value 1 -PropertyType DWord -Force | Out-Null
  Drop-Appx '*Copilot*'
} $null
Add-Reg "Bing aramasını kapat" 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' DisableSearchBoxSuggestions 1
X "Xbox uygulamaları" { Drop-Appx 'Microsoft.GamingApp', 'Microsoft.XboxGamingOverlay' } $null
Add-Reg "Edge’i hafiflet" $E ShowRecommendationsEnabled 0 $E EdgeShoppingAssistantEnabled 0 $E PersonalizationReportingEnabled 0 $E HideFirstRunExperience 1
X "Hazır uygulamaları kaldır" { Drop-Appx 'Clipchamp.Clipchamp', 'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.GetHelp', 'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.WindowsFeedbackHub' } $null
$br = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'
Add-Reg "Brave’i hafiflet" $br BraveRewardsDisabled 1 $br BraveWalletDisabled 1 $br BraveVPNDisabled 1
Add-Reg "Edge yapay zekâsı kapalı" $E HubsSidebarEnabled 0 $E CopilotPageContext 0
$pp = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'
Add-Reg "Paint ve Not Defteri AI" $pp DisableCocreator 1 $pp DisableGenerativeFill 1 $pp DisableImageCreator 1 'HKLM:\SOFTWARE\Policies\WindowsNotepad' DisableAIFeatures 1
Add-Reg "Sürücü yazılımı kurulmasın" 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata' PreventDeviceMetadataFromNetwork 1
Add-Reg "SmartScreen açık" "$PW\System" EnableSmartScreen 1
Add-Reg "Otomatik oynatma kapalı" "$C\Explorer\AutoplayHandlers" DisableAutoplay 1
Add-Reg "Uzak Masaüstü kapalı" "$CCS\Control\Terminal Server" fDenyTSConnections 1
X "Sistem dosyası onarımı" { Run-Window 'dism /Online /Cleanup-Image /RestoreHealth; sfc /scannow' } $null
Add-Reg "Özellik güncellemesi ertele" "$PW\WindowsUpdate" DeferFeatureUpdates 1 "$PW\WindowsUpdate" DeferFeatureUpdatesPeriodInDays 365
Add-Reg "Sürücü güncellemesi kapalı" "$PW\WindowsUpdate" ExcludeWUDriversInQualityUpdate 1
Add-Reg "Otomatik yeniden başlatma" "$PW\WindowsUpdate\AU" NoAutoRebootWithLoggedOnUsers 1
$now = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ'); $end = [DateTime]::UtcNow.AddDays(35).ToString('yyyy-MM-ddTHH:mm:ssZ'); $u = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
Add-Reg "Güncellemeleri duraklat" $u PauseUpdatesExpiryTime $end $u PauseFeatureUpdatesStartTime $now $u PauseFeatureUpdatesEndTime $end $u PauseQualityUpdatesStartTime $now $u PauseQualityUpdatesEndTime $end

Add-Reg "Pano geçmişini kapat" "$PW\System" AllowClipboardHistory 0
Add-Reg "Tarayıcı ve Office telemetrisi" 'HKLM:\SOFTWARE\Policies\Google\Chrome' MetricsReportingEnabled 0 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox' DisableTelemetry 1 'HKCU:\Software\Policies\Microsoft\office\common\clienttelemetry' sendtelemetry 3
Add-Reg "Klasör türü algılamayı kapat" 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' FolderType 'NotSpecified'
Add-Reg "svchost bölmesini kapat" "$CCS\Control" SvcHostSplitThresholdInKB 67108864
Add-Reg "Filtre ve geçiş tuşlarını kapat" 'HKCU:\Control Panel\Accessibility\Keyboard Response' Flags '122' 'HKCU:\Control Panel\Accessibility\ToggleKeys' Flags '58'
Add-Reg "IPv6’yı tamamen kapat" "$CCS\Services\Tcpip6\Parameters" DisabledComponents 255
Add-Reg "Galeriyi gizle, Bu Bilgisayar ile aç" $A LaunchTo 1 'HKCU:\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}' 'System.IsPinnedToNameSpaceTree' 0
Add-Reg "Bildirim merkezini kapat" 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' DisableNotificationCenter 1 "$C\PushNotifications" ToastEnabled 0
Add-Reg "Saati UTC olarak yorumla" "$CCS\Control\TimeZoneInformation" RealTimeIsUniversal 1
Add-Reg "Uzun dosya yollarını aç" "$CCS\Control\FileSystem" LongPathsEnabled 1
Add-Reg "OneDrive eşitlemesini kapat" "$PW\OneDrive" DisableFileSyncNGSC 1
Add-Reg "BIOS yazılım enjeksiyonunu engelle" "$CCS\Control\Session Manager" DisableWpbtExecution 1
Add-Reg "Kayıt defteri yedeğini aç" "$CCS\Control\Session Manager\Configuration Manager" EnablePeriodicBackup 1
function Get-ServiceStartupState($name) {
  $service = Get-CimInstance -ClassName Win32_Service -Filter "Name='$name'" -ErrorAction SilentlyContinue
  if (-not $service) { return $null }
  $servicePath = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
  $serviceKey = Get-Item -LiteralPath $servicePath -ErrorAction SilentlyContinue
  $delayedPresent = $serviceKey -and ($serviceKey.GetValueNames() -contains 'DelayedAutostart')
  $delayedValue = if ($delayedPresent) { [int]$serviceKey.GetValue('DelayedAutostart') } else { 0 }
  @{
    mode = [string]$service.StartMode
    delayedPresent = [bool]$delayedPresent
    delayedValue = $delayedValue
  }
}
function Set-ServiceStartupState($name, $state) {
  if ($null -eq $state) { throw "Servis başlangıç yedeği bulunamadı: $name" }
  $mode = if ($state -is [string]) { [string]$state } else { [string]$state.mode }
  $startupType = switch ($mode) {
    { $_ -in @('Auto', 'Automatic') } { 'Automatic'; break }
    'Manual' { 'Manual'; break }
    'Disabled' { 'Disabled'; break }
    default { throw "Servis başlangıç türü tanınmıyor ($name): $mode" }
  }
  Set-Service -Name $name -StartupType $startupType -ErrorAction Stop
  if ($state -isnot [string]) {
    $servicePath = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
    if ([bool]$state.delayedPresent) {
      New-ItemProperty -LiteralPath $servicePath -Name DelayedAutostart -Value ([int]$state.delayedValue) -PropertyType DWord -Force | Out-Null
    } else {
      Remove-ItemProperty -LiteralPath $servicePath -Name DelayedAutostart -ErrorAction SilentlyContinue
    }
  }
}
function Save-RegTree($path) {
  $file = Join-Path $dir 'classic-right-click.reg'
  if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
  $exists = Test-Path -LiteralPath $path
  if ($exists) {
    $nativePath = $path.Replace('HKCU:\', 'HKEY_CURRENT_USER\')
    Run reg.exe ('export "{0}" "{1}" /y' -f $nativePath, $file)
  }
  @{ exists = [bool]$exists; file = $file }
}
function Restore-RegTree($path, $state) {
  if ($null -eq $state) { throw 'Klasik sağ tık ayarının önceki durum yedeği bulunamadı.' }
  if ([bool]$state.exists -and (-not $state.file -or -not (Test-Path -LiteralPath $state.file))) {
    throw 'Klasik sağ tık ayarının kayıt defteri yedek dosyası bulunamadı; mevcut kayıt korunarak geri yükleme durduruldu.'
  }
  if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
  if ([bool]$state.exists) { Run reg.exe ('import "{0}"' -f $state.file) }
  if ($state.file -and (Test-Path -LiteralPath $state.file)) { Remove-Item -LiteralPath $state.file -Force }
}
function Set-Tweak($t) {
  if ($t.svc) {
    foreach ($n in $t.svc) {
      $service = Get-Service -Name $n -ErrorAction SilentlyContinue
      if ($service) {
        $startupState = Get-ServiceStartupState $n
        if ($null -eq $startupState) { throw "Servis başlangıç durumu okunamadı: $n" }
        Keep "svc|$n" $startupState
        Keep "run|$n" ([bool]($service.Status -eq 'Running'))
        Set-Service -Name $n -StartupType $t.mode -ErrorAction Stop
        if ($t.mode -ne 'Automatic') {
          Remove-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$n" -Name DelayedAutostart -ErrorAction SilentlyContinue
        }
        if ($t.mode -eq 'Disabled') { Stop-Service -Name $n -Force -ErrorAction SilentlyContinue }
      }
    }
    return
  }
  if ($t.on) {
    $key = "state|$($t.name)"
    if ($t.save -and -not $backup.ContainsKey($key)) { Keep $key (& $t.save) }
    & $t.on
    return
  }
  foreach ($r in $t.reg) {
    $path = $r[0]; $name = $r[1]; $item = Get-Item $path -ErrorAction SilentlyContinue
    if ($item -and ($item.GetValueNames() -contains $name)) { Keep "$path|$name" @{ had = $true; value = $item.GetValue($name); kind = "$($item.GetValueKind($name))" } } else { Keep "$path|$name" @{ had = $false } }
    if (-not (Test-Path $path)) { New-Item $path -Force | Out-Null }
    $kind = if ($r[2] -is [string]) { 'String' } else { 'DWord' }
    New-ItemProperty $path -Name $name -Value $r[2] -PropertyType $kind -Force | Out-Null
  }
}
function Undo-Tweak($t) {
  if ($t.svc) {
    $missing = @()
    foreach ($n in $t.svc) {
      if (-not (Get-Service -Name $n -ErrorAction SilentlyContinue)) { continue }
      $startKey = "svc|$n"; $runKey = "run|$n"
      if (-not $backup.ContainsKey($startKey) -or -not $backup.ContainsKey($runKey)) {
        $missing += $n
        continue
      }
      Set-ServiceStartupState $n $backup[$startKey]
      if ([bool]$backup[$runKey]) {
        Start-Service -Name $n -ErrorAction SilentlyContinue
      } else {
        Stop-Service -Name $n -Force -ErrorAction SilentlyContinue
      }
      $backup.Remove($startKey); $backup.Remove($runKey); Save-Backup
    }
    if ($missing.Count) { throw "Servislerin önceki durumu için yedek bulunamadı: $($missing -join ', ')" }
    return
  }
  if ($t.ContainsKey('on')) {
    if (-not $t.off) { throw 'bu işlem geri alınamaz' }
    $k = "state|$($t.name)"
    if ($t.save -and -not $backup.ContainsKey($k)) { throw 'Bu ayarın önceki durum yedeği bulunamadı; güvenli geri alma yapılamadı.' }
    $state = if ($backup.ContainsKey($k)) { $backup[$k] } else { $null }
    & $t.off $state
    if ($backup.ContainsKey($k)) { $backup.Remove($k); Save-Backup }
    return
  }
  $missing = @()
  foreach ($r in $t.reg) {
    $k = "$($r[0])|$($r[1])"
    if (-not $backup.ContainsKey($k)) { $missing += $r[1]; continue }
    $b = $backup[$k]
    if ($b.had) { New-ItemProperty $r[0] -Name $r[1] -Value $b.value -PropertyType $b.kind -Force | Out-Null } else { Remove-ItemProperty $r[0] -Name $r[1] -ErrorAction SilentlyContinue }
    $backup.Remove($k); Save-Backup
  }
  if ($missing.Count) { throw "Geri alınacak kayıt defteri yedeği bulunamadı: $($missing -join ', ')" }
}
function Invoke-Tweaks($req, $undo) {
  $note = ''
  if (-not $undo -and $req.restore) {
    try {
      Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
      $restoreWarnings = $null
      Checkpoint-Computer -Description 'Lighter' -RestorePointType MODIFY_SETTINGS -WarningVariable restoreWarnings -WarningAction SilentlyContinue -ErrorAction Stop
      if ($restoreWarnings) { throw ($restoreWarnings -join '; ') }
    } catch {
      throw "Geri yükleme noktası oluşturulamadı; hiçbir ayar uygulanmadı. $($_.Exception.Message) Geri yükleme noktası seçimini kapatıp işlemi yeniden deneyebilirsin."
    }
  }
  $ok = 0; $bad = @()
  foreach ($n in $req.names) {
    if (-not $T.ContainsKey($n)) { $bad += "• $n"; continue }
    try { if ($undo) { Undo-Tweak $T[$n] } else { Set-Tweak $T[$n] }; $ok++; Log "OK $n" } catch { $m = $_.Exception.Message; $hint = if ($m -match 'tekrar dene|geri alınamaz') { " ($m)" }; $bad += "• $n$hint"; Log "HATA $n $_" }
  }
  $done = if ($undo) { 'geri alındı' } else { 'uygulandı' }
  $msg = "$ok ayar $done."
  if ($bad.Count) { $msg += "`n`n$($bad.Count) ayar yapılamadı:`n$($bad -join "`n")" }
  "$msg`n`nDeğişikliklerin tamamı için bilgisayarı yeniden başlat.$note"
}

$W = @{}
@'
Brave=Brave.Brave;Edge=Microsoft.Edge;Zen Browser=Zen-Team.Zen-Browser;Vivaldi=Vivaldi.Vivaldi;Firefox=Mozilla.Firefox;Helium=ImputNet.Helium;LibreWolf=LibreWolf.LibreWolf
Steam=Valve.Steam;Epic Games Launcher=EpicGames.EpicGamesLauncher;Battle.net=Blizzard.BattleNet;EA App=ElectronicArts.EADesktop;Ubisoft Connect=Ubisoft.Connect;CurseForge=Overwolf.CurseForge;Modrinth=Modrinth.ModrinthApp
HWiNFO=REALiX.HWiNFO;HWMonitor=CPUID.HWMonitor;CPU-Z=CPUID.CPU-Z;GPU-Z=TechPowerUp.GPU-Z;CrystalDiskMark=CrystalDewWorld.CrystalDiskMark;CrystalDiskInfo=CrystalDewWorld.CrystalDiskInfo;MSI Afterburner=Guru3D.Afterburner;Display Driver Uninstaller=Wagnardsoft.DisplayDriverUninstaller;OpenRGB=OpenRGB.OpenRGB;NVCleanstall=TechPowerUp.NVCleanstall;Cinebench R23=Maxon.CinebenchR23;Process Lasso=BitSum.ProcessLasso;FurMark=Geeks3D.FurMark.2;AIDA64=FinalWire.AIDA64.Extreme;CapFrameX=CXWorld.CapFrameX;NVIDIA Profile Inspector=Orbmu2k.nvidiaProfileInspector
WizTree=AntibodySoftware.WizTree;Everything=voidtools.Everything;Revo Uninstaller=RevoUninstaller.RevoUninstaller;Bulk Crap Uninstaller=Klocman.BulkCrapUninstaller;Google Drive=Google.GoogleDrive;Dropbox=Dropbox.Dropbox;qBittorrent=qBittorrent.qBittorrent;WinRAR=RARLab.WinRAR;7-Zip=7zip.7zip;mpv=shinchiro.mpv
FxSound=FxSound.FxSound;Voicemeeter=VB-Audio.Voicemeeter;Audacity=Audacity.Audacity;AIMP=AIMP.AIMP;FFmpeg=Gyan.FFmpeg;VLC=VideoLAN.VLC;ShareX=ShareX.ShareX;GIMP=GIMP.GIMP;OBS Studio=OBSProject.OBSStudio
WhatsApp Desktop=9NKSQGP7F2NH;Discord=Discord.Discord;Telegram=Telegram.TelegramDesktop;TeamSpeak 3=TeamSpeakSystems.TeamSpeakClient;Zoom=Zoom.Zoom;TeamViewer=TeamViewer.TeamViewer;AnyDesk=AnyDesk.AnyDesk
Blender=BlenderFoundation.Blender;Claude Desktop=Anthropic.Claude;Claude Code=Anthropic.ClaudeCode;Codex=OpenAI.Codex;Git=Git.Git;Git Extensions=GitExtensionsTeam.GitExtensions;GitHub Desktop=GitHub.GitHubDesktop;Notepad++=Notepad++.Notepad++;VS Code=Microsoft.VisualStudioCode;Visual Studio 2022=Microsoft.VisualStudio.2022.Community;Python=Python.Python.3.13;NodeJS=OpenJS.NodeJS;NodeJS LTS=OpenJS.NodeJS.LTS;Ollama=Ollama.Ollama;LM Studio=ElementLabs.LMStudio
PowerToys=Microsoft.PowerToys;.NET Desktop Runtime 10=Microsoft.DotNet.DesktopRuntime.10;.NET Desktop Runtime=Microsoft.DotNet.DesktopRuntime.9;.NET Runtime=Microsoft.DotNet.Runtime.10;.NET SDK=Microsoft.DotNet.SDK.10;ASP.NET Core Runtime=Microsoft.DotNet.AspNetCore.10;Visual C++ Redistributable=Microsoft.VCRedist.2015+.x64;Edge WebView2 Runtime=Microsoft.EdgeWebView2Runtime;Windows SDK=Microsoft.WindowsSDK.10.0.26100;Windows App SDK Runtime=Microsoft.WindowsAppRuntime.1.8;DirectX End-User Runtime=Microsoft.DirectX;Autoruns=Microsoft.Sysinternals.Autoruns
Wireshark=WiresharkFoundation.Wireshark;Advanced IP Scanner=Famatech.AdvancedIPScanner;Angry IP Scanner=angryziber.AngryIPScanner;Cloudflare WARP=Cloudflare.Warp;Proton VPN=Proton.ProtonVPN
Windhawk=RamenSoftware.Windhawk;Twinkle Tray=xanderfrangos.twinkletray;EarTrumpet=File-New-Project.EarTrumpet;AutoHotkey=AutoHotkey.AutoHotkey;StartAllBack=StartIsBack.StartAllBack;Start11=Stardock.Start11.v2;TranslucentTB=CharlesMilette.TranslucentTB;Rainmeter=Rainmeter.Rainmeter
Prime95=mersenne.prime95;SCS Killer=BlueHeisenberg.SCSKiller;MacType=MacType.MacType;Files=FilesCommunity.Files;Explorer++=derceg.Explorer++;HDRShot=SnakeTech.hdrshot;NetLimiter=LocktimeSoftware.NetLimiter
'@ -split '[;\r\n]+' | Where-Object { $_ } | ForEach-Object { $k, $v = $_ -split '=', 2; $W[$k] = $v }

# winget'te olmayanlar: resmi sayfa ya da doğrudan indirme bağlantısı
$Site = @{
  'NVIDIA App' = 'https://www.nvidia.com/en-us/software/nvidia-app/'
  '3DMark Demo' = 'https://store.steampowered.com/app/223850/3DMarkDemo/?l=turkish'
  'AMD Software Adrenalin' = 'https://www.amd.com/en/support/download/drivers.html'
  'Ryzen Master' = 'https://www.amd.com/en/products/software/ryzen-master.html'
  'ZenTimings' = 'https://zentimings.com'
  'NVIDIA G-SYNC Tweaks' = 'https://github.com/Orbmu2k/NvidiaGsyncTweaks/releases'
  'UltraPlus Manager' = 'https://theultraplace.com'
  'PureType' = 'https://github.com/Master-Antonio/Puretype/releases'
  'Equalizer APO' = 'https://sourceforge.net/projects/equalizerapo/files/latest/download'
  'Peace Equalizer' = 'https://sourceforge.net/projects/peace-equalizer-apo-extension/files/latest/download'
  'Internet Download Manager' = 'https://www.internetdownloadmanager.com/download.html'
}
function Invoke-Apps($req) {
  $verb = if ($req.verb -eq 'upgrade') { 'upgrade' } else { 'install' }
  $cmds = @(); $manual = @()
  foreach ($n in $req.names) {
    if ($W.ContainsKey($n)) { $cmds += "winget $verb --id $($W[$n]) -e --accept-source-agreements --accept-package-agreements" }
    elseif ($n -eq '.NET Framework 3.5') { $cmds += 'dism /Online /Enable-Feature /FeatureName:NetFx3 /All /NoRestart' }
    else { $manual += $n }
  }
  if ($cmds) { Start-Process powershell.exe -ArgumentList "-NoExit -NoProfile -Command $($cmds -join '; ')" }
  if ($verb -eq 'install') { foreach ($n in $manual) { $url = if ($Site.ContainsKey($n)) { $Site[$n] } else { 'https://www.bing.com/search?q=' + [uri]::EscapeDataString("$n official download") }; Start-Process explorer.exe "`"$url`"" } }
  "Açılan pencereden ilerlemeyi izleyebilirsin: $($cmds.Count) işlem.`n" + $(if ($manual) { "winget ile yönetilemeyenler (elle indir/güncelle): $($manual -join ', ')" })
}
# Windows'un kendi açılış ölçümü (Görev Yöneticisi eşikleri: CPU süresi ve disk okuması)
function Get-BootImpact {
  $map = @{}; $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  $f = Get-ChildItem "$env:windir\System32\wdi\LogFiles\StartupInfo\$($sid)_StartupInfo*.xml" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
  if ($f) { try { ([xml](Get-Content $f.FullName -Raw)).SelectNodes('//Process') | ForEach-Object {
    $k = [IO.Path]::GetFileNameWithoutExtension($_.Name); $cpu = [double]$_.CpuUsage.'#text' / 1000; $disk = [double]$_.DiskUsage.'#text'
    $v = if ($cpu -gt 1000 -or $disk -gt 3MB) { 2 } elseif ($cpu -gt 300 -or $disk -gt 300KB) { 1 } else { 0 }
    if (-not $map.ContainsKey($k) -or $v -gt $map[$k]) { $map[$k] = $v } } } catch { } }
  $map
}
function Get-StartupApprovalPath($location) {
  $rawLocation = [string]$location
  $loc = $rawLocation.Replace('/', '\').Replace(':', '')
  if ($rawLocation -match '(?i)\\(?:Start Menu\\)?Programs\\Startup
    $hive = $Matches[1]
    $kind = if ($loc -match 'WOW6432Node') { 'Run32' } else { 'Run' }
    return "$($hive):\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\$kind"
  }
  if ($loc -match '^(HKCU|HKLM)\\.*Startup') {
    $hive = $Matches[1]
    return "$($hive):\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder"
  }
  return $null
}
function Get-StartupEnabled($approvalPath, $name) {
  if (-not $approvalPath) { return $true }
  $key = Get-Item -LiteralPath $approvalPath -ErrorAction SilentlyContinue
  if ($key -and ($key.GetValueNames() -contains $name)) {
    $bytes = $key.GetValue($name)
    if ($bytes -is [byte[]] -and $bytes.Length -gt 0) { return (($bytes[0] % 2) -eq 0) }
  }
  return $true
}
function Get-Startup {
  $procs = Get-Process
  $boot = Get-BootImpact
  $items = @()
  $runLocations = @(
    @{ path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; location = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKCU:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; location = 'HKCU\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; location = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; location = 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' }
  )
  foreach ($source in $runLocations) {
    $key = Get-Item -LiteralPath $source.path -ErrorAction SilentlyContinue
    if (-not $key) { continue }
    foreach ($valueName in $key.GetValueNames()) {
      $command = [string]$key.GetValue($valueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
      $exePath = ''
      if ($command -match '^\s*"([^"]+\.exe)"') { $exePath = $Matches[1] }
      elseif ($command -match '^\s*(.+?\.exe)(?:\s|$)') { $exePath = $Matches[1].Trim('"') }
      $exe = if ($exePath) { [IO.Path]::GetFileNameWithoutExtension($exePath) } else { '' }
      $running = if ($exe) { @(Get-Process -Name $exe -ErrorAction SilentlyContinue) } else { @() }
      $publisher = if ($running.Count) { [string]$running[0].Company } elseif ($exePath -and (Test-Path -LiteralPath $exePath)) {
        try { [string](Get-Item -LiteralPath $exePath).VersionInfo.CompanyName } catch { '' }
      } else { '' }
      $approvalPath = Get-StartupApprovalPath $source.location
      $items += [pscustomobject]@{
        id = "$($source.location)|$valueName"
        name = $valueName
        location = $source.location
        command = $command
        exe = $exe
        publisher = $publisher
        running = [bool]$running
        ram = [int](($running | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
        impact = $(if ($exe -and $boot.ContainsKey($exe)) { $boot[$exe] } else { -1 })
        managed = [bool]$approvalPath
        enabled = Get-StartupEnabled $approvalPath $valueName
        approvalPath = $approvalPath
      }
    }
  }
  foreach ($entry in @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue)) {
    $name = [string]$entry.Name
    $location = [string]$entry.Location
    $command = [string]$entry.Command
    if (@($items | Where-Object { $_.name -eq $name -and $_.command -eq $command }).Count -gt 0) { continue }
    $exePath = ''
    if ($command -match '^\s*"([^"]+\.exe)"') { $exePath = $Matches[1] }
    elseif ($command -match '^\s*(.+?\.exe)(?:\s|$)') { $exePath = $Matches[1].Trim('"') }
    $exe = if ($exePath) { [IO.Path]::GetFileNameWithoutExtension($exePath) } else { '' }
    $running = if ($exe) { @(Get-Process -Name $exe -ErrorAction SilentlyContinue) } else { @() }
    $approvalPath = Get-StartupApprovalPath $location
    $items += [pscustomobject]@{
      id = "$location|$name"
      name = $name
      location = $location
      command = $command
      exe = $exe
      publisher = "$(($running | Select-Object -First 1).Company)"
      running = [bool]$running
      ram = [int](($running | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
      impact = $(if ($exe -and $boot.ContainsKey($exe)) { $boot[$exe] } else { -1 })
      managed = [bool]$approvalPath
      enabled = Get-StartupEnabled $approvalPath $name
      approvalPath = $approvalPath
    }
  }
  $items | Sort-Object { $_.ram } -Descending
}
function Card($title, $rows) { @{ title = $title; rows = @($rows | ForEach-Object { , @($_.k, $_.v) }) } }
function Row($k, $v) { @{ k = $k; v = "$v" } }
function Get-System {
  $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem; $cpu = @(Get-CimInstance Win32_Processor)[0]
  $mb = Get-CimInstance Win32_BaseBoard; $bios = Get-CimInstance Win32_BIOS; $gpus = @(Get-CimInstance Win32_VideoController); $mem = @(Get-CimInstance Win32_PhysicalMemory)
  $vol = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  $disks = foreach ($d in Get-PhysicalDisk) { Row $d.FriendlyName "$($d.HealthStatus) · $([int]($d.Size / 1GB)) GB" }
  $free = foreach ($d in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3') { Row "$($d.DeviceID) boş|$($d.DeviceID) free|$($d.DeviceID) свободно" "$([int]($d.FreeSpace / 1GB)) GB" }
  $net = foreach ($n in Get-NetAdapter -Physical | Where-Object Status -eq 'Up') { Row $n.Name $n.LinkSpeed }
  $sb = try { if (Confirm-SecureBootUEFI) { 'On' } else { 'Off' } } catch { '-' }
  $tpm = try { (Get-Tpm).TpmPresent } catch { '-' }
  $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode -ne 0)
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
      (Card 'Runtime ve sürücü durumu|Runtime and driver status|Состояние сред и драйверов' $missing))
    stats = @(@(
      (Row 'CPU kullanımı|CPU usage|Загрузка CPU' "$($cpu.LoadPercentage)%"),
      (Row 'RAM kullanımı|RAM usage|Загрузка RAM' "$([int](100 - 100 * $os.FreePhysicalMemory / $os.TotalVisibleMemorySize))%"),
      (Row 'C: doluluk|C: used|Занято на C:' "$([int](100 - 100 * $vol.FreeSpace / $vol.Size))%")) | ForEach-Object { , @($_.k, $_.v) })
    startup = @(Get-Startup) }
}
Add-Type -Namespace Lighter -Name Qos -MemberDefinition '[StructLayout(LayoutKind.Sequential)] public struct State { public uint Version, ControlMask, StateMask; } [DllImport("kernel32.dll", SetLastError=true)] public static extern bool SetProcessInformation(IntPtr h, int cls, ref State s, int size);'
function Set-EcoQos($proc) {
  # EcoQoS is a power-throttling hint, not a process-priority setting.
  $q = New-Object Lighter.Qos+State
  $q.Version = 1; $q.ControlMask = 1; $q.StateMask = 1
  if (-not [Lighter.Qos]::SetProcessInformation($proc.Handle, 4, [ref]$q, 12)) {
    $code = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
    throw "EcoQoS uygulanamadı (Windows hata kodu: $code)"
  }
}
function Invoke-Process($req) {
  $item = Get-Startup | Where-Object {
    if ($req.id) { $_.id -eq $req.id }
    else { $_.name -eq $req.name -and (-not $req.location -or $_.location -eq $req.location) }
  } | Select-Object -First 1
  if (-not $item) { throw 'Başlangıç girdisi listede bulunamadı. Listeyi yenileyip tekrar dene.' }

  if ($req.action -in @('startup-disable', 'startup-enable')) {
    if ('explorer', 'SecurityHealthSystray' -contains $item.exe) {
      throw 'Bu kritik Windows bileşeninin başlangıç durumu Lighter üzerinden değiştirilemez.'
    }
    if (-not $item.managed -or -not $item.approvalPath) {
      throw 'Bu başlangıç girdisi Windows tarafından listeleniyor ancak Lighter üzerinden yönetilemiyor.'
    }
    if ($req.action -eq 'startup-disable' -and -not $item.enabled) { return "$($item.name) başlangıçta zaten devre dışı." }
    if ($req.action -eq 'startup-enable' -and $item.enabled) { return "$($item.name) başlangıçta zaten etkin." }
    if (-not (Test-Path -LiteralPath $item.approvalPath)) {
      New-Item -Path $item.approvalPath -Force | Out-Null
    }
    $approvalKey = Get-Item -LiteralPath $item.approvalPath -ErrorAction Stop
    $oldBytes = $null
    if ($approvalKey.GetValueNames() -contains $item.name) { $oldBytes = $approvalKey.GetValue($item.name) }
    $bytes = New-Object byte[] 12
    if ($req.action -eq 'startup-disable') {
      # StartupApproved: tek değer devre dışı, kalan 8 bayt devre dışı bırakılma zamanıdır.
      $bytes[0] = [byte]3
      $fileTime = [BitConverter]::GetBytes([DateTime]::UtcNow.ToFileTimeUtc())
      [Array]::Copy($fileTime, 0, $bytes, 4, 8)
    } else {
      # 02 = etkin. Etkin durumda kalan baytlar sıfırlanır.
      $bytes[0] = [byte]2
    }
    New-ItemProperty -LiteralPath $item.approvalPath -Name $item.name -Value $bytes -PropertyType Binary -Force | Out-Null
    $stateText = if ($req.action -eq 'startup-disable') { 'devre dışı bırakıldı' } else { 'yeniden etkinleştirildi' }
    Log "Başlangıç kaydı $stateText : $($item.name) [$($item.location)]"
    return "$($item.name) başlangıç kaydı $stateText. Değişiklik bir sonraki oturum açılışında geçerli olur."
  }

  if ('explorer', 'SecurityHealthSystray' -contains $item.exe) { throw 'Bu sistem bileşeni durdurulamaz' }
  if (-not $item.exe) { throw 'Bu kayıt için çalışan işlem eşleştirilemedi.' }
  if ($req.action -eq 'stop') {
    $running = @(Get-Process -Name $item.exe -ErrorAction SilentlyContinue)
    if (-not $running) { return "$($item.name) şu anda çalışmıyor." }
    $running | Stop-Process -ErrorAction Stop
    return "$($item.name) işlemi durduruldu. Bu işlem başlangıç kaydını devre dışı bırakmaz."
  }
  $running = @(Get-Process -Name $item.exe -ErrorAction SilentlyContinue)
  if (-not $running) { throw 'Uygulama şu anda çalışmıyor; EcoQoS yalnızca çalışan işlem için uygulanabilir.' }
  $running | ForEach-Object { Set-EcoQos $_ }
  "$($item.name) işlemlerine EcoQoS güç tasarrufu ipucu uygulandı. Uygulama yeniden başlatıldığında tekrar uygulanması gerekir."
}

# Video kanal adları YouTube oEmbed bilgisinden okunur
function Get-Channels($ids) {
  $map = @{}
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  foreach ($id in $ids) {
    if ($id -notmatch '^[A-Za-z0-9_-]{11}$') { continue }
    try { $r = Invoke-WebRequest "https://www.youtube.com/oembed?format=json&url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3D$id" -TimeoutSec 4 -UseBasicParsing; $map[$id] = ([Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) | ConvertFrom-Json) | ForEach-Object { @{ author = $_.author_name; title = $_.title } } } catch { Log "Kanal adı alınamadı $id $_" }
  }
  $map
}

# Bakım merkezi: yalnızca Temp, güncelleme önbelleği ve geri dönüşüm kutusu; kişisel klasörlere dokunulmaz
function Get-TempFiles {
  $limit = (Get-Date).AddDays(-1)
  $roots = @($env:TEMP, (Join-Path $env:windir 'Temp')) | Where-Object { $_ } | Select-Object -Unique
  foreach ($p in $roots) {
    if (Test-Path -LiteralPath $p) {
      Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt $limit }
    }
  }
}
function Clear-TempFiles {
  [long]$freed = 0
  $removed = 0
  $skipped = 0
  foreach ($file in @(Get-TempFiles)) {
    try {
      $length = [long]$file.Length
      Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
      $freed += $length
      $removed++
    } catch {
      $skipped++
    }
  }
  [pscustomobject]@{ Freed = $freed; Removed = $removed; Skipped = $skipped }
}
function Get-Sum($items) { [long](($items | Measure-Object Length -Sum).Sum) }
function Get-WuFiles { Get-ChildItem "$env:windir\SoftwareDistribution\Download" -Recurse -File -Force -ErrorAction SilentlyContinue }
function Get-BinSize { $sum = 0; try { foreach ($i in (New-Object -ComObject Shell.Application).NameSpace(10).Items()) { $sum += $i.ExtendedProperty('Size') } } catch { }; [long]$sum }
function Get-Cleaned { $f = Join-Path $dir 'temizlenen.txt'; if (Test-Path $f) { [long](Get-Content $f) } else { [long]0 } }
function Get-Care {
  $vol = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  @{ temp = Get-Sum (Get-TempFiles); wu = Get-Sum (Get-WuFiles); bin = Get-BinSize; free = [long]$vol.FreeSpace; total = [long]$vol.Size; cleaned = Get-Cleaned }
}
function Invoke-Care($ids) {
  $done = @(); $freed = [long]0
  $long = @{ sfc = 'sfc /scannow'; dism = 'DISM /Online /Cleanup-Image /RestoreHealth'; disk = "Repair-Volume -DriveLetter $("$env:SystemDrive"[0]) -Scan"; store = 'DISM /Online /Cleanup-Image /AnalyzeComponentStore' }
  $run = @()
  foreach ($id in $ids) {
    try {
      if ($id -eq 'temp') { $result = Clear-TempFiles; $freed += [long]$result.Freed; $done += "Geçici dosyalar temizlendi: $($result.Removed) dosya. Atlanan: $($result.Skipped) dosya." }
      elseif ($id -eq 'dns') { Clear-DnsClientCache; $done += 'DNS önbelleği temizlendi.' }
      elseif ($id -eq 'bin') { $len = Get-BinSize; Clear-RecycleBin -Force -ErrorAction SilentlyContinue; $freed += $len - (Get-BinSize); $done += 'Geri dönüşüm kutusu boşaltıldı.' }
      elseif ($id -eq 'wu') {
        $before = Get-Sum (Get-WuFiles)
        Clear-WindowsUpdateCache
        $freed += [math]::Max([long]0, ($before - (Get-Sum (Get-WuFiles))))
        $done += 'Güncelleme önbelleği temizlendi; Windows Update servisinin önceki çalışma durumu korundu.'
      }
      elseif ($long.ContainsKey($id)) { $run += $long[$id]; $done += "$id ayrı pencerede çalışıyor." }
    } catch { $done += "$id yapılamadı: $($_.Exception.Message)"; Log "HATA bakım $id $_" }
  }
  if ($run) { Start-Process powershell.exe -ArgumentList "-NoExit -NoProfile -Command $($run -join '; ')" }
  if ($freed -gt 0) { Set-Content (Join-Path $dir 'temizlenen.txt') ((Get-Cleaned) + $freed) }
  Log "Bakım: $($ids -join ',')"
  ($done -join "`n") + "`n`nBoşaltılan alan: $([math]::Round($freed / 1MB, 1)) MB"
}

$html = @'
<!doctype html>
<html lang="tr"><head><meta charset="utf-8"><title>Lighter 1.1.0-dev.1</title>
<link href="https://fonts.googleapis.com/css2?family=Figtree:wght@400;600;800&display=swap" rel="stylesheet">
<style>
body{margin:0}
.dark{--bg:linear-gradient(to bottom,#000 0%,#02050a 50%,#081830 100%);--fg:#f4f4f5;--mut:#b4b4bc;--card:rgba(255,255,255,.07);--line:rgba(255,255,255,.12);--ac:#0078d4;--hd:#4cc2ff;--warn:#ff9d9d;--on:#fff;--solid:#0b1424}
.light{--bg:linear-gradient(to bottom,#fff 0%,#eef3fa 45%,#c3d6f0 100%);--fg:#18181b;--mut:#4b4b53;--card:rgba(255,255,255,.75);--line:rgba(0,0,0,.12);--ac:#0067c0;--hd:#005a9e;--warn:#b3261e;--on:#fff;--solid:#fff}
button{font:inherit;cursor:pointer;border:0;border-radius:99px;color:var(--fg);background:transparent;transition:background .25s,color .25s}
button:hover{background:var(--card)}
input[type=checkbox]{width:14px;height:14px;margin:0;accent-color:var(--ac);flex:none}
@keyframes f0{from{opacity:0;transform:translateY(8px)}}
@keyframes f1{from{opacity:0;transform:translateY(8px)}}
@media (prefers-reduced-motion:reduce){*{animation:none!important;transition:none!important}}
.i{position:relative;display:flex;align-items:center;gap:7px;height:22px;font-size:12.5px;white-space:nowrap;cursor:pointer}
.tip{position:absolute;left:0;top:23px;width:240px;white-space:normal;padding:10px 12px;border-radius:14px;background:var(--solid);color:var(--fg);border:1px solid var(--ac);box-shadow:0 10px 28px rgba(0,0,0,.45);transform:translateY(-6px);font-size:12px;line-height:1.35;opacity:0;pointer-events:none;transition:opacity .2s,transform .2s;z-index:5}
.i:hover .tip,.i:has(:focus-visible) .tip{opacity:1;transform:none;transition-delay:.25s}
section:nth-child(4n):not(.ag section) .tip{left:auto;right:0}
.app{height:40px;padding:0 4px;border-radius:12px;transition:background .2s}
.app:hover{background:var(--card)}
.app .tip{top:41px}
section:nth-child(4n):not(.ag section) .tip{left:auto;right:0}
.card{height:44px;gap:9px;padding:0 10px;border:1px solid;border-radius:12px;transition:background .2s,border-color .2s,transform .2s}
.card:hover{transform:translateY(-1px);border-color:var(--ac)!important}
.card:focus-within{outline:2px solid var(--hd)}
.card .tip{top:47px;left:0;right:auto}
.card:nth-of-type(4n) .tip{left:auto;right:0}
.i:hover,.i:focus-within{z-index:30}
@keyframes load{from{width:0}to{width:100%}}
html,body{width:100%;height:100%;overflow:hidden}
*{scrollbar-width:thin;scrollbar-color:rgba(128,140,170,.4) transparent}
</style>
<link rel="icon" type="image/svg+xml" href="data:image/svg+xml,%3Csvg%20xmlns%3D%22http%3A//www.w3.org/2000/svg%22%20viewBox%3D%220%200%2024%2024%22%20fill%3D%22none%22%20stroke%3D%22%234cc2ff%22%20stroke-width%3D%222.2%22%20stroke-linecap%3D%22round%22%3E%3Cpath%20d%3D%22M20%204C11%203%206%209%206%2017c8%200%2014-4%2014-13zM3%2021L15%209M9%2015h6%22/%3E%3C/svg%3E"><style>span:has(>img[data-ok]){background:transparent!important;color:transparent!important}.vid{transition:transform .22s ease,box-shadow .22s ease}.vid:hover,.vid:focus-visible{transform:scale(1.06);box-shadow:0 14px 34px rgba(0,0,0,.55);border-color:var(--ac)!important;position:relative;z-index:5}@media (prefers-reduced-motion:reduce){.vid{transition:none}}</style><style>.chip{padding:6px 16px;border:1px solid var(--line)}.vid .play{position:absolute;left:50%;top:50%;width:46px;height:46px;margin:-23px 0 0 -23px;border-radius:50%;background:rgba(0,120,212,.92);color:#fff;font-size:18px;display:flex;align-items:center;justify-content:center;opacity:0;transform:scale(.7);transition:.22s}.vid:hover .play,.vid:focus-visible .play{opacity:1;transform:none}</style><style>.orb{position:relative;width:120px;height:120px;display:flex;align-items:center;justify-content:center}.orb span{width:96px;height:96px;border-radius:50%;background:linear-gradient(145deg,#2b9bf0,#004a86);display:flex;align-items:center;justify-content:center;box-shadow:0 12px 34px rgba(0,120,212,.45);animation:float 3.5s ease-in-out infinite}.orb i{position:absolute;inset:10px;border-radius:50%;border:2px solid #2b9bf0;opacity:0;animation:ring 3s ease-out infinite}.orb i+i{animation-delay:1.5s}.orb.busy i{animation-duration:1.4s}.orb.busy i+i{animation-delay:.7s}@keyframes ring{0%{transform:scale(.85);opacity:.8}100%{transform:scale(1.45);opacity:0}}@keyframes float{50%{transform:translateY(-5px)}}button.go{height:48px;padding:0 40px;font-size:16px;font-weight:700;background:var(--ac);color:#fff;box-shadow:0 8px 24px rgba(0,120,212,.45);transition:transform .2s}button.go:hover{background:var(--ac);transform:scale(1.05)}.tile{padding:12px 14px;border-radius:16px;background:var(--card);border:1px solid var(--line);text-align:left;animation:f0 .5s ease backwards}.slide{width:40%;height:100%;border-radius:9px;background:var(--ac);animation:slide 1.3s ease-in-out infinite}@keyframes slide{0%{transform:translateX(-100%)}100%{transform:translateX(250%)}}.pulse{padding:5px 12px;border-radius:99px;border:1px solid var(--line);font-size:12px;animation:pulse 2.4s ease-in-out infinite}@keyframes pulse{0%,60%,100%{background:transparent;color:var(--mut)}30%{background:var(--ac);color:#fff}}</style><style>.hero{display:flex;align-items:center;gap:16px;flex-wrap:wrap;padding:18px 20px;border-radius:22px;background:linear-gradient(120deg,#0078d4,#00386b);color:#fff}.box{padding:14px 16px;border-radius:20px;background:var(--card);border:1px solid var(--line)}.lift{transition:transform .2s,border-color .2s}.lift:hover{transform:translateY(-3px);border-color:var(--ac)}</style><style>[style*="background:var(--ac)"],button.go,.slide,.vid .play,.orb span{background-image:linear-gradient(120deg,#0078d4,#00386b)!important}</style></head><body><div id="root"></div>
<template id="tpl">
<div class="{{theme}}" style="position:relative;width:100%;height:100vh;overflow:hidden;box-sizing:border-box;display:flex;gap:10px;padding:10px;background:var(--bg);color:var(--fg);font-family:Figtree,'Segoe UI',sans-serif;font-size:13px">
<nav style="width:{{navW}};flex:none;box-sizing:border-box;overflow:hidden;border-radius:20px;background:var(--card);padding:12px 8px;display:flex;flex-direction:column;gap:8px;transition:width .35s cubic-bezier(.4,0,.2,1)">
<div style="display:flex;align-items:center;gap:6px;height:30px;padding:0 8px;font-size:22px;font-weight:800;white-space:nowrap"><svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="var(--hd)" stroke-width="1.8" stroke-linecap="round" aria-hidden="true" style="vertical-align:-2px;flex:none"><path d="M20 4C11 3 6 9 6 17c8 0 14-4 14-13zM3 21L15 9M9 15h6"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">Lighter</span></div>
<button aria-label="{{navLabel}}" onClick="{{navToggle}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 6h16M4 12h16M4 18h16"/></svg></button>
<button onClick="{{goSys}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{sBg}};color:{{sFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M3 4h18v12H3zM8 20h8M12 16v4"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{sName}}</span></button><button onClick="{{goOpt}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{optBg}};color:{{optFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M13 2L4 14h7l-1 8 9-12h-7z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{optName}}</span></button><button onClick="{{goCare}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{cBg}};color:{{cFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="flex:none"><path d="M14 6a4 4 0 0 0-5 5l-6 6 4 4 6-6a4 4 0 0 0 5-5l-3 3-3-1-1-3z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{cName}}</span></button>
<button onClick="{{goApps}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{aBg}};color:{{aFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{aName}}</span></button><button onClick="{{goBench}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{bBg}};color:{{bFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 18a8 8 0 1 1 16 0M12 18l4-5"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{bName}}</span></button><button onClick="{{goGuide}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{gBg}};color:{{gFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 5h6l2 2 2-2h6v14h-6l-2 2-2-2H4zM12 7v14"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{gName}}</span></button>
</nav>
<main style="flex:1;min-width:0;min-height:0;display:flex;flex-direction:column;gap:8px">
<div style="display:flex;gap:8px">
<input aria-label="{{search}}" placeholder="{{search}}" value="{{q}}" onChange="{{type}}" style="flex:1;height:30px;border-radius:99px;border:1px solid var(--line);background:var(--card);color:var(--fg);padding:0 14px;font:inherit">
<div style="position:relative"><button aria-label="Dil" onClick="{{langToggle}}" style="height:30px;display:flex;align-items:center;gap:6px;padding:0 10px;background:var(--card)"><img src="{{langIcon}}" alt="" width="20" height="14" style="border-radius:4px">▾</button><template data-if="{{langOpen}}"><div style="position:absolute;right:0;top:34px;z-index:9;background:var(--solid);border:1px solid var(--line);border-radius:14px;padding:4px;min-width:130px;display:flex;flex-direction:column"><template data-for="{{langs}}" data-as="o"><button onClick="{{o.pick}}" style="display:flex;align-items:center;gap:8px;padding:7px 10px;background:{{o.bg}};color:{{o.fg}}"><img src="{{o.icon}}" alt="" width="20" height="14" style="border-radius:4px">{{o.name}}</button></template></div></template></div>
<div style="position:relative"><button aria-label="Tema" onClick="{{themeToggle}}" style="height:30px;display:flex;align-items:center;gap:6px;padding:0 10px;background:var(--card)"><img src="{{themeIcon}}" alt="" width="20" height="14" style="border-radius:4px">▾</button><template data-if="{{themeOpen}}"><div style="position:absolute;right:0;top:34px;z-index:9;background:var(--solid);border:1px solid var(--line);border-radius:14px;padding:4px;min-width:130px;display:flex;flex-direction:column"><template data-for="{{themes}}" data-as="o"><button onClick="{{o.pick}}" style="display:flex;align-items:center;gap:8px;padding:7px 10px;background:{{o.bg}};color:{{o.fg}}"><img src="{{o.icon}}" alt="" width="20" height="14" style="border-radius:4px">{{o.name}}</button></template></div></template></div>
</div>
<template data-if="{{isOpt}}"><div style="display:contents">
<label style="display:flex;align-items:center;gap:10px;padding:8px 14px;border-radius:14px;background:var(--card);border:1px solid var(--ac);cursor:pointer"><input type="checkbox" checked="{{rp}}" onChange="{{rpToggle}}"><span><b style="display:block">{{rpT}}</b><span style="font-size:12px;color:var(--mut)">{{rpD}}</span></span></label>
<div style="display:flex;gap:6px;align-items:center"><span style="color:var(--mut);margin-right:4px">{{rec}}</span>
<template data-for="{{presets}}" data-as="p"><button onClick="{{p.pick}}" style="flex:1;height:28px;border:1px solid var(--line)">{{p.name}}{{p.warn}}</button></template></div>
<div style="flex:1;display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:8px;align-content:start;min-height:0;overflow:auto;padding-bottom:60px;animation:{{anim}}">
<template data-for="{{groups}}" data-as="g"><section style="background:var(--card);border-radius:16px;padding:8px 10px"><div style="font-weight:800;color:var(--hd);padding-bottom:4px">{{g.name}}</div>
<template data-for="{{g.items}}" data-as="r"><label class="i"><input type="checkbox" checked="{{r.on}}" onChange="{{r.toggle}}"><span style="overflow:hidden;text-overflow:ellipsis;color:{{r.color}}">{{r.t}}</span><template data-if="{{r.perm}}"><span role="img" aria-label="{{r.permT}}" title="{{r.permT}}" style="flex:none;margin-left:auto;display:grid;place-items:center;width:20px;height:20px;border-radius:50%;color:var(--warn);border:1px solid var(--line);background:var(--card)"><svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 11h12v9H6zM9 11V8a3 3 0 0 1 6 0v3"></path></svg></span></template><span class="tip">{{r.d}}<template data-if="{{r.perm}}"><br><b style="color:var(--warn)">{{r.permT}}</b></template></span></label></template></section></template>
</div>
<div style="display:flex;gap:8px;align-items:center">
<div style="flex:1;color:var(--mut)">{{count}}</div>
<button onClick="{{clear}}" style="height:34px;padding:0 14px">{{clearT}}</button>
<button style="height:34px;padding:0 18px;border:1px solid var(--line)" onClick="{{doUndo}}">{{undo}}</button>
<button style="height:34px;padding:0 22px;background:var(--ac);color:var(--on);font-weight:600" onClick="{{doApply}}">{{apply}}</button>
</div>
</div></template>
<template data-if="{{isApps}}"><div style="display:flex;gap:6px;flex-wrap:wrap"><template data-for="{{chips}}" data-as="c"><button onClick="{{c.pick}}" style="padding:4px 12px;border:1px solid var(--line);background:{{c.bg}};color:{{c.fg}}">{{c.name}}</button></template></div>
<div class="ag" style="flex:1;min-height:0;overflow:auto;padding-bottom:110px;animation:{{anim}}">
<template data-for="{{appGroups}}" data-as="g"><section><button onClick="{{g.fold}}" style="padding:4px 8px;margin:4px 0;font-weight:800;font-size:14px;color:var(--hd)">{{g.name}}</button>
<div style="display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:6px"><template data-for="{{g.shown}}" data-as="r"><label class="i card" style="border-color:{{r.bd}};background:{{r.bg}}"><input type="checkbox" checked="{{r.on}}" onChange="{{r.toggle}}" style="position:absolute;opacity:0"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:{{r.hue}};color:#fff;font-weight:800;text-align:center;line-height:26px;position:relative">{{r.l}}<template data-if="{{r.icon}}"><img src="{{r.icon}}" data-alt="{{r.alt}}" alt="" referrerpolicy="no-referrer" style="position:absolute;inset:0;width:26px;height:26px;border-radius:6px;object-fit:contain"></template></span><span style="overflow:hidden;text-overflow:ellipsis;font-weight:600">{{r.t}}</span><span class="tip"><b>{{r.d}}</b><br>{{r.tags}}<br>{{r.lic}}<br>{{r.arch}}</span></label></template></div></section></template></div>
<div style="display:flex;justify-content:flex-end;align-items:center;gap:8px"><span style="flex:1;color:var(--mut);font-size:12px">{{umsg}}</span><button onClick="{{appClear}}" style="height:34px;padding:0 14px">{{clearT}}</button><button style="height:34px;padding:0 22px;background:var(--ac);color:var(--on);font-weight:600" onClick="{{doInstall}}">{{install}}</button><button onClick="{{update}}" style="height:34px;padding:0 22px;border:1px solid var(--ac);font-weight:600">{{updateT}}</button></div></template>
<template data-if="{{isSys}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:10px;animation:{{anim}}">
<template data-if="{{done}}"><div style="flex:none;display:flex;align-items:center;gap:12px"><h1 style="flex:1;margin:0;font-size:22px">{{sysT}}</h1><button onClick="{{scan}}" style="height:36px;padding:0 22px;border:1px solid var(--ac)">{{againT}}</button></div></template>
<template data-if="{{idle}}"><div style="margin:auto;width:100%;max-width:720px;display:flex;flex-direction:column;align-items:center;gap:16px;text-align:center;padding:10px 0">
<div class="orb"><i></i><i></i><span><svg width="46" height="46" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 4h18v12H3zM8 20h8M12 16v4M6 11h3l2-4 3 7 2-3h2"/></svg></span></div>
<div><h1 style="margin:0;font-size:28px">{{sysT}}</h1><p style="margin:8px auto 0;max-width:460px;color:var(--mut);line-height:1.55">{{heroT}}</p></div>
<button class="go" onClick="{{scan}}">{{scanT}}</button>
<div style="width:100%;display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin-top:6px"><template data-for="{{tiles}}" data-as="t"><div class="tile" style="animation-delay:{{t.d}}"><b style="display:block;color:var(--hd)">{{t.h}}</b><span style="font-size:12px;color:var(--mut)">{{t.t}}</span></div></template></div>
</div></template>
<template data-if="{{scanning}}"><div role="status" style="margin:auto;display:flex;flex-direction:column;align-items:center;gap:16px;text-align:center">
<div class="orb busy"><i></i><i></i><span><svg width="46" height="46" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" aria-hidden="true"><path d="M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM16 16l4 4"/></svg></span></div>
<b style="font-size:18px">{{wait}}</b>
<div style="width:280px;height:6px;border-radius:9px;background:var(--line);overflow:hidden"><div class="slide"></div></div>
<div style="display:flex;gap:8px;flex-wrap:wrap;justify-content:center;max-width:520px"><template data-for="{{tiles}}" data-as="t"><span class="pulse" style="animation-delay:{{t.d}}">{{t.h}}</span></template></div>
</div></template>
<template data-if="{{done}}"><div style="flex:none;display:flex;flex-direction:column;gap:12px;padding:0 4px 14px;animation:f0 .4s ease">
<div class="hero"><div style="flex:1;min-width:220px"><b style="font-size:18px;display:block">{{recT}}</b><div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:10px"><template data-for="{{specs}}" data-as="x"><span style="padding:4px 12px;border-radius:99px;background:rgba(255,255,255,.14);font-size:12px">{{x}}</span></template></div></div><button onClick="{{useRec}}" style="height:40px;padding:0 24px;background:#fff;color:#004a86;font-weight:700">{{useT}}</button></div>
<section class="box" style="border-color:var(--ac)"><div style="display:flex;align-items:center;gap:12px"><div style="flex:1"><b style="font-size:16px">{{stT}}</b><div style="color:var(--mut);font-size:12px">{{stHint}}</div></div><button onClick="{{stGo}}" style="height:34px;padding:0 20px;background:var(--ac);color:var(--on);font-weight:600">{{stGoT}}</button></div>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));column-gap:28px;margin-top:8px"><template data-for="{{stTop}}" data-as="a"><div style="display:flex;align-items:center;gap:10px;padding:8px 0;border-top:1px solid var(--line)"><span aria-hidden="true" style="flex:none;width:8px;height:8px;border-radius:50%;background:{{a.ic}}"></span><span style="flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">{{a.name}}</span><span style="color:{{a.ic}};font-size:12px">{{a.impact}}</span><span style="color:var(--mut);font-size:12px;width:62px;text-align:right">{{a.ram}}</span></div></template></div></section>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:12px"><template data-for="{{rings}}" data-as="t"><div class="box" style="display:flex;align-items:center;gap:14px"><div style="flex:none;width:68px;height:68px;border-radius:50%;background:conic-gradient({{t.g}} {{t.v}},var(--line) 0);display:flex;align-items:center;justify-content:center"><b style="width:52px;height:52px;border-radius:50%;background:var(--solid);display:flex;align-items:center;justify-content:center;font-size:15px">{{t.v}}</b></div><span style="color:var(--mut)">{{t.k}}</span></div></template></div>
<template data-if="{{full}}"><div class="box" style="display:flex;align-items:center;gap:12px;border-color:#e8890c"><span style="flex:1">⚠ {{fullT}}</span><button onClick="{{goCare}}" style="padding:6px 16px;border:1px solid var(--ac)">{{cName}}</button></div></template>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:12px"><template data-for="{{others}}" data-as="c"><section class="box lift"><div style="display:flex;align-items:center;gap:10px;margin-bottom:6px"><span style="flex:none;width:34px;height:34px;border-radius:12px;background:var(--ac);color:#fff;display:flex;align-items:center;justify-content:center"><svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{{c.ic}}"/></svg></span><b style="font-size:14px">{{c.name}}</b></div><template data-for="{{c.rows}}" data-as="r"><div style="display:flex;justify-content:space-between;gap:12px;padding:7px 0;border-top:1px solid var(--line)"><span style="color:var(--mut);min-width:0;overflow:hidden;text-overflow:ellipsis">{{r.k}}</span><span style="text-align:right;font-weight:600;color:{{r.fg}}">{{r.v}}</span></div></template></section></template></div>
</div></template>
</div></template>
<template data-if="{{isStart}}"><div style="flex:1;min-height:0;display:flex;flex-direction:column;gap:8px;animation:{{anim}}">
<div style="display:flex;align-items:center;gap:10px"><button onClick="{{back}}" style="height:32px;padding:0 14px;border:1px solid var(--line)">← {{backT}}</button><div><h1 style="margin:0;font-size:20px">{{stT}}</h1><div style="color:var(--mut);font-size:12px">{{stSum}}</div></div></div>
<div style="flex:1;min-height:0;overflow:auto;background:var(--card);border:1px solid var(--line);border-radius:18px">
<div style="display:grid;grid-template-columns:minmax(0,1fr) 60px 40px 60px 100px 310px;gap:8px;padding:10px 14px;color:var(--mut);border-bottom:1px solid var(--line)"><template data-for="{{stH}}" data-as="h"><span>{{h}}</span></template><span></span></div>
<template data-for="{{stApps}}" data-as="a"><div style="display:grid;grid-template-columns:minmax(0,1fr) 60px 40px 60px 100px 310px;gap:8px;align-items:center;padding:7px 14px;border-bottom:1px solid var(--line)">
<span style="display:flex;align-items:center;gap:8px;min-width:0"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:var(--ac);color:#fff;font-weight:800;text-align:center;line-height:26px">{{a.l}}</span><span style="min-width:0"><b style="display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{{a.name}}</b><span style="font-size:11px;color:var(--mut)">{{a.pub}}</span></span></span>
<b style="color:{{a.ic}}">{{a.impact}}</b><span>{{a.cpu}}</span><span>{{a.ram}}</span><span style="font-size:12px">{{a.status}}</span>
<span style="display:flex;gap:6px;justify-content:flex-end"><template data-if="{{a.canStop}}"><button onClick="{{a.stop}}" style="padding:4px 10px;border:1px solid var(--line)">{{a.stopT}}</button></template><template data-if="{{a.canEco}}"><button onClick="{{a.eco}}" style="padding:4px 8px;border:1px solid var(--ac);font-size:11px;white-space:nowrap">{{a.ecoT}}</button></template><template data-if="{{a.canToggleStartup}}"><button onClick="{{a.startup}}" style="padding:4px 8px;border:1px solid var(--warn);font-size:11px;white-space:nowrap">{{a.startupT}}</button></template></span></div></template></div></div></template>
<template data-if="{{searching}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:6px"><div role="status" style="color:var(--mut)">{{foundT}}</div>
<template data-if="{{none}}"><div>{{noneT}}</div></template>
<template data-for="{{found}}" data-as="f"><div style="display:flex;align-items:center;gap:10px;padding:7px 14px;border-radius:14px;background:var(--card)"><template data-if="{{f.box}}"><input type="checkbox" aria-label="{{f.t}}" checked="{{f.on}}" onChange="{{f.toggle}}"></template><span style="flex:1;min-width:0"><b style="display:block">{{f.t}}</b><span style="font-size:11px;color:var(--mut)">{{f.where}}</span></span><button onClick="{{f.open}}" style="padding:4px 14px;border:1px solid var(--line)">{{openT}} →</button></div></template></div></template>
<template data-if="{{isBench}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:10px"><style>.bw{width:100%;max-width:780px;margin:0 auto;display:flex;flex-direction:column;gap:14px;padding:0 6px 16px;box-sizing:border-box}.bp{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px}.bp button{display:flex;flex-direction:column;align-items:center;gap:6px;padding:18px 8px;border:1px solid var(--line);border-radius:20px;font-size:16px;cursor:pointer;transition:transform .25s ease,border-color .32s ease,background-color .32s ease,color .32s ease,box-shadow .32s ease}.bp button:hover{transform:translateY(-2px);border-color:var(--hd)}.bp small{font-size:12px;opacity:.8}.bc{box-shadow:inset 0 1px 0 var(--line);background:var(--card);border:1px solid var(--line);border-radius:18px;padding:18px 20px}
@keyframes benchFadeA{0%{opacity:0;transform:translate3d(0,12px,0) scale(.992);filter:blur(1.5px)}65%{opacity:.88;filter:blur(.35px)}100%{opacity:1;transform:translate3d(0,0,0) scale(1);filter:blur(0)}}
@keyframes benchFadeB{0%{opacity:0;transform:translate3d(0,12px,0) scale(.992);filter:blur(1.5px)}65%{opacity:.88;filter:blur(.35px)}100%{opacity:1;transform:translate3d(0,0,0) scale(1);filter:blur(0)}}
.bench-fade-a,.bench-fade-b{will-change:opacity,transform,filter;animation-duration:.58s;animation-timing-function:cubic-bezier(.22,1,.36,1);animation-fill-mode:both}
.bench-fade-a{animation-name:benchFadeA}
.bench-fade-b{animation-name:benchFadeB}
.bench-intro{display:flex;flex-direction:column;gap:7px;padding:2px 2px 5px}
.bench-eyebrow{font-size:10px;font-weight:800;letter-spacing:.13em;text-transform:uppercase;color:var(--hd)}
.bench-intro h2{margin:0;font-size:21px;line-height:1.25;font-weight:750;color:var(--fg)}
.bench-intro p{margin:0;max-width:680px;color:var(--mut);font-size:13px;line-height:1.6}
.bench-help{display:block;color:var(--mut);font-size:11px;line-height:1.45;margin-top:1px}
.bench-note-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:10px}
.bench-note{padding:12px 14px;border:1px solid var(--line);border-radius:13px;background:var(--solid);display:flex;flex-direction:column;gap:5px}
.bench-note b{font-size:12px;color:var(--hd)}.bench-note b.bench-eyebrow{font-size:10px;line-height:1.4;font-weight:800;letter-spacing:.13em;text-transform:uppercase;color:var(--hd)}
.bench-note span{font-size:12px;line-height:1.5;color:var(--mut)}
@media (prefers-reduced-motion:reduce){.bench-fade-a,.bench-fade-b{animation:none!important;filter:none!important;transform:none!important}}.bf{height:40px;border-radius:12px;border:1px solid var(--line);background:var(--solid);color:var(--fg);padding:0 12px;font:inherit;width:100%;box-sizing:border-box}.bn{flex:none;width:28px;height:28px;border-radius:50%;display:grid;place-items:center;font-weight:700;border:2px solid var(--line);box-sizing:border-box;transition:background-color .42s ease,border-color .42s ease,color .42s ease}</style><div class="bw">
<h1 style="margin:0;font-size:28px">Benchmark</h1>
<div class="bp"><template data-for="{{parts}}" data-as="p"><button onClick="{{p.pick}}" aria-pressed="{{p.on}}" style="background:{{p.bg}};color:{{p.fg}}"><svg width="34" height="34" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{{p.icon}}"></path></svg><b>{{p.name}}</b><small>{{p.time}}</small></button></template></div>
<div style="display:flex;padding:4px 0"><template data-for="{{steps}}" data-as="t"><div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12px;position:relative"><div style="position:absolute;top:13px;left:0;right:0;height:2px;background:{{t.c}};transition:background-color .42s ease"></div><span class="bn" style="position:relative;background:{{t.bg}};border-color:{{t.c}};color:{{t.fg}}">{{t.n}}</span><span>{{t.name}}</span></div></template></div>
<template data-if="{{s0}}"><div style="display:flex;flex-direction:column;gap:16px" class="bc bench-stage {{benchFx}}">
<div class="bench-intro"><span class="bench-eyebrow">{{introEyebrow}}</span><p>{{introDesc}}</p></div>
<template data-if="{{isCpu}}"><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:14px;align-items:start"><div style="position:relative;display:flex;flex-direction:column;gap:6px"><span class="bench-eyebrow">{{sockT}}</span><button onClick="{{sockToggle}}" aria-expanded="{{sockOpen}}" style="display:flex;justify-content:space-between;align-items:center;gap:8px;height:42px;padding:0 18px;border-radius:99px;border:1px solid var(--line);background:var(--solid);color:var(--fg);cursor:pointer;text-align:left"><span>{{sock}}</span><span aria-hidden="true">{{sockArrow}}</span></button><small class="bench-help">{{sockHelp}}</small><template data-if="{{sockOpen}}"><div style="position:absolute;top:100%;left:0;right:0;z-index:20;margin-top:6px;padding:6px;max-height:260px;overflow:auto;border-radius:18px;border:1px solid var(--line);background:var(--solid);box-shadow:0 12px 32px rgba(0,0,0,.35);display:flex;flex-direction:column;gap:2px"><template data-for="{{sockList}}" data-as="o"><button onClick="{{o.pick}}" style="flex:none;padding:9px 14px;border:0;border-radius:99px;text-align:left;cursor:pointer;background:{{o.bg}};color:{{o.fg}}">{{o.name}}</button></template></div></template></div><div style="position:relative;display:flex;flex-direction:column;gap:6px"><span class="bench-eyebrow">{{modelT}}</span><button onClick="{{modelToggle}}" aria-expanded="{{modelOpen}}" style="display:flex;justify-content:space-between;align-items:center;gap:8px;height:42px;padding:0 18px;border-radius:99px;border:1px solid var(--line);background:var(--solid);color:var(--fg);cursor:pointer;text-align:left"><span>{{modelLabel}}</span><span aria-hidden="true">{{modelArrow}}</span></button><small class="bench-help">{{modelHelp}}</small><template data-if="{{modelOpen}}"><div style="position:absolute;top:100%;left:0;right:0;z-index:20;margin-top:6px;padding:6px;max-height:260px;overflow:auto;border-radius:18px;border:1px solid var(--line);background:var(--solid);box-shadow:0 12px 32px rgba(0,0,0,.35);display:flex;flex-direction:column;gap:2px"><template data-for="{{modelList}}" data-as="o"><button onClick="{{o.pick}}" style="flex:none;padding:9px 14px;border:0;border-radius:99px;text-align:left;cursor:pointer;background:{{o.bg}};color:{{o.fg}}">{{o.name}}</button></template></div></template></div></div></template>
<template data-if="{{isRam}}"><div class="bench-note-grid"><div class="bench-note"><b class="bench-eyebrow">{{ramPerfTitle}}</b><span>{{ramPerfDesc}}</span></div><div class="bench-note"><b class="bench-eyebrow">{{ramStabilityTitle}}</b><span>{{ramStabilityDesc}}</span></div></div></template>
<template data-if="{{isSsd}}"><div style="display:flex;flex-direction:column;gap:8px"><span class="bench-eyebrow">{{specHeading}}</span><span class="bench-help">{{specT}}</span><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:10px"><template data-for="{{spec}}" data-as="q"><label style="flex:1;display:flex;flex-direction:column;gap:3px;font-size:12px">{{q.name}}<input value="{{q.v}}" onChange="{{q.set}}" class="bf"></label></template></div></div></template>
<template data-for="{{tools}}" data-as="d"><div style="display:flex;align-items:center;gap:14px;border-top:1px solid var(--line);padding-top:14px"><span aria-hidden="true" style="width:40px;height:40px;border-radius:12px;display:grid;place-items:center;background:var(--solid);border:1px solid var(--line);color:var(--hd);font-weight:800;font-size:17px;position:relative;flex:none">{{d.ini}}<img src="{{d.icon}}" data-alt="{{d.alt}}" alt="" referrerpolicy="no-referrer" style="position:absolute;inset:0;margin:auto;width:28px;height:28px;border-radius:6px;object-fit:contain;background:var(--solid)"></span><span style="flex:1;min-width:0;display:flex;flex-direction:column;gap:2px"><b>{{d.name}}</b><small style="color:var(--mut);font-size:11px">{{d.role}}</small></span><button onClick="{{d.get}}" style="padding:8px 18px;border:0;border-radius:99px;background:var(--ac);color:var(--on)">{{d.label}}</button><a href="{{d.url}}" target="_blank" rel="noopener" style="color:var(--hd)">{{siteT}} ↗</a></div></template></div></template>
<template data-if="{{s1}}"><div class="bc bench-stage {{benchFx}}"><b style="display:block;font-size:16px;padding-bottom:6px">{{timeT}}</b><template data-for="{{how}}" data-as="h"><div style="display:flex;gap:14px;align-items:center;padding-top:12px;line-height:1.5"><b class="bn" style="border-color:var(--ac);color:var(--hd)">{{h.n}}</b><span>{{h.t}}</span></div></template></div></template>
<template data-if="{{s2}}"><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:16px" class="bc bench-stage {{benchFx}}"><template data-for="{{ask}}" data-as="q"><label style="display:flex;flex-direction:column;gap:4px">{{q.name}}<input inputmode="decimal" value="{{q.v}}" onChange="{{q.set}}" class="bf"></label></template></div></template>
<template data-if="{{s3}}"><div class="bench-stage {{benchFx}}" style="display:flex;flex-direction:column;gap:8px"><b style="font-size:15px">{{who}}</b>
<div style="display:flex;gap:8px"><template data-for="{{sum}}" data-as="m"><div style="background:var(--card);border:1px solid var(--line);border-radius:18px;padding:16px;flex:1;display:flex;flex-direction:column;align-items:center;gap:6px"><span aria-hidden="true" style="flex:none;width:28px;height:28px;border-radius:50%;background:{{m.c}};color:#fff;font-weight:800;text-align:center;line-height:28px">{{m.i}}</span><b style="font-size:28px">{{m.n}}</b><span style="color:var(--mut)">{{m.name}}</span></div></template></div>
<template data-for="{{res}}" data-as="r"><div style="background:var(--card);border:1px solid var(--line);border-left:4px solid {{r.c}};border-radius:14px;padding:14px 16px;display:flex;gap:14px;align-items:flex-start"><span role="img" aria-label="{{r.tag}}" style="flex:none;width:28px;height:28px;border-radius:50%;background:{{r.c}};color:#fff;font-weight:800;text-align:center;line-height:28px">{{r.i}}</span><div style="line-height:1.5"><b style="display:block;font-size:14px">{{r.h}}</b><div>{{r.t}}</div><template data-for="{{r.tips}}" data-as="p"><div style="color:var(--mut)">→ {{p}}</div></template></div></div></template></div></template>
<div style="display:flex;justify-content:space-between;align-items:center;gap:8px"><template data-if="{{showPrev}}"><button onClick="{{prev}}" style="height:40px;padding:0 24px;border-radius:99px;border:1px solid var(--line)">{{prevT}}</button></template><span style="color:var(--warn);font-size:12px;flex:1">{{bmsg}}</span><button onClick="{{next}}" style="height:40px;padding:0 28px;border:0;border-radius:99px;background:var(--ac);color:var(--on);font-weight:600">{{nextT}}</button></div>
</div></div></template>
<template data-if="{{isCare}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:12px;padding:0 6px 16px;animation:{{anim}}">
<div style="flex:none"><h1 style="margin:0;font-size:24px">{{cTitle}}</h1><div style="color:var(--mut)">{{cSub}}</div></div>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px"><template data-for="{{cStats}}" data-as="t"><div style="background:var(--card);border:1px solid var(--line);border-radius:18px;padding:12px 14px"><span style="color:var(--mut)">{{t.k}}</span><b style="display:block;font-size:20px">{{t.v}}</b></div></template></div>
<div style="flex:none;height:8px;border-radius:9px;background:var(--line);overflow:hidden"><div style="height:100%;width:{{cUsed}};background:var(--ac)"></div></div>
<div style="flex:none;display:flex;align-items:center;gap:8px;flex-wrap:wrap"><b style="flex:1;font-size:16px">{{cCleanT}}</b><button onClick="{{cScan}}" style="height:34px;padding:0 16px;border:1px solid var(--line)">{{cScanT}}</button><button onClick="{{cGo}}" style="height:34px;padding:0 20px;background:var(--ac);color:var(--on);font-weight:600">{{cGoT}}</button></div>
<template data-for="{{cClean}}" data-as="c"><label style="flex:none;display:flex;align-items:center;gap:14px;padding:12px 16px;border-radius:16px;background:var(--card);border:1px solid {{c.bd}};cursor:pointer"><input type="checkbox" checked="{{c.on}}" onChange="{{c.toggle}}"><span style="flex:1"><span style="display:flex;align-items:center;gap:8px;flex-wrap:wrap"><b>{{c.name}}</b><template data-if="{{c.badge}}"><small style="padding:2px 7px;border-radius:8px;border:1px solid var(--warn);color:var(--warn);font-size:10px">{{c.badge}}</small></template></span><span style="color:var(--mut);font-size:12px">{{c.desc}}</span></span><b style="color:var(--hd);white-space:nowrap">{{c.size}}</b></label></template>
<b style="flex:none;font-size:16px;margin-top:6px">{{cToolT}}</b>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:10px"><template data-for="{{cTools}}" data-as="c"><div style="display:flex;flex-direction:column;gap:8px;padding:14px;border-radius:16px;background:var(--card);border:1px solid var(--line)"><b>{{c.name}}</b><span style="flex:1;color:var(--mut);font-size:12px">{{c.desc}}</span><button onClick="{{c.run}}" style="align-self:flex-start;padding:6px 16px;border:1px solid var(--ac)">{{cRunT}}</button></div></template></div>
</div></template>
<template data-if="{{isGuide}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:12px;padding:0 6px 16px;animation:{{anim}}">
<div style="flex:none;display:flex;align-items:center;gap:8px;flex-wrap:wrap"><div style="flex:1;min-width:180px"><h1 style="margin:0;font-size:24px">{{gName}}</h1><div style="color:var(--mut)">{{gSub}}</div></div><template data-for="{{gchips}}" data-as="c"><button class="chip" onClick="{{c.pick}}" style="background:{{c.bg}};color:{{c.fg}}">{{c.name}}</button></template></div>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:12px;padding:4px"><template data-for="{{vids}}" data-as="v"><button class="vid" onClick="{{v.pick}}" style="display:flex;flex-direction:column;text-align:left;padding:0;overflow:hidden;border-radius:18px;border:1px solid var(--line);background:var(--card)"><span style="display:block;width:100%;position:relative;aspect-ratio:16/9;background:{{v.hue}}"><img src="{{v.img}}" alt="" style="display:block;width:100%;height:100%;object-fit:cover"><span class="play" aria-hidden="true">▶</span></span><span style="display:flex;flex-direction:column;gap:6px;padding:10px 12px 12px;flex:1"><b style="font-size:13.5px;line-height:1.35;flex:1">{{v.name}}</b><span style="display:flex;justify-content:space-between;gap:8px;font-size:11px"><span style="color:var(--mut)">{{v.ch}}</span></span></span></button></template></div>
</div></template>
</main>
<template data-if="{{modal}}"><div style="position:absolute;inset:0;z-index:20;background:rgba(0,0,0,.6);display:flex;align-items:center;justify-content:center;animation:f0 .25s ease">
<div role="dialog" aria-label="{{mT}}" style="width:560px;background:var(--solid);border:1px solid var(--line);border-radius:24px;padding:22px;display:flex;flex-direction:column;gap:12px;box-shadow:0 24px 60px rgba(0,0,0,.5);animation:f1 .3s ease">
<h2 style="margin:0;font-size:20px">{{mT}}</h2>
<div style="display:flex;gap:10px"><div style="flex:1;min-width:0;background:var(--card);border-radius:14px;padding:10px;overflow:auto;max-height:230px;line-height:1.7"><b style="color:var(--hd)">{{addT}}</b><template data-for="{{adds}}" data-as="x"><div>{{x.t}}</div></template></div><div style="flex:1;min-width:0;background:var(--card);border-radius:14px;padding:10px;overflow:auto;max-height:230px;line-height:1.7"><b style="color:var(--mut)">{{delT}}</b><template data-for="{{dels}}" data-as="x"><div>{{x.t}}</div></template></div></div>
<template data-if="{{warn}}"><div style="border:1px solid var(--warn);border-radius:14px;padding:10px;line-height:1.45;max-height:100px;overflow:auto"><b style="color:var(--warn)">⚠ {{warnT}}</b><div>{{warnList}}</div><div style="color:var(--mut)">{{warnD}}</div></div></template>
<div style="display:flex;justify-content:flex-end;gap:8px"><button onClick="{{close}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{no}}</button><button onClick="{{confirm}}" style="height:36px;padding:0 24px;background:var(--ac);color:var(--on);font-weight:600">{{ok}}</button></div>
</div></div></template>
<template data-if="{{vOpen}}"><div style="position:fixed;inset:0;z-index:45;background:rgba(0,0,0,.7);display:flex;align-items:center;justify-content:center;padding:16px;box-sizing:border-box"><div role="dialog" aria-label="{{vName}}" style="width:700px;max-width:100%;max-height:100%;overflow:auto;background:var(--solid);border:1px solid var(--ac);border-radius:24px;animation:f0 .3s ease"><a href="{{vUrl}}" target="_blank" rel="noopener" style="display:block;position:relative"><img src="{{vImg}}" alt="" style="display:block;width:100%;aspect-ratio:16/9;object-fit:cover"><span style="position:absolute;inset:0;display:flex;align-items:center;justify-content:center;font-size:54px;color:#fff;text-shadow:0 2px 12px #000">▶</span></a><div style="padding:16px 22px;line-height:1.6"><h2 style="margin:0;font-size:20px">{{vName}}</h2><div style="color:var(--mut)">{{vCh}}</div><p style="margin:14px 0;padding:12px 16px;border-radius:16px;background:var(--card);border-left:4px solid var(--ac);font-size:15px">{{vIntro}}</p><template data-if="{{vHas}}"><b style="color:var(--hd)">Videoda neler var?</b><template data-for="{{vParts}}" data-as="q"><div style="display:flex;gap:12px;margin-top:10px;padding:10px 12px;border-radius:14px;background:var(--card)"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:var(--ac);color:var(--on);font-weight:800;display:flex;align-items:center;justify-content:center">{{q.n}}</span><div><b style="display:block">{{q.h}}</b><span style="color:var(--mut)">{{q.t}}</span></div></div></template></template><template data-if="{{vHasNote}}"><div style="margin-top:12px;padding:10px 14px;border-radius:14px;border:1px solid #e8890c">⚠ {{vNote}}</div></template><p style="margin:12px 0 0;word-break:break-all"><a href="{{vUrl}}" target="_blank" rel="noopener" style="color:var(--hd)">{{vUrl}}</a></p><div style="display:flex;justify-content:flex-end;gap:8px;margin-top:14px"><button onClick="{{vClose}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{vShut}}</button><a href="{{vUrl}}" target="_blank" rel="noopener" style="padding:8px 20px;border-radius:99px;background:var(--ac);color:var(--on);text-decoration:none">▶ {{vT}}</a></div></div></div></div></template><template data-if="{{dlg}}"><div style="position:absolute;inset:0;z-index:50;background:rgba(0,0,0,.6);display:flex;align-items:center;justify-content:center"><div role="dialog" aria-label="{{dT}}" style="width:460px;background:var(--solid);border:1px solid var(--line);border-radius:24px;padding:22px;animation:f0 .25s ease"><h2 style="margin:0 0 10px;font-size:19px">{{dT}}</h2><div style="white-space:pre-line;max-height:300px;overflow:auto;line-height:1.5">{{dX}}</div><div style="display:flex;justify-content:flex-end;gap:8px;margin-top:14px"><button onClick="{{dClose}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{dNo}}</button><template data-if="{{dAsk}}"><button onClick="{{dRun}}" style="height:36px;padding:0 22px;background:var(--ac);color:var(--on)">{{dYes}}</button></template></div></div></div></template></div></template>
<script>
class DCLogic { setState(o){ this.state={...this.state,...o}; schedule(); } }
let app, queued=false; const tpl=document.getElementById('tpl');
function schedule(){ if(!queued){ queued=true; queueMicrotask(draw); } }
const get=(s,p)=>p.trim().split('.').reduce((o,k)=>o==null?o:o[k],s);
const fill=(t,s)=>{ const one=t.match(/^\{\{([^}]*)\}\}$/); return one?get(s,one[1]):t.replace(/\{\{([^}]*)\}\}/g,(_,p)=>get(s,p)??''); };
function build(n,s,out){
  if(n.nodeType===3){ out.push({text:String(fill(n.nodeValue,s)??'')}); return; }
  if(n.nodeType!==1) return;
  if(n.localName==='template'){
    const kids=[...n.content.childNodes];
    if(n.dataset.for){ (get(s,n.dataset.for.slice(2,-2))||[]).forEach(x=>kids.forEach(k=>build(k,{...s,[n.dataset.as]:x},out))); }
    else if(fill(n.dataset.if,s)) kids.forEach(k=>build(k,s,out));
    return;
  }
  const v={tag:n.localName,ns:n.namespaceURI,attrs:{},ev:{},kids:[]};
  for(const a of n.attributes){ const val=fill(a.value,s);
    if(a.name.startsWith('on')) v.ev[a.name.slice(2)]=val;
    else if(a.name==='value'||a.name==='checked') v[a.name]=val;
    else if(val!=null && val!==false) v.attrs[a.name]=String(val); }
  n.childNodes.forEach(k=>build(k,s,v.kids)); out.push(v);
}
function make(v){ if(v.text!==undefined) return document.createTextNode(v.text); return document.createElementNS(v.ns,v.tag); }
function patch(parent,list){
  list.forEach((v,i)=>{ let el=parent.childNodes[i];
    const same=el && (v.text!==undefined ? el.nodeType===3 : el.localName===v.tag);
    if(!same){ const fresh=make(v); el?parent.replaceChild(fresh,el):parent.appendChild(fresh); el=fresh; }
    if(v.text!==undefined){ if(el.nodeValue!==v.text) el.nodeValue=v.text; return; }
    const prev=el._a||{}; el._a=v.attrs;
    for(const k in prev) if(!(k in v.attrs)) el.removeAttribute(k);
    for(const k in v.attrs) if(prev[k]!==v.attrs[k]){ el.setAttribute(k,v.attrs[k]); if(k==='src'){ el.style.visibility=''; el._tried=0; el.removeAttribute('data-ok'); } }
    el._h=v.ev; el._on=el._on||{};
    for(const e in v.ev){ const type=e==='change'&&el.localName==='input'&&el.type!=='checkbox'?'input':e;
      if(!el._on[type]){ el._on[type]=1; el.addEventListener(type,x=>el._h[e]&&el._h[e](x)); } }
    if(el.localName!=='textarea') patch(el,v.kids);
    if(v.value!==undefined && el.value!==String(v.value??'')) el.value=v.value??'';
    if(v.checked!==undefined) el.checked=!!v.checked;
  });
  while(parent.childNodes.length>list.length) parent.lastChild.remove();
}
function draw(){ queued=false; const vals=app.renderVals(), out=[]; tpl.content.childNodes.forEach(n=>build(n,vals,out)); patch(document.getElementById('root'),out); }
document.addEventListener('error',e=>{ const el=e.target; if(el.tagName!=='IMG') return;
  const alts=(el.getAttribute('data-alt')||'').split('|').filter(Boolean); const i=el._tried||0; if(i<alts.length){ el._tried=i+1; el.src=alts[i]; } else el.style.visibility='hidden'; },true);
document.addEventListener('load',e=>{ const el=e.target; if(el.tagName==='IMG'){ el.style.visibility=''; el.setAttribute('data-ok',''); } },true);


// TR|EN|RU|açıklama|ön ayar (m=minimal s=standart g=oyuncu a=dikkatli)
const G = [
['Gizlilik|Privacy|Приватность',['Reklam kimliğini kapat|Disable ad ID|Откл. рекламный ID|Uygulamaların seni reklam için tanımasını sağlayan kimliği kapatır. Reklam sayısı aynı kalır ama sana özel olmaz.~Disables your ad ID; ads stay but aren’t personal.~Отключает рекламный ID: реклама не персональная.|m','Telemetriyi azalt|Reduce telemetry|Меньше телеметрии|Windows Home/Pro’da zorunlu tanılama verileri kapatılamaz; bu ayar isteğe bağlı verileri azaltır.~Required diagnostic data cannot be disabled on Home/Pro; this reduces optional data.~Обязательные данные диагностики нельзя отключить в Home/Pro; настройка ограничивает необязательные данные.|m','Etkinlik geçmişi kapalı|No activity history|Без журнала действий|Açtığın dosya, site ve uygulamaların kaydını tutmayı durdurur.~Stops recording the files, sites and apps you open.~Не записывает открытые файлы, сайты и программы.|s','Konumu kapat|Disable location|Откл. геолокацию|Konum bilgisini kapatır. Harita, hava durumu ve cihaz bulma çalışmayabilir.~Turns off location; maps and weather may not work.~Отключает геолокацию; карты и погода могут не работать.|a','Başlat önerilerini gizle|Hide suggestions|Скрыть советы|Başlat menüsünde çıkan uygulama tavsiyelerini ve tanıtımları gizler.~Hides app suggestions in the Start menu.~Скрывает советы приложений в меню «Пуск».|m','Tüketici özelliklerini kapat|No consumer features|Без рекламных функций|Windows’un sen istemeden oyun ve uygulama yüklemesini engeller.~Stops Windows installing apps you didn’t ask for.~Windows не устанавливает приложения без спроса.|s','Windows AI kapalı|Disable Windows AI|Откл. ИИ Windows|Recall gibi yapay zekâ özelliklerini kapatır.~Turns off AI features such as Recall.~Отключает функции ИИ, например Recall.|a','Telemetri görevlerini kapat|No telemetry tasks|Откл. задачи телеметрии|Arka planda belirli saatlerde veri toplayan görevleri devre dışı bırakır.~Disables scheduled data collection tasks.~Отключает плановые задачи сбора данных.|s','İpucu ve reklamları kapat|No tips and ads|Без советов и рекламы|Kilit ekranı, bildirim ve Ayarlar’daki ipuçlarını ve reklamları gizler.~Hides tips and ads on lock screen and Settings.~Убирает советы и рекламу на экране блокировки и в параметрах.|m','Cihazımı bul kapalı|No Find My Device|Откл. поиск устройства|Kayıp cihazını haritada bulma özelliğini kapatır. Çalınırsa yerini göremezsin.~You can’t locate a lost or stolen device.~Потерянное устройство нельзя будет найти.|a','Ayar eşitlemeyi kapat|No settings sync|Без синхронизации|Tema ve tercihlerin diğer bilgisayarlarına aktarılmaz.~Preferences aren’t synced to your other PCs.~Настройки не переносятся на другие ПК.|a','Geri bildirim isteklerini kapat|No feedback prompts|Без запросов отзывов|Windows’un arada çıkan “bizi değerlendirin” sorularını durdurur.~Stops “rate us” prompts.~Отключает запросы отзывов.|s','Uygulama takibini kapat|No app tracking|Без слежки за запуском|Başlat menüsünün hangi uygulamayı ne sıklıkta açtığını izlemesini kapatır.~Stops tracking which apps you launch.~Не отслеживает запуск приложений.|s','Yazma verisi toplamayı kapat|No typing data|Без сбора ввода|Yazdıklarından ve el yazından kişisel sözlük oluşturulmasını durdurur.~No personal dictionary from your typing.~Не создаёт словарь из вашего ввода.|s','Pano eşitlemeyi kapat|No clipboard sync|Без синхр. буфера|Kopyaladığın metinler diğer cihazlarına ve buluta gönderilmez.~Copied text isn’t sent to other devices.~Буфер обмена не отправляется в облако.|s']],
['Performans|Performance|Скорость',['Saydamlığı kapat|No transparency|Без прозрачности|Pencerelerdeki yarı saydam görünümü kapatır. Zayıf ekran kartlarında biraz rahatlatır.~Turns off see-through window effects.~Отключает полупрозрачность окон.|s','Animasyonları kapat|No animations|Без анимации|Pencere açılıp kapanma efektlerini kapatır. Geçişler anında olur.~Windows open and close instantly.~Окна открываются мгновенно.|s','Arka plan uygulamaları|Limit background apps|Фоновые приложения|Uygulamaların kapalıyken çalışmasını kısıtlar. Bildirimler gecikebilir.~Limits apps running when closed; notifications may lag.~Ограничивает фоновые приложения; уведомления могут запаздывать.|a','Hazırda bekletmeyi kapat|No hibernation|Без гибернации|Hazırda bekletme dosyasını silerek disk alanı açar. Bu mod artık kullanılamaz.~Frees disk space; hibernation becomes unavailable.~Освобождает место; гибернация станет недоступна.|a','Servisleri elle başlat|Services to manual|Службы вручную|Bazı servisler açılışta değil, yalnızca ihtiyaç olunca başlar.~Some services start only when needed.~Часть служб запускается только при необходимости.|a','Görsel efektler: performans|Best performance visuals|Эффекты: скорость|Gölge ve efektleri azaltır. Görünüm sadeleşir.~Fewer shadows and effects, plainer look.~Меньше теней и эффектов.|g','Başlangıç programları|Startup apps|Автозагрузка|Bilgisayarla birlikte açılan programları gösterir; gereksizleri kapatabilirsin.~Shows startup programs so you can trim them.~Показывает автозагрузку, чтобы убрать лишнее.|','Bellek sıkıştırma kapalı|No memory compression|Без сжатия памяти|RAM sıkıştırmayı kapatır. RAM’in azsa bilgisayar yavaşlayabilir.~May slow the PC if you have little RAM.~При малом объёме ОЗУ ПК может замедлиться.|a','Hızlı başlatmayı kapat|No fast startup|Без быстрого запуска|Bilgisayar tamamen kapanır. Sürücü sorunlarını önleyebilir, açılış uzayabilir.~Full shutdown; boot may take longer.~Полное выключение; запуск может быть дольше.|','Uykuda ağı kapat|No standby network|Без сети во сне|Uykudayken internet bağlantısını keserek pil tüketimini azaltır.~Saves battery by disconnecting during sleep.~Экономит батарею, отключая сеть во сне.|a','Menü gecikmesini azalt|Faster menus|Быстрые меню|Alt menülerin açılmadan önceki bekleme süresini kısaltır.~Submenus open sooner.~Подменю открываются быстрее.|g','Güç kısıtlamasını kapat|No power throttling|Без троттлинга|Windows’un arka plan işlemlerini yavaşlatmasını engeller. Pil daha çabuk biter.~No background slowdown; battery drains faster.~Без замедления фона; батарея садится быстрее.|g','SysMain’i kapat|Disable SysMain|Откл. SysMain|Sık kullanılan programları önceden yükleyen servisi kapatır. Etkisi sisteme göre değişir.~Stops program preloading; effect varies.~Отключает предзагрузку программ; эффект разный.|a','Arama dizinini kapat|No search indexing|Без индексации|Dosya dizini oluşturmayı durdurur. Arka plan disk kullanımı azalır, arama yavaşlar.~Less disk activity, but slower file search.~Меньше нагрузки на диск, но поиск медленнее.|a','Edge arka planda çalışmasın|No Edge background|Edge без фона|Edge’i kapattığında arka planda çalışmaya devam etmesini engeller.~Edge won’t keep running after you close it.~Edge не работает после закрытия.|s']],
['Oyun|Gaming|Игры',['Oyun modunu aç|Enable Game Mode|Игровой режим|Oyun sırasında güncelleme gibi arka plan işlerini sınırlar.~Limits background work while gaming.~Ограничивает фоновые задачи во время игры.|g','Arka plan kaydı kapalı|No game recording|Без фоновой записи|Oyunlarını arka planda sürekli kaydetmeyi durdurur.~Stops constant recording of your games.~Отключает постоянную запись игр.|g','Fare ivmesini kapat|No mouse accel|Без ускорения мыши|Fareyi hızlı oynattığında imlecin fazladan hızlanmasını kapatır. Nişan almak tutarlı olur.~Pointer no longer speeds up with fast movement.~Курсор не ускоряется при резких движениях.|g','GPU zamanlaması|GPU scheduling|Планирование GPU|Ekran kartının kendi işlerini kendisinin sıralamasını açar. Destekleyen donanım gerekir.~GPU schedules its own work; needs support.~Видеокарта сама планирует задачи; нужна поддержка.|g','Yapışkan tuşları kapat|No sticky keys|Без залипания клавиш|Shift’e art arda basınca çıkan uyarı penceresini kapatır.~No pop-up when pressing Shift repeatedly.~Без окна при частом нажатии Shift.|g','Game Bar kapalı|Disable Game Bar|Откл. Game Bar|Win+G ile açılan oyun panelini kapatır.~Turns off the Win+G game panel.~Отключает игровую панель Win+G.|g','Pencereli oyun iyileştirme|Windowed game boost|Оконный режим игр|Pencere modundaki oyunlarda görüntü gecikmesini azaltabilir.~May lower delay in windowed games.~Может снизить задержку в оконных играх.|g','MPO kapalı|Disable MPO|Откл. MPO|Ekranda titreme veya siyah ekran yaşıyorsan yardımcı olabilir.~May help with flicker or black screens.~Может помочь при мерцании или чёрном экране.|a','Zamanlayıcı çözünürlüğü|Timer resolution|Разрешение таймера|Sistem zamanlayıcısını hızlandırır. Güç tüketimi artar, kazancı belirsizdir.~Higher power use, uncertain gain.~Больше расход энергии, польза не гарантирована.|a','USB güç tasarrufunu kapat|No USB suspend|Без сна USB|USB aygıtların güç tasarrufuna geçip kopmasını önler.~Stops USB devices dropping to save power.~USB-устройства не отключаются ради экономии.|g','Tam ekran iyileştirmesi kapalı|No fullscreen optim.|Без оптим. экрана|Tam ekran oyunlarda Windows iyileştirmesini kapatır. Yalnızca sorun varsa dene.~Try only if a full-screen game has issues.~Пробуйте только при проблемах в игре.|a']],
['Temizlik|Cleanup|Очистка',['Geçici dosyaları sil|Delete temp files|Удалить temp-файлы|Windows ve uygulamaların Temp klasörlerindeki yalnızca 1 günden eski dosyaları siler; kullanımda olanlar atlanır. Kişisel klasörlere dokunmaz.~Removes only files older than one day from Windows and app Temp folders; files in use are skipped. Personal folders are not touched.~Удаляет только файлы старше одного дня из временных папок Windows и программ; используемые файлы пропускаются.|m','Disk temizleme|Disk cleanup|Очистка диска|Windows Disk Temizleme ekranını açar; silinecek kategorileri sen seçersin.~Opens Windows Disk Cleanup so you choose what to remove.~Открывает очистку диска Windows; категории выбираете вы.|s','Geri dönüşümü boşalt|Empty recycle bin|Очистить корзину|Geri dönüşüm kutusundaki her şeyi kalıcı olarak siler.~Permanently empties the recycle bin.~Навсегда очищает корзину.|','Güncelleme artıkları|Update leftovers|Остатки обновлений|İndirilmiş eski güncelleme dosyalarını temizler.~Removes old downloaded updates.~Удаляет старые файлы обновлений.|s','DNS önbelleğini temizle|Flush DNS|Сброс DNS|Kayıtlı site adreslerini sıfırlar. Siteler açılmıyorsa yardımcı olur.~Resets cached addresses if sites won’t open.~Сбрасывает кэш адресов, если сайты не открываются.|s','Depolama Algısı|Storage Sense|Контроль памяти|Windows’un gereksiz dosyaları kendiliğinden silme özelliğini ayarlar.~Configures automatic file cleanup.~Настраивает автоочистку файлов.|','Ayrılmış depolamayı kapat|No reserved storage|Без резерва диска|Güncellemeler için ayrılan birkaç GB alanı geri alır.~Reclaims several GB kept for updates.~Возвращает несколько ГБ, занятых под обновления.|a','Bileşen deposu temizliği|Component cleanup|Очистка компонентов|Artık kullanılmayan eski sistem bileşenlerini siler.~Removes unused old system components.~Удаляет старые компоненты системы.|a','SSD TRIM çalıştır|Run SSD TRIM|TRIM для SSD|SSD’ye boş alanları bildirir ve performansını korur.~Tells the SSD which space is free.~Сообщает SSD о свободном месте.|s']],
['Ağ|Network|Сеть',['Cloudflare DNS|Cloudflare DNS|DNS Cloudflare|Site adreslerini çözen sunucuyu Cloudflare (1.1.1.1) yapar.~Uses Cloudflare DNS (1.1.1.1).~Использует DNS Cloudflare (1.1.1.1).|a','Google DNS|Google DNS|DNS Google|Site adreslerini çözen sunucuyu Google (8.8.8.8) yapar.~Uses Google DNS (8.8.8.8).~Использует DNS Google (8.8.8.8).|','IPv4 öncelikli|Prefer IPv4|Приоритет IPv4|IPv6 açık kalır ama bağlantıda önce IPv4 kullanılır.~IPv6 stays on but IPv4 goes first.~IPv6 включён, но IPv4 в приоритете.|a','Teredo’yu kapat|Disable Teredo|Откл. Teredo|Eski bir IPv6 tünelini kapatır. Bazı Xbox bağlantıları etkilenebilir.~Closes an old tunnel; may affect Xbox.~Отключает старый туннель; может влиять на Xbox.|a','Güncelleme paylaşımı kapalı|No P2P updates|Без P2P-обновлений|İndirdiğin güncellemelerin başka bilgisayarlara paylaşılmasını durdurur.~Doesn’t share updates with other PCs.~Не раздаёт обновления другим ПК.|s','Ağ kartı güç tasarrufu|No NIC power saving|Без энергосбер. сети|Ağ kartının güç tasarrufu için uykuya geçmesini önler.~Network card won’t sleep to save power.~Сетевая карта не засыпает.|a']],
['Görünüm|Appearance|Вид',['Dosya uzantıları|Show extensions|Расширения файлов|Dosya adlarının sonundaki .exe, .txt gibi uzantıları gösterir.~Shows endings such as .exe and .txt.~Показывает .exe, .txt и другие расширения.|m','Gizli dosyalar|Show hidden files|Скрытые файлы|Normalde saklanan dosya ve klasörleri görünür yapar.~Makes hidden files visible.~Показывает скрытые файлы.|s','Klasik sağ tık|Classic right-click|Старое меню|Sağ tıkta “Daha fazla seçenek” demeden tüm menüyü gösterir.~Full right-click menu at once.~Сразу полное контекстное меню.|s','Görev çubuğu solda|Taskbar left|Панель слева|Başlat ve uygulama simgelerini görev çubuğunun soluna alır.~Moves taskbar icons to the left.~Значки панели задач слева.|','Araçları kaldır|Remove widgets|Убрать виджеты|Windows Widgets paketlerini tüm kullanıcı profillerinden ve yeni kullanıcı kurulumundan kaldırır.~Removes Windows Widgets packages for all user profiles and future profiles on this PC.~Удаляет пакеты виджетов у всех пользователей и новых профилей этого ПК.|s','Siyah Windows teması|Windows dark mode|Тёмная тема Windows|Windows ve uyumlu uygulamaları koyu renge alır.~Dark colours for Windows and apps.~Тёмные цвета Windows и приложений.|','Sağ tıkla görevi sonlandır|End task on right-click|Завершить задачу|Donan programı görev çubuğundan sağ tıkla kapatmanı sağlar.~Close a frozen app from the taskbar.~Закрытие зависшей программы с панели задач.|s','Kilit ekranını kapat|No lock screen|Без экрана блокировки|Açılışta resimli kilit ekranını atlar.~Skips the picture lock screen.~Пропускает экран блокировки.|','Açılışta Num Lock|Num Lock on boot|Num Lock при старте|Bilgisayar açıldığında sayı tuşları etkin olur.~Number pad is on at startup.~Цифровая клавиатура включена при старте.|']],
['Sadeleştirme|Debloat|Лишнее',['OneDrive’ı kaldır|Remove OneDrive|Удалить OneDrive|OneDrive’ı kaldırır. Önce dosyalarının bilgisayarda olduğundan emin ol.~Check your files are on this PC first.~Сначала убедитесь, что файлы есть на ПК.|','Copilot’u kaldır|Remove Copilot|Удалить Copilot|Copilot uygulama paketini bu bilgisayardaki tüm kullanıcı profillerinden ve yeni kullanıcı kurulumundan kaldırır.~Removes the Copilot app package for all user profiles and future profiles on this PC.~Удаляет пакет Copilot для всех пользователей и новых профилей этого ПК.|a','Bing aramasını kapat|No Bing search|Без Bing в поиске|Başlat’ta arama yaparken internet sonuçlarını göstermez.~No web results in Start search.~Без интернет-результатов в поиске.|m','Xbox uygulamaları|Remove Xbox apps|Удалить Xbox|Xbox uygulamalarını tüm kullanıcı profillerinden kaldırır. Game Pass kullanıyorsan seçme.~Removes Xbox apps for all user profiles. Skip if you use Game Pass.~Удаляет приложения Xbox у всех пользователей. Не выбирайте при использовании Game Pass.|a','Edge’i hafiflet|Debloat Edge|Упростить Edge|Edge’deki alışveriş, öneri ve tanıtım özelliklerini kapatır.~Turns off shopping and promo features.~Отключает покупки и рекламные функции.|a','Hazır uygulamaları kaldır|Remove bloatware|Удалить лишние приложения|Seçilen hazır uygulama paketlerini tüm kullanıcı profillerinden ve yeni kullanıcı kurulumundan kaldırır.~Removes selected preinstalled app packages for all user profiles and future profiles on this PC.~Удаляет выбранные пакеты у всех пользователей и новых профилей этого ПК.|a','Brave’i hafiflet|Debloat Brave|Облегчить Brave|Brave’deki ödül, cüzdan gibi ek özellikleri kapatır.~Turns off rewards, wallet and extras.~Отключает награды, кошелёк и прочее.|','Edge yapay zekâsı kapalı|No Edge AI|Без ИИ в Edge|Edge’deki yapay zekâ düğmesi ve özelliklerini kapatır.~Turns off Edge AI features.~Отключает функции ИИ в Edge.|s','Paint ve Not Defteri AI|No Paint/Notepad AI|Без ИИ в Paint|Paint ve Not Defteri’ndeki yapay zekâ araçlarını kapatır.~Turns off AI tools in Paint and Notepad.~Отключает ИИ в Paint и Блокноте.|','Sürücü yazılımı kurulmasın|No companion apps|Без приложений устройств|Aygıt taktığında üreticinin ek programının kendiliğinden kurulmasını engeller.~No extra maker apps when you plug in devices.~Программы производителей не ставятся сами.|s']],
['Güvenlik|Security|Защита',['SmartScreen açık|Keep SmartScreen|SmartScreen вкл.|Zararlı dosya ve sitelere karşı uyaran korumayı açık tutar.~Keeps warnings for harmful files and sites.~Сохраняет защиту от вредных файлов и сайтов.|s','Otomatik oynatma kapalı|No AutoPlay|Без автозапуска|USB veya disk takıldığında içeriğin kendiliğinden çalışmasını engeller.~Drives don’t auto-run when connected.~Диски не запускаются автоматически.|s','Uzak Masaüstü kapalı|No Remote Desktop|Без удал. доступа|Başkasının bu bilgisayara uzaktan bağlanmasını kapatır.~Blocks remote connections to this PC.~Запрещает удалённое подключение.|a','Sistem dosyası onarımı|Repair system files|Восстановить файлы|Bozuk Windows dosyalarını SFC ve DISM ile tarayıp onarır. Uzun sürebilir.~Scans and repairs files; can take long.~Проверяет и чинит файлы; это долго.|']],
['Güncelleme|Updates|Обновления',['Özellik güncellemesi ertele|Delay features|Отложить версии|Yeni Windows sürümlerinin hemen kurulmasını erteler.~Delays new Windows versions.~Откладывает новые версии Windows.|a','Sürücü güncellemesi kapalı|No driver updates|Без драйверов|Windows Update sürücü yüklemez. Sürücüleri kendin güncellemelisin.~You must update drivers yourself.~Драйверы придётся обновлять самому.|a','Otomatik yeniden başlatma|No auto restart|Без авторестарта|Sen oturumdayken güncelleme için yeniden başlatmayı engeller.~No restart while you’re signed in.~Без перезагрузки во время работы.|s','Güncellemeleri duraklat|Pause updates|Пауза обновлений|Güncellemeleri geçici olarak durdurur. Güvenlik yamaları da gecikir.~Security patches are delayed too.~Патчи безопасности тоже задержатся.|']]
];
const U = {
tr:['Tümü','Ara','Önerilen Ön Ayarlar',['Minimal','Standart','Gelişmiş'],'Beyaz tema','Siyah tema','Uygula','Geri al',' ayar seçili'],
en:['All','Search','Recommended presets',['Minimal','Standard','Advanced'],'Light','Dark','Apply','Undo',' selected'],
ru:['Все','Поиск','Рекомендуемые наборы',['Минимум','Стандарт','Продвинутый'],'Светлая','Тёмная','Применить','Отменить',' выбрано']
};
// Rehber eklemek için: [başlık, metin]
const R = {
tr:[['Geri yükleme noktasına nasıl dönülür?','Win+R tuşlarına bas, rstrui yaz ve Enter’a bas. Listeden Lighter’ın oluşturduğu noktayı seçip adımları izle.'],['Ayarları güvenle uygulama','Geri yükleme noktasını açık bırak, birkaç ayarı birden uygulayıp bilgisayarı yeniden başlat ve her şeyin çalıştığını kontrol et.'],['Başlangıç programlarını azaltma','Ctrl+Shift+Esc ile Görev Yöneticisi’ni aç, Başlangıç uygulamaları bölümünden gerekmeyenleri devre dışı bırak.']],
en:[['How to roll back to a restore point','Press Win+R, type rstrui and press Enter. Pick the point Lighter created and follow the steps.'],['Applying settings safely','Keep the restore point on, apply a few settings at a time, restart and check that everything works.'],['Trimming startup apps','Open Task Manager with Ctrl+Shift+Esc and disable what you don’t need under Startup apps.']],
ru:[['Как вернуться к точке восстановления','Нажмите Win+R, введите rstrui и нажмите Enter. Выберите точку, созданную Lighter, и следуйте шагам.'],['Как безопасно применять настройки','Не отключайте точку восстановления, применяйте по несколько настроек, перезагружайтесь и проверяйте работу.'],['Как сократить автозагрузку','Откройте диспетчер задач (Ctrl+Shift+Esc) и отключите лишнее в разделе «Автозагрузка».']]
};
const APPS = [["Tarayıcılar|Browsers|Браузеры",[["Brave","Web tarayıcısı/Web browser/Веб-браузер"],["Edge","Web tarayıcısı/Web browser/Веб-браузер"],["Zen Browser","Web tarayıcısı/Web browser/Веб-браузер"],["Vivaldi","Web tarayıcısı/Web browser/Веб-браузер"],["Firefox","Web tarayıcısı/Web browser/Веб-браузер"],["Helium","Web tarayıcısı/Web browser/Веб-браузер"],["LibreWolf","Web tarayıcısı/Web browser/Веб-браузер"]]],["Oyun|Gaming|Игры",[["Steam","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Epic Games Launcher","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Battle.net","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["EA App","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Ubisoft Connect","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["CurseForge","Mod yöneticisi/Mod manager/Менеджер модов"],["Modrinth","Mod yöneticisi/Mod manager/Менеджер модов"]]],["Donanım Araçları|Hardware tools|Железо",[["HWiNFO","Donanım bilgisi ve sensörler/Hardware info and sensors/Сведения и датчики"],["HWMonitor","Sıcaklık ve voltaj izler/Temperatures and voltages/Температуры и напряжения"],["CPU-Z","İşlemci bilgisi/Processor details/Сведения о процессоре"],["GPU-Z","Ekran kartı bilgisi/Graphics card details/Сведения о видеокарте"],["CrystalDiskMark","Disk hız testi/Disk speed test/Тест скорости диска"],["CrystalDiskInfo","Disk sağlığı/Disk health/Здоровье диска"],["MSI Afterburner","Ekran kartı ayarı ve izleme/GPU tuning and monitoring/Разгон и мониторинг"],["NVIDIA App","NVIDIA sürücü ve ayarları/NVIDIA drivers and settings/Драйверы NVIDIA"],["AMD Software Adrenalin","AMD sürücü ve ayarları/AMD drivers and settings/Драйверы AMD"],["Ryzen Master","Ryzen işlemci ayarı/Ryzen tuning/Настройка Ryzen"],["Display Driver Uninstaller","Ekran sürücüsünü temiz kaldırır/Clean GPU driver removal/Чистое удаление драйвера"],["OpenRGB","RGB ışık kontrolü/RGB lighting control/Управление подсветкой"],["NVCleanstall","Sade NVIDIA sürücü kurulumu/Slim NVIDIA driver install/Лёгкая установка драйвера"],["Cinebench R23","İşlemci performans testi/CPU benchmark/Тест процессора"],["ZenTimings","Ryzen RAM zamanlamaları/Ryzen RAM timings/Тайминги памяти Ryzen"],["Process Lasso","İşlem önceliği yönetimi/Process priority manager/Приоритеты процессов"],["FurMark","GPU stres testi/GPU stress test/Стресс-тест GPU"],["3DMark Demo","Ücretsiz GPU grafik benchmarkı/Free GPU graphics benchmark/Бесплатный графический тест GPU"],["Prime95","İşlemci ve RAM kararlılık testi/CPU and RAM stability test/Тест стабильности CPU и памяти"],["AIDA64","Sistem bilgisi ve bellek testi/System info and memory test/Сведения и тест памяти"],["CapFrameX","Kare süresi ölçümü ve analizi/Frametime capture and analysis/Анализ времени кадра"],["NVIDIA G-SYNC Tweaks","G-SYNC ayar aracı/G-SYNC tweaking tool/Настройка G-SYNC"],["SCS Killer","Oyun gölgelendiricilerini önceden derler/Precompiles game shaders/Заранее компилирует шейдеры"],["UltraPlus Manager","Ultra+ oyun modlarını kurar/Installs Ultra+ game mods/Ставит моды Ultra+"],["NVIDIA Profile Inspector","Gizli sürücü profili ayarları/Hidden driver profile settings/Скрытые настройки драйвера"],["PureType","OLED ekranda yazı netliği/Sharper text on OLED/Чёткий текст на OLED"],["MacType","Yazı tipi görünümünü değiştirir/Changes font rendering/Меняет отрисовку шрифтов"]]],["Dosya|Files|Файлы",[["WizTree","Disk alanı analizi/Disk space analyser/Анализ места на диске"],["Everything","Anında dosya arama/Instant file search/Мгновенный поиск"],["Files","Modern dosya yöneticisi/Modern file manager/Современный проводник"],["Explorer++","Sekmeli dosya gezgini/Tabbed file explorer/Проводник с вкладками"],["Revo Uninstaller","Programı kalıntısız kaldırır/Removes leftovers too/Удаление без остатков"],["Bulk Crap Uninstaller","Toplu program kaldırma/Bulk uninstaller/Массовое удаление"],["Google Drive","Bulut depolama/Cloud storage/Облачное хранилище"],["Dropbox","Bulut depolama/Cloud storage/Облачное хранилище"],["qBittorrent","Torrent istemcisi/Torrent client/Торрент-клиент"],["WinRAR","Arşiv açma ve sıkıştırma/Archive tool/Архиватор"],["7-Zip","Arşiv açma ve sıkıştırma/Archive tool/Архиватор"],["Internet Download Manager","İndirme yöneticisi (ücretli)/Download manager (paid)/Менеджер загрузок (платный)"]]],["Multimedya|Multimedia|Мультимедиа",[["FxSound","Ses iyileştirici/Sound enhancer/Улучшение звука"],["Equalizer APO","Sistem ekolayzırı/System-wide equaliser/Системный эквалайзер"],["Peace Equalizer","Equalizer APO arayüzü/Interface for Equalizer APO/Интерфейс для APO"],["Voicemeeter","Sanal ses mikseri/Virtual audio mixer/Виртуальный микшер"],["Audacity","Ses düzenleyici/Audio editor/Редактор звука"],["AIMP","Müzik oynatıcı/Music player/Аудиоплеер"],["FFmpeg","Video ve ses dönüştürme aracı/Audio and video converter/Конвертер видео"],["mpv","Video oynatıcı/Video player/Видеоплеер"],["VLC","Video oynatıcı/Video player/Видеоплеер"],["ShareX","Ekran görüntüsü ve kayıt/Screenshots and recording/Скриншоты и запись"],["HDRShot","HDR ekran görüntüsü/HDR screenshots/HDR-скриншоты"],["GIMP","Resim düzenleyici/Image editor/Редактор изображений"],["OBS Studio","Yayın ve ekran kaydı/Streaming and recording/Стримы и запись"]]],["İletişim|Communication|Общение",[["WhatsApp Desktop","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Discord","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Telegram","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["TeamSpeak 3","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Zoom","Görüntülü toplantı/Video meetings/Видеовстречи"],["TeamViewer","Uzaktan bağlantı/Remote access/Удалённый доступ"],["AnyDesk","Uzaktan bağlantı/Remote access/Удалённый доступ"]]],["Geliştirici|Developer|Разработка",[["Blender","3B modelleme/3D modelling/3D-моделирование"],["Claude Desktop","Masaüstünde Claude/Claude on desktop/Claude на ПК"],["Claude Code","Terminalde kod yardımcısı/Coding agent in terminal/ИИ-помощник для кода"],["Codex","Terminalde kod yardımcısı/Coding agent in terminal/ИИ-помощник для кода"],["Git","Sürüm kontrolü/Version control/Контроль версий"],["Git Extensions","Git arayüzü/Git interface/Оболочка Git"],["GitHub Desktop","Git arayüzü/Git interface/Оболочка Git"],["FFmpeg","Video ve ses dönüştürme aracı/Audio and video converter/Конвертер видео"],["Notepad++","Kod ve metin editörü/Code and text editor/Редактор кода"],["VS Code","Kod ve metin editörü/Code and text editor/Редактор кода"],["Visual Studio 2022","Geliştirme ortamı/Full IDE/Среда разработки"],["Python","Programlama ortamı/Programming runtime/Среда выполнения"],["NodeJS","Programlama ortamı/Programming runtime/Среда выполнения"],["NodeJS LTS","Programlama ortamı/Programming runtime/Среда выполнения"],["Ollama","Yerel yapay zekâ modelleri/Local AI models/Локальные модели ИИ"],["LM Studio","Yerel yapay zekâ modelleri/Local AI models/Локальные модели ИИ"]]],["Microsoft Araçları|Microsoft tools|Инструменты Microsoft",[["PowerToys","Windows ek araçları/Extra Windows utilities/Утилиты Windows"],[".NET Desktop Runtime 10",".NET bileşeni/.NET component/Компонент .NET"],[".NET Desktop Runtime",".NET bileşeni/.NET component/Компонент .NET"],[".NET Runtime",".NET bileşeni/.NET component/Компонент .NET"],[".NET SDK",".NET bileşeni/.NET component/Компонент .NET"],[".NET Framework 3.5",".NET bileşeni/.NET component/Компонент .NET"],["ASP.NET Core Runtime",".NET bileşeni/.NET component/Компонент .NET"],["Visual C++ Redistributable","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Edge WebView2 Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Windows SDK","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Windows App SDK Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["DirectX End-User Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Autoruns","Açılışta çalışanları gösterir/Shows what runs at startup/Показывает автозагрузку"]]],["Ağ ve İnternet|Network|Сеть",[["Wireshark","Ağ trafiği analizi/Traffic analysis/Анализ трафика"],["NetLimiter","Uygulama hız sınırlama/Per-app bandwidth limits/Лимит скорости"],["Advanced IP Scanner","Ağdaki cihazları tarar/Scans network devices/Сканер сети"],["Angry IP Scanner","Ağdaki cihazları tarar/Scans network devices/Сканер сети"],["Cloudflare WARP","VPN ile bağlantı/VPN connection/VPN-подключение"],["Proton VPN","VPN ile bağlantı/VPN connection/VPN-подключение"]]],["Kişiselleştirme|Customisation|Персонализация",[["Windhawk","Windows modları/Windows mods/Моды для Windows"],["Twinkle Tray","Monitör parlaklığı/Monitor brightness/Яркость монитора"],["EarTrumpet","Uygulama bazlı ses/Per-app volume/Громкость по приложениям"],["AutoHotkey","Kısayol ve otomasyon/Hotkeys and automation/Горячие клавиши"],["StartAllBack","Başlat menüsü özelleştirme/Start menu customiser/Настройка меню «Пуск»"],["Start11","Başlat menüsü özelleştirme/Start menu customiser/Настройка меню «Пуск»"],["TranslucentTB","Saydam görev çubuğu/See-through taskbar/Прозрачная панель"],["Rainmeter","Masaüstü araçları/Desktop widgets/Виджеты стола"],["PowerToys","Windows ek araçları/Extra Windows utilities/Утилиты Windows"]]]];
const META = {"Prime95":["FTG","",""],"FurMark":["F","k",""],"3DMark Demo":["F","",""],"AIDA64":["P","p",""],"Brave":["FO","y","a"],"Edge":["F","y","a"],"Zen Browser":["FO","y","a"],"Vivaldi":["F","y","a"],"Firefox":["FO","y","a"],"Helium":["FO","y",""],"LibreWolf":["FO","y","a"],"Steam":["F","",""],"Epic Games Launcher":["F","",""],"Battle.net":["F","",""],"EA App":["F","",""],"Ubisoft Connect":["F","",""],"CurseForge":["F","",""],"Modrinth":["FO","",""],"HWiNFO":["MTG","k",""],"HWMonitor":["MT","k",""],"CPU-Z":["FT","",""],"GPU-Z":["FT","",""],"CrystalDiskMark":["FOT","y",""],"CrystalDiskInfo":["FOT","y",""],"MSI Afterburner":["FG","",""],"NVIDIA App":["F","",""],"AMD Software Adrenalin":["F","",""],"Ryzen Master":["FG","",""],"Display Driver Uninstaller":["FTG","",""],"OpenRGB":["FOT","y",""],"NVCleanstall":["FG","",""],"Cinebench R23":["F","",""],"ZenTimings":["FOTG","y",""],"Process Lasso":["MG","",""],"CapFrameX":["FOG","y",""],"SCS Killer":["FG","",""],"UltraPlus Manager":["F","",""],"NVIDIA Profile Inspector":["FOTG","y",""],"MacType":["FOG","y",""],"WizTree":["MT","k",""],"Everything":["FT","y","a"],"Files":["FO","y","a"],"Explorer++":["FOT","y",""],"Revo Uninstaller":["M","",""],"Bulk Crap Uninstaller":["FOT","y",""],"Google Drive":["M","",""],"Dropbox":["M","",""],"qBittorrent":["FO","y",""],"WinRAR":["PT","p","a"],"7-Zip":["FOT","y","a"],"Internet Download Manager":["P","p",""],"FxSound":["FO","y",""],"Equalizer APO":["FOG","y",""],"Peace Equalizer":["F","",""],"Voicemeeter":["FG","k",""],"Audacity":["FO","y",""],"AIMP":["FT","y",""],"FFmpeg":["FOTG","y",""],"mpv":["FOTG","y",""],"VLC":["FOT","y",""],"ShareX":["FOT","y",""],"GIMP":["FO","y",""],"OBS Studio":["FOT","y","a"],"WhatsApp Desktop":["F","",""],"Discord":["M","",""],"Telegram":["FO","y",""],"TeamSpeak 3":["M","",""],"Zoom":["M","",""],"TeamViewer":["M","k",""],"AnyDesk":["MT","k",""],"Blender":["FOT","y","a"],"Claude Desktop":["M","",""],"Claude Code":["G","",""],"Codex":["OG","",""],"Git":["FOTG","y","a"],"Git Extensions":["FO","y",""],"GitHub Desktop":["FO","y","a"],"Notepad++":["FOT","y","a"],"VS Code":["FT","y","a"],"Visual Studio 2022":["MG","k","a"],"Python":["FOG","y","a"],"NodeJS":["FOG","y","a"],"NodeJS LTS":["FOG","y","a"],"Ollama":["FOG","y","a"],"LM Studio":["FG","y",""],"PowerToys":["FO","y","a"],".NET Desktop Runtime 10":["FO","y","a"],".NET Desktop Runtime":["FO","y","a"],".NET Runtime":["FO","y","a"],".NET SDK":["FOG","y","a"],".NET Framework 3.5":["F","",""],"ASP.NET Core Runtime":["FO","y","a"],"Visual C++ Redistributable":["F","","a"],"Edge WebView2 Runtime":["F","","a"],"Windows SDK":["FG","","a"],"Windows App SDK Runtime":["F","","a"],"DirectX End-User Runtime":["F","",""],"Autoruns":["FTG","",""],"Wireshark":["FOG","y","a"],"NetLimiter":["PG","p",""],"Advanced IP Scanner":["F","",""],"Angry IP Scanner":["FOT","y",""],"Cloudflare WARP":["M","",""],"Proton VPN":["M","",""],"Windhawk":["FOG","y",""],"Twinkle Tray":["FO","y",""],"EarTrumpet":["FO","y",""],"AutoHotkey":["FOG","y",""],"StartAllBack":["P","p",""],"Start11":["P","p",""],"TranslucentTB":["FO","y",""],"Rainmeter":["FO","y",""]};
// Rehber videoları: sırayla her rehberin bağlantısını yaz
const VIDEOS = ['','',''];
// Videolar: [YouTube kimliği, başlık, kanal, özet]
const VID = [["Sb5excrfbHk","Monitörünün renklerini bozan ayar","",["Konu: Windows’taki “Uygulamalar için rengi otomatik yönet” özelliği monitörün renklerini fark etmeden bozabiliyor.","Kontrol et: Ayarlar → Sistem → Ekran bölümünden bu özelliğin açık olup olmadığına bak.","Renkler soluk ya da farklı görünüyorsa kapatıp açarak karşılaştır."]],["2ei1STveLYc","Her PC oyuncusunun duyması gereken 12 ipucu","techless",["Konu: PC’de oyun oynayanlara yönelik 12 ipucu.","Türkçe altyazı videoda mevcut.","12 ipucunun ayrıntılı dökümü henüz eklenmedi."]],["5mWMP96UdGU","G-Sync, FreeSync ve V-Sync: düşük gecikme için doğru ayar","",["Ne işe yarar: G-Sync / FreeSync monitörü ekran kartıyla eşitler ve görüntü yırtılmasını (tearing) önler. Yanlış ayarlanırsa gecikmeyi ciddi biçimde artırabilir.","Yapma: FPS’i monitörün tam yenileme hızına sabitleme (240 Hz’de 240 FPS). FPS eşitleme aralığında kalmaz ve yırtılma sürer.","Dikkat: G-Sync + V-Sync açıkken sınır koymazsan sistem düz V-Sync gibi davranır; videodaki ölçümde gecikme 25–26 ms civarında.","Yöntem 1: G-Sync ve V-Sync açık, oyunda NVIDIA Reflex “On + Boost”. Reflex FPS’i kendiliğinden sınırlar (240 Hz’de 224).","Yöntem 2: G-Sync ve V-Sync açık, FPS sınırı yenileme hızının 3 altı (240 Hz’de 237). Oyun içi sınırlayıcı tercih edilir; RTSS ya da NVIDIA sürücüsü de olur.","En düşük gecikme: sınırsız FPS + Reflex, eşitleme kapalı. Fark küçüktür ve yırtılma olur; ikisini de deneyip seç."]],["Lu6X6lhSU_U","CS2 FPS artırma rehberi","CS2 Kitchen",["Konu: CS2’de FPS artırma rehberi.","Kapsam: otomatik Windows kurulumundan Load Line Calibration (LLC) ayarına kadar uzanıyor.","Dikkat: LLC bir BIOS voltaj ayarıdır; Lighter voltaj ayarı önermez, bu bölümü kendi sorumluluğunda değerlendir."]],["bI0WaBPpGzc","Oyun için en hızlı USB portu","CS2 Kitchen",["Konu: Oyunda giriş gecikmesi en düşük USB portunu bulmak (8:35).","Bölümler: test yöntemi; işlemciye bağlı, yonga setine bağlı ve USB hub portlarının karşılaştırması; tüm portların tek tek testi.","Ayrıca MSI modu, kesme önceliği ve yoklama hızının (polling rate) gecikmeye etkisi ele alınıyor."]],["lRrVmrAfro4","CS2 için klavye ayarları rehberi","CS2 Kitchen",["Konu: CS2 için klavye ayarları.","Bölümler: subtick sisteminin girişleri nasıl işlediği, micro strafing ile counter strafing farkı, rapid trigger ve tuş algılama mesafesi, tepki süresi testi.","Sonunda 1000 Hz ile 8000 Hz karşılaştırması ve önerilen klavye ayarları var."]],["cbvdf8PPwJo","NVIDIA Denetim Masası ve G-Sync ayar rehberi","",["Bağlantı: mümkünse DisplayPort kullan; monitör menüsünden Adaptive Sync / FreeSync / VRR’yi aç.","Ekran: en yüksek çözünürlük ve yenileme hızı, RGB, çıkış aralığı “Tam”. G-Sync yalnızca tam ekran modunda açık.","Windows: Oyun Modu açık; grafik ayarlarında pencereli oyun iyileştirmesi açık.","3D ayarları: düşük gecikme modu Ultra, güç yönetimi “Maksimum performans”, gölgelendirici önbelleği “Sınırsız”, Vulkan/OpenGL sunum yöntemi DXGI.","FPS sınırı: yenileme hızının 3 altı (240 Hz’de 237, 120 Hz’de 117). Rekabetçi oyunlarda o oyuna özel V-Sync, FPS sınırı ve düşük gecikme modunu kapat.","Gelişmiş: RTSS’te Reflex sınırlayıcısı ya da Special K kullanımı ve düşük FPS telafisinin (LFC) çalışma mantığı anlatılıyor."]],["j08cAZGMhTM","NVIDIA App nasıl ayarlanmalı?","Hardware Unboxed",["Konu: NVIDIA App’in nasıl ayarlanması gerektiği.","Bölümler: en uygun ekran ayarları (02:10), en uygun grafik ayarları (07:27), NVIDIA katmanı (12:32) ve RTX HDR (15:30).","Aynı içeriğin yazılı hali TechSpot’ta da yayımlanmış."]],["r87cOPfXIyA","AMD Software (Adrenalin) için en iyi ayarlar","Hardware Unboxed",["Ekran: önce Windows’tan en yüksek yenileme hızını seç. AMD’de FreeSync / VRR’yi aç, GPU ölçeklemeyi kapalı bırak.","Renk: RGB 4:4:4 tam aralık; monitör desteklemiyorsa renk derinliğini 8 bite indir. Diğer renk ayarlarına dokunma.","FSR: RDNA3 ve RDNA4 kartlarda FSR yükseltme açık kalsın (FSR 3.1 → FSR 4). RDNA4’te kare üretimi yükseltmesini ayrıca aç. Durumu Alt+R katmanından kontrol et.","Kapalı tut: HYPR-RX, Radeon Super Resolution, Fluid Motion Frames, Enhanced Sync ve Radeon Boost.","Duruma göre: Anti-Lag oyun bazında; bulanık oyunlarda Image Sharpening 2; basit FPS sınırı için Chill’in iki değerini eşitle.","Araçlar: Ctrl+Shift+O performans göstergesi, Ctrl+Shift+E kayıt. Kayıtta kalite için AV1, kolay düzenleme için H.264."]],["mOSHbCGyJ9c","DLSS 4.5: yenilikler, K / M / L ön ayarları ve açma rehberi","",["Yenilik: ikinci nesil Transformer modeli ile daha temiz kenarlar ve daha kararlı görüntü. 6X’e kadar dinamik kare üretimi yalnızca RTX 50 serisinde.","Ön ayarlar: K en hafifi (kalite/dengeli), M performans modu için (yaklaşık %3–5 FPS maliyeti), L ultra performans için en ağırı. RTX 20/30’da M ve L daha çok yük bindirir; K mantıklı.","Açma: sürücüyü güncelle → NVIDIA App → Grafik → DLSS geçersiz kılma → “Önerilen” (ya da özel olarak M / L). Oyunda Performans veya Ultra Performans seç.","Kontrol: NVIDIA katmanında (Alt+Z) istatistiklere DLSS ön ayar göstergesini ekle.","Açılmıyorsa: sürücüyü DDU ile temiz kur ve oyunun ayar dosyasını sil (önce yedekle).","Test: RTX 5080 ile 4K’da fark en çok ince ayrıntılarda görülüyor; FPS farkı küçük, bazı sahnelerde gölgelenme sürüyor."]]];
const CLASH = [['Cloudflare DNS','Google DNS'],['IPv4 öncelikli','IPv6’yı tamamen kapat']];
const pick = (on,k) => { const nm = key => { const [g,i] = key.split('-'); return G[g][1][i].split('|')[0]; }; const n = {...on,[k]:!on[k]}; if(n[k]) CLASH.filter(c => c.includes(nm(k))).forEach(c => Object.keys(n).forEach(o => { if(o!==k && c.includes(nm(o))) n[o]=false; })); return n; };
const IRR = ['OneDrive’ı kaldır','Copilot’u kaldır','Xbox uygulamaları','Hazır uygulamaları kaldır','Araçları kaldır','Geçici dosyaları sil','Geri dönüşümü boşalt','Güncelleme artıkları','Sistem dosyası onarımı'];
const MIN = 'Reklam kimliğini kapat;Telemetriyi azalt;Başlat önerilerini gizle;Tüketici özelliklerini kapat;İpucu ve reklamları kapat;Bing aramasını kapat;Dosya uzantıları'.split(';');
const STD = [...MIN, ...'Etkinlik geçmişi kapalı;Geri bildirim isteklerini kapat;Uygulama takibini kapat;Yazma verisi toplamayı kapat;Telemetri görevlerini kapat;Güncelleme paylaşımı kapalı;Otomatik yeniden başlatma;Otomatik oynatma kapalı;SmartScreen açık;Disk temizleme;Güncelleme artıkları;SSD TRIM çalıştır;Sağ tıkla görevi sonlandır;Sürücü yazılımı kurulmasın;Edge arka planda çalışmasın;DNS önbelleğini temizle'.split(';')];
const SETS = [MIN, STD, [...STD, ...'Oyun modunu aç;Arka plan kaydı kapalı;Fare ivmesini kapat;Yapışkan tuşları kapat;GPU zamanlaması;Pencereli oyun iyileştirme;Servisleri elle başlat;Menü gecikmesini azalt;Windows AI kapalı;Edge yapay zekâsı kapalı;Paint ve Not Defteri AI;Copilot’u kaldır;Edge’i hafiflet;Klasik sağ tık;Gizli dosyalar;Araçları kaldır;IPv4 öncelikli;Saydamlığı kapat;Animasyonları kapat;Görsel efektler: performans;Arka plan uygulamaları;Hazırda bekletmeyi kapat;Hızlı başlatmayı kapat;Güç kısıtlamasını kapat;Uykuda ağı kapat;USB güç tasarrufunu kapat;Ağ kartı güç tasarrufu;Game Bar kapalı;Konumu kapat;Ayar eşitlemeyi kapat;Pano eşitlemeyi kapat;Depolama Algısı;Ayrılmış depolamayı kapat;Bileşen deposu temizliği;Cloudflare DNS;Teredo’yu kapat;Hazır uygulamaları kaldır;Brave’i hafiflet;Uzak Masaüstü kapalı'.split(';')]];
const TAG = {F:['Ücretsiz','Free','Бесплатно'],P:['Ücretli','Paid','Платно'],O:['Açık Kaynak','Open source','Открытый код'],M:['Freemium','Freemium','Freemium'],T:['Taşınabilir','Portable','Портативная'],G:['Gelişmiş Kullanıcı','Power user','Опытным']};
const XT = [['doğrulanmadı','Ticari kullanım','serbest','kişisel kullanım ücretsiz, ticari koşullu','ücretli lisans gerekir'],['not verified','Commercial use','allowed','free for personal use, conditions for business','paid licence required'],['не проверено','Коммерч. использование','разрешено','бесплатно лично, для бизнеса условия','нужна платная лицензия']];
// Taslaktaki örnek veri; PowerShell sürümünde bilgisayardan okunacak. Sütunlar: tr|en|ru
const SYS = [
['İşlemci|Processor|Процессор',[['Model','Örnek işlemci|Sample CPU|Пример'],['Çekirdek / iş parçacığı|Cores / threads|Ядра / потоки','8 / 16'],['Hız|Clock|Частота','4.2 GHz'],['Sıcaklık|Temperature|Температура','48 °C'],['Sanallaştırma|Virtualisation|Виртуализация','Açık|On|Вкл.']]],
['Ekran kartı|Graphics card|Видеокарта',[['Model','Örnek ekran kartı|Sample GPU|Пример'],['VRAM','8 GB'],['Sürücü|Driver|Драйвер','Güncelleme var|Update available|Есть обновление'],['Sıcaklık|Temperature|Температура','42 °C']]],
['Bellek|Memory|Память',[['Toplam|Total|Всего','16 GB'],['Tür ve hız|Type and speed|Тип и частота','DDR5 · 5600 MT/s'],['Dolu yuva|Slots used|Занято слотов','2 / 4'],['XMP / EXPO','Kapalı|Off|Выкл.']]],
['Anakart ve BIOS|Motherboard and BIOS|Плата и BIOS',[['Anakart|Motherboard|Плата','Örnek model|Sample model|Пример'],['BIOS','F5'],['BIOS tarihi|BIOS date|Дата BIOS','12.03.2026'],['Önyükleme|Boot mode|Загрузка','UEFI']]],
['Windows',[['Sürüm|Edition|Выпуск','Windows 11 Pro 25H2'],['Etkinleştirme|Activation|Активация','Etkin|Active|Активна'],['Açık kalma|Uptime|Время работы','3 h 20 min'],['Güç planı|Power plan|Электропитание','Dengeli|Balanced|Сбалансированный']]],
['Güvenlik|Security|Безопасность',[['Secure Boot','Açık|On|Вкл.'],['TPM','2.0'],['Defender','Açık|On|Вкл.'],['Güvenlik duvarı|Firewall|Брандмауэр','Açık|On|Вкл.']]],
['Diskler|Disks|Диски',[['SSD (C:) · 1 TB','İyi · 412 GB boş|Good · 412 GB free|Хорошо · 412 ГБ'],['HDD (D:) · 2 TB','Dikkat · 150 GB boş|Caution · 150 GB free|Внимание · 150 ГБ'],['TRIM','Açık|On|Вкл.']]],
['Ağ ve ekran|Network and display|Сеть и экран',[['Bağlantı|Connection|Подключение','Ethernet · 1 Gbps'],['DNS','Otomatik|Automatic|Авто'],['Ekran|Display|Экран','2560×1440 · 60 Hz'],['Desteklenen|Supported|Поддерживается','165 Hz']]],
['Başlangıç uygulamaları|Startup apps|Автозагрузка',[['Steam','Yüksek etki|High impact|Высокое влияние'],['Discord','Orta etki|Medium impact|Среднее влияние'],['OneDrive','Orta etki|Medium impact|Среднее влияние']]],
['Eksik runtime ve sürücü|Missing runtimes and drivers|Чего не хватает',[['Visual C++ Redistributable','Eksik|Missing|Нет'],['.NET Desktop Runtime 10','Eksik|Missing|Нет'],['Ses sürücüsü|Audio driver|Звуковой драйвер','Güncelleme var|Update available|Есть обновление']]]
];
const STATS = [['CPU kullanımı|CPU usage|Загрузка CPU','12%'],['RAM kullanımı|RAM usage|Загрузка RAM','46%'],['GPU kullanımı|GPU usage|Загрузка GPU','4%'],['C: doluluk|C: used|Занято на C:','59%']];
// ad, yayıncı, etki (3 yüksek), CPU %, RAM MB — örnek veri
const ST = [['OneDrive','Microsoft',2,1,140],['Steam','Valve',3,2,420],['NVIDIA App','NVIDIA',1,0,60],['Discord','Discord Inc.',3,1,380],['Epic Games Launcher','Epic Games',3,2,310],['Microsoft Teams','Microsoft',2,1,260],['Spotify','Spotify AB',2,1,210],['Windows Güvenliği','Microsoft',1,0,20]];
// İşlemciler: soket → [önek, model ekleri]
const CPUS = {
'LGA1151 (6.–7. / 6th–7th)':[['Celeron G','3900 3920 3930 3950'],['Pentium G','4400 4500 4520 4560 4600 4620'],['Core i3-','6098P 6100 6100T 6300 6300T 6320 7100 7100T 7300 7320 7350K'],['Core i5-','6400 6400T 6402P 6500 6500T 6600 6600K 6600T 7400 7400T 7500 7500T 7600 7600K 7600T'],['Core i7-','6700 6700K 6700T 7700 7700K 7700T']],
'LGA1151 (8.–9. / 8th–9th)':[['Celeron G','4900 4920 4930 4950'],['Pentium Gold G','5400 5420 5500 5600 5620'],['Core i3-','8100 8100T 8300 8350K 9100 9100F 9300 9320 9350K 9350KF'],['Core i5-','8400 8400T 8500 8500T 8600 8600K 9400 9400F 9400T 9500 9500F 9600 9600K 9600KF'],['Core i7-','8086K 8700 8700K 8700T 9700 9700F 9700K 9700KF 9700T'],['Core i9-','9900 9900K 9900KF 9900KS 9900T']],
'LGA1200':[['Celeron G','5900 5905 5920 5925'],['Pentium Gold G','6400 6405 6500 6600 6605'],['Core i3-','10100 10100F 10105 10105F 10300 10305 10320 10325'],['Core i5-','10400 10400F 10500 10600 10600K 10600KF 11400 11400F 11500 11600 11600K 11600KF'],['Core i7-','10700 10700F 10700K 10700KF 11700 11700F 11700K 11700KF'],['Core i9-','10850K 10900 10900F 10900K 10900KF 11900 11900F 11900K 11900KF']],
'LGA1700':[['Pentium Gold G','7400'],['Celeron G','6900'],['Intel ','300'],['Core i3-','12100 12100F 12300 13100 13100F 14100 14100F'],['Core i5-','12400 12400F 12500 12600 12600K 12600KF 13400 13400F 13500 13600 13600K 13600KF 14400 14400F 14500 14600 14600K 14600KF'],['Core i7-','12700 12700F 12700K 12700KF 13700 13700F 13700K 13700KF 14700 14700F 14700K 14700KF'],['Core i9-','12900 12900F 12900K 12900KF 12900KS 13900 13900F 13900K 13900KF 13900KS 14900 14900F 14900K 14900KF 14900KS']],
'LGA1851':[['Core Ultra 5 ','225 225F 235 245 245K 245KF 250K_Plus 250KF_Plus'],['Core Ultra 7 ','265 265F 265K 265KF 270K_Plus'],['Core Ultra 9 ','285 285K']],
'AM4':[['Athlon ','200GE 220GE 240GE 3000G'],['Ryzen 3 ','1200 1300X 2200G 3100 3200G 3300X 4100 4300G 5300G'],['Ryzen 5 ','1400 1500X 1600 1600X 1600_AF 2400G 2600 2600X 3400G 3500 3500X 3600 3600X 3600XT 4500 4600G 5500 5500GT 5500X3D 5600 5600G 5600GT 5600T 5600X 5600X3D 5600XT'],['Ryzen 7 ','1700 1700X 1800X 2700 2700X 3700X 3800X 3800XT 4700G 5700 5700G 5700X 5700X3D 5800X 5800X3D 5800XT'],['Ryzen 9 ','3900 3900X 3900XT 3950X 5900 5900X 5900XT 5950X']],
'AM5':[['Ryzen 3 ','8300G'],['Ryzen 5 ','7400F 7500F 7600 7600X 7600X3D 8400F 8500G 8600G 9500F 9600 9600X'],['Ryzen 7 ','7700 7700X 7800X3D 8700F 8700G 9700X 9800X3D 9850X3D'],['Ryzen 9 ','7900 7900X 7900X3D 7950X 7950X3D 9900X 9900X3D 9950X 9950X3D 9950X3D2']]
};
// Ekran kartları: model:referans güç (W)
const GPUS = Object.fromEntries(Object.entries({
NVIDIA:['GT ','1030:30','GTX ','1050:75,1050 Ti:75,1060 3GB:120,1060 6GB:120,1070:150,1070 Ti:180,1080:180,1080 Ti:250,1630:75,1650:75,1650 SUPER:100,1660:120,1660 SUPER:125,1660 Ti:120','RTX ','2060:160,2060 SUPER:175,2070:175,2070 SUPER:215,2080:215,2080 SUPER:250,2080 Ti:250,3050:130,3060:170,3060 Ti:200,3070:220,3070 Ti:290,3080:320,3080 Ti:350,3090:350,3090 Ti:450,4060:115,4060 Ti:160,4070:200,4070 SUPER:220,4070 Ti:285,4070 Ti SUPER:285,4080:320,4080 SUPER:320,4090:450,5050:130,5060:145,5060 Ti:180,5070:250,5070 Ti:300,5080:360,5090:575'],
AMD:['RX ','550:50,560:80,570:150,580:185,590:225,Vega 56:210,Vega 64:295,5500 XT:130,5600 XT:150,5700:180,5700 XT:225,6400:53,6500 XT:107,6600:132,6600 XT:160,6650 XT:180,6700:175,6700 XT:230,6750 XT:250,6800:250,6800 XT:300,6900 XT:300,6950 XT:335,7600:165,7600 XT:190,7700 XT:245,7800 XT:263,7900 GRE:260,7900 XT:315,7900 XTX:355,9060 XT:160,9070:220,9070 XT:304','Radeon ','VII:300'],
Intel:['Arc ','A310:75,A380:75,A580:185,A750:225,A770:225,B570:150,B580:190','UHD Graphics ','610:0,630:0,730:0,750:0,770:0','Iris Xe Graphics ','80EU:0,96EU:0','Arc Graphics ','7-core:0,8-core:0,130V:0,140V:0,140T:0']
}).map(([k,a]) => [k, a.flatMap((x,i) => i%2 ? x.split(',').map(y => { const [m,w] = y.split(':'); return [a[i-1]+m, +w]; }) : [])]));
// Cinebench R23 çoklu çekirdek için yaklaşık referanslar
const REF = {'i7-7700K':6300,'i7-8700K':9000,'i7-9700K':9500,'i5-10400F':8200,'i5-11400F':9800,'i5-12400F':12300,'i5-12600K':17500,'i5-13400F':16000,'i5-13600K':24000,'i5-14400F':16500,'i5-14600K':24500,'i7-12700K':22500,'i7-13700K':30500,'i7-14700K':35000,'i9-13900K':39000,'i9-14900K':40000,'5 245K':25500,'7 265K':36000,'9 285K':42000,'5 2600':7000,'5 3600':9200,'5 5600':10800,'5 5600X':11000,'7 5800X':15000,'7 5800X3D':14500,'9 5900X':21000,'5 7600X':15000,'7 7700X':19500,'7 7800X3D':18000,'9 7950X':37500,'7 9700X':20000,'7 9800X3D':23000,'9 9950X':42000};
// Her bileşen: araçlar, test adımları (tr|en|ru), istenen değerler
const BM = {
cpu:{n:'CPU',min:'≈ 15',tools:[['Cinebench R23','https://www.maxon.net/en/downloads'],['HWiNFO','https://www.hwinfo.com/download/']],
how:[
"Hazırlık: Açık işlerini kaydet, oyunları ve ağır arka plan uygulamalarını kapat. Dizüstü bilgisayarı adaptöre bağla.|Prepare: save your work and close games and heavy background apps. Plug in a laptop.|Подготовка: сохраните работу, закройте игры и тяжёлые фоновые приложения. Подключите ноутбук к адаптеру.",
"HWiNFO’yu Sensors-only modunda aç; CPU Package veya işlemcine uygun Tctl/Tdie sensörünün Minimum/Maximum değerlerini sıfırla.|Open HWiNFO in Sensors-only mode and reset the min/max values for CPU Package or the appropriate Tctl/Tdie sensor.|Откройте HWiNFO в режиме Sensors-only и сбросьте минимумы/максимумы нужного датчика CPU.",
"Cinebench R23’te File → Advanced benchmark seçeneğini aç. Karşılaştırma yapacaksan test süresini ve koşullarını her ölçümde aynı tut.|Enable File → Advanced benchmark in Cinebench R23. Keep test duration and conditions the same between comparisons.|Включите File → Advanced benchmark. Для сравнения сохраняйте одинаковые длительность и условия теста.",
"CPU Multi Core testini çalıştır, ardından Single Core testini ayrı çalıştır. Skorları kaydet.|Run CPU Multi Core, then run Single Core separately. Record both scores.|Запустите CPU Multi Core, затем отдельно Single Core. Запишите оба результата.",
"HWiNFO’dan en yüksek sıcaklığı, Effective Clock ve CPU Package Power değerlerini kaydet. Thermal Throttling göstergesinin Yes/No durumunu not et.|Record max temperature, Effective Clock and CPU Package Power in HWiNFO. Note whether Thermal Throttling is Yes or No.|Запишите максимальную температуру, Effective Clock, CPU Package Power и состояние Thermal Throttling.",
"Sıcaklık sınırını işlemci modelinin üretici teknik verisiyle karşılaştır. Tek bir sıcaklık değeri tek başına arıza veya düşük performans kanıtı değildir.|Compare temperature with the processor maker’s specification. One temperature value alone does not prove a fault or poor performance.|Сравните температуру со спецификацией производителя. Одно значение температуры само по себе не доказывает неисправность."
],
ask:[['multi','Multi Core skoru|Multi Core score|Балл Multi Core'],['single','Single Core skoru|Single Core score|Балл Single Core'],['temp','En yüksek CPU sıcaklığı °C|Peak CPU temperature °C|Максимальная температура CPU °C'],['throttle','HWiNFO Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO Thermal Throttling (Yes/No/Unknown)|HWiNFO Thermal Throttling (Да/Нет/Неизвестно)']]},
gpu:{n:'GPU',min:'≈ 15–25',tools:[['FurMark','https://geeks3d.com/furmark/','Ana test · yoğun yük ve termal davranış|Primary test · heavy load and thermal behaviour|Основной тест · высокая нагрузка и температура'],['3DMark Demo','https://store.steampowered.com/app/223850/3DMarkDemo/?l=turkish','İsteğe bağlı · grafik performans puanı|Optional · graphics performance score|Необязательно · оценка графической производительности'],['HWiNFO','https://www.hwinfo.com/download/','Sensör takibi|Sensor monitoring|Мониторинг датчиков']],
how:[
"Hazırlık: Açık işlerini kaydet, oyunları ve GPU kullanan ağır uygulamaları kapat. Test boyunca bilgisayarın başında kal; dizüstü bilgisayarı üreticinin adaptörüyle kullan.|Prepare: save your work, close games and GPU-heavy apps, and stay with the PC throughout. Use the laptop maker’s power adapter.|Подготовка: сохраните работу, закройте игры и ресурсоёмкие GPU-приложения. Оставайтесь рядом с ПК; ноутбук подключите к штатному адаптеру.",
"HWiNFO’yu Sensors-only modunda aç. GPU Temperature, Hot Spot, VRAM Temperature (varsa), GPU Clock, GPU Power ve Fan sensörlerinin minimum/maksimum değerlerini sıfırla.|Open HWiNFO in Sensors-only mode. Reset min/max values for GPU Temperature, Hot Spot, VRAM Temperature if available, GPU Clock, GPU Power and Fan.|Откройте HWiNFO в режиме Sensors-only. Сбросьте минимальные/максимальные значения температуры GPU, Hot Spot, VRAM (если доступно), частоты, мощности и вентилятора.",
"Ana yük/termal kontrolü olarak FurMark 2’yi aç. Varsayılan ayarlarla, ekran kartına uygun standart bir test seç; test modunu, çözünürlüğü ve süreyi not et. FurMark yoğun sentetik yük oluşturur ve oyun performans puanının yerine geçmez.|Use FurMark 2 as the primary load/thermal check. Choose a standard test suitable for the GPU at default settings; note its mode, resolution and duration. FurMark creates a heavy synthetic load and is not a gaming-performance score.|Используйте FurMark 2 как основной тест нагрузки и температуры. Выберите стандартный тест для GPU с настройками по умолчанию; запишите режим, разрешение и длительность. FurMark создаёт интенсивную синтетическую нагрузку и не является оценкой игровой производительности.",
"İsteğe bağlı grafik performansı ölçümü için Steam’deki ücretsiz 3DMark Demo’yu aç. Demo sürümünde erişilebilen GPU testlerinden uygun olanı seç; test adını, çözünürlüğü ve sonucu kaydet. Time Spy/Fire Strike gibi testlerde toplam puan yerine Graphics Score alanını gir.|For an optional graphics-performance measurement, use the free 3DMark Demo on Steam. Choose an available GPU test in the Demo; record the test name, resolution and result. For tests such as Time Spy/Fire Strike, enter Graphics Score rather than the overall score.|Для дополнительного измерения графической производительности используйте бесплатную демоверсию 3DMark в Steam. Выберите доступный GPU-тест и запишите его название, разрешение и результат. В тестах Time Spy/Fire Strike вводите Graphics Score, а не общий балл.",
"Görüntü bozulması, donma, sürücü sıfırlanması, olağandışı ses/koku veya üreticinin belirttiği sıcaklık/güç uyarısı görülürse testi hemen durdur. Testleri gözetimsiz bırakma ve gereksiz yere tekrarlama.|Stop immediately if you see artifacts, freezing, a driver reset, unusual noise/odour, or a maker-specified temperature/power warning. Do not leave tests unattended or repeat them unnecessarily.|Немедленно остановите тест при артефактах, зависании, сбросе драйвера, необычном шуме/запахе или предупреждении производителя по температуре/мощности. Не оставляйте тест без присмотра и не повторяйте его без необходимости.",
"HWiNFO’dan maksimum GPU/Hot Spot/VRAM sıcaklıklarını, GPU Clock, güç, fan hızını ve varsa Thermal/Power Limit durumunu kaydet. Tek bir sıcaklığı evrensel eşikle değerlendirme; kart modelinin üretici sınırlarını esas al.|Record max GPU/Hot Spot/VRAM temperatures, GPU Clock, power, fan speed and Thermal/Power Limit status if available. Do not judge one temperature against a universal threshold; use the exact card maker’s limits.|Запишите максимальные температуры GPU/Hot Spot/VRAM, частоту, мощность, скорость вентилятора и состояние Thermal/Power Limit, если доступно. Не используйте универсальный температурный порог; учитывайте ограничения производителя конкретной карты."
],
ask:[['fmMode','FurMark 2 test modu/preseti|FurMark 2 test mode/preset|Режим/пресет FurMark 2'],['mins','FurMark test süresi (dakika)|FurMark test duration (minutes)|Длительность FurMark (минуты)'],['fm','FurMark 2 puanı (benchmark modu kullandıysan)|FurMark 2 score (if benchmark mode was used)|Балл FurMark 2 (если использовался benchmark)'],['markTest','3DMark Demo test adı (Time Spy, Fire Strike vb.)|3DMark Demo test name (Time Spy, Fire Strike, etc.)|Название теста 3DMark Demo (Time Spy, Fire Strike и т. д.)'],['markScore','3DMark GPU Graphics Score / GPU puanı|3DMark GPU Graphics Score / GPU score|Graphics Score / балл GPU в 3DMark'],['temp','GPU sıcaklığı °C|GPU temperature °C|Температура GPU °C'],['hot','GPU Hot Spot °C|GPU hot spot °C|Hot Spot GPU °C'],['vram','VRAM sıcaklığı °C (varsa)|VRAM temperature °C (if available)|Температура VRAM °C (если доступно)'],['fan','Fan hızı % (varsa)|Fan speed % (if available)|Скорость вентилятора % (если доступно)'],['throttle','HWiNFO GPU Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO GPU Thermal Throttling (Yes/No/Unknown)|HWiNFO GPU Thermal Throttling (Да/Нет/Неизвестно)'],['artifacts','Görüntü hatası/donma/sürücü sıfırlanması (Evet/Hayır)|Artifacts/freeze/driver reset (Yes/No)|Артефакты/зависание/сброс драйвера (Да/Нет)']]},
ram:{n:'RAM',min:'10–60+',tools:[['AIDA64','https://www.aida64.com/downloads'],['HWiNFO','https://www.hwinfo.com/download/'],['Prime95','https://www.mersenne.org/download/']],
how:[
"Hazırlık: Açık işlerini kaydet. RAM kapasitesini, çalışan MT/s hızını ve BIOS’ta XMP/EXPO durumunu not et.|Prepare: save your work. Note RAM capacity, current MT/s and XMP/EXPO status in BIOS.|Подготовка: сохраните работу. Запишите объём RAM, текущую скорость MT/s и состояние XMP/EXPO.",
"Bant genişliği ve gecikme ölçümü için AIDA64 → Tools → Cache & Memory Benchmark bölümünü aç. Read, Write, Copy ve Latency sonuçlarını kaydet.|For bandwidth and latency, open AIDA64 → Tools → Cache & Memory Benchmark. Record Read, Write, Copy and Latency.|Для пропускной способности и задержки откройте AIDA64 → Tools → Cache & Memory Benchmark. Запишите Read, Write, Copy и Latency.",
"Kararlılık testi ayrı bir işlemdir. İstersen Prime95 Blend kullan; bu hız benchmarkı değildir ve CPU’yu da yükler.|Stability testing is separate. You may use Prime95 Blend; it is not a speed benchmark and also loads the CPU.|Проверка стабильности — отдельная задача. Можно использовать Prime95 Blend; это не тест скорости, он также нагружает CPU.",
"Prime95 sırasında hata, duran worker veya sistem kararsızlığı görülürse testi durdur ve sonucu kaydet. Hatasız bir oturum tek başına mutlak kararlılık garantisi değildir.|Stop and record the test if Prime95 reports errors, stopped workers or system instability. One error-free session is not an absolute stability guarantee.|Остановите и запишите результат, если Prime95 сообщает об ошибках, остановленных потоках или нестабильности. Один успешный сеанс не гарантирует абсолютную стабильность.",
"HWiNFO’dan CPU sıcaklığı ve varsa DIMM sıcaklığını kaydet. Sıcaklığı modül/işlemci üreticisinin sınırlarıyla karşılaştır.|Record CPU temperature and DIMM temperature if available. Compare them with the module/CPU maker’s specifications.|Запишите температуру CPU и DIMM, если доступно. Сравните со спецификациями производителя."
],
ask:[['speed','Çalışan RAM hızı MT/s|Current RAM speed MT/s|Текущая скорость RAM MT/s'],['rated','Kitin ilan edilen hızı MT/s|Rated kit speed MT/s|Заявленная скорость комплекта MT/s'],['read','AIDA64 Read MB/s|AIDA64 Read MB/s|AIDA64 Read МБ/с'],['write','AIDA64 Write MB/s|AIDA64 Write MB/s|AIDA64 Write МБ/с'],['copy','AIDA64 Copy MB/s|AIDA64 Copy MB/s|AIDA64 Copy МБ/с'],['latency','AIDA64 Latency ns|AIDA64 Latency ns|AIDA64 Latency нс'],['mins','Prime95 test süresi (dk)|Prime95 test time (min)|Время Prime95 (мин)'],['err','Raporlanan hata sayısı|Reported error count|Число ошибок'],['temp','CPU sıcaklığı °C|CPU temperature °C|Температура CPU °C'],['throttle','HWiNFO CPU Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO CPU Thermal Throttling (Yes/No/Unknown)|HWiNFO CPU Thermal Throttling (Да/Нет/Неизвестно)']]},
ssd:{n:'SSD',min:'≈ 5',tools:[['CrystalDiskMark','https://crystalmark.info/en/software/crystaldiskmark/'],['CrystalDiskInfo','https://crystalmark.info/en/software/crystaldiskinfo/']],
how:[
"Hazırlık: Büyük indirme/kopyalama işlemlerini durdur ve test edeceğin diski seç. Aynı disk üzerinde başka ağır iş çalıştırma.|Prepare: stop large downloads/copies, select the target drive and avoid other heavy I/O on it.|Подготовка: остановите большие загрузки/копирования, выберите диск и не выполняйте на нём другую тяжёлую работу.",
"CrystalDiskInfo’da SMART genel durumunu, sıcaklığı ve model bilgisini kontrol et. Sağlık yüzdesinin hangi SMART alanından geldiğini not et.|In CrystalDiskInfo, check SMART overall status, temperature and model. Note which SMART field the health percentage represents.|В CrystalDiskInfo проверьте общий SMART-статус, температуру и модель. Уточните, какое поле SMART означает процент здоровья.",
"CrystalDiskMark’ta doğru diski seç. Varsayılan test profilini ve test boyutunu not ederek tek bir standart tur çalıştır.|Select the correct drive in CrystalDiskMark. Run one standard pass and note the test profile and size.|Выберите правильный диск в CrystalDiskMark. Выполните один стандартный запуск и запишите профиль и размер теста.",
"SEQ1M okuma/yazma sonuçlarını kaydet. Katalog hızıyla kıyaslarken üreticinin kullandığı test koşullarının aynı olmayabileceğini unutma.|Record SEQ1M read/write. Remember the maker’s rated speed may use different test conditions.|Запишите SEQ1M чтение/запись. Условия теста производителя могут отличаться.",
"Testi art arda tekrarlama. Yazma yükü, sıcaklık, doluluk, SLC önbelleği ve güç yönetimi sonuçları etkileyebilir.|Do not repeat tests back-to-back. Write load, temperature, fill level, SLC cache and power management can affect results.|Не повторяйте тесты подряд. На результат влияют запись, температура, заполнение, SLC-кэш и управление питанием."
],
ask:[['status','SMART genel durum (İyi/Dikkat/Kötü/Bilinmiyor)|SMART overall status (Good/Caution/Bad/Unknown)|Общий статус SMART (Хорошо/Внимание/Плохо/Неизвестно)'],['health','Kalan sağlık/ömür % (araç açıkça veriyorsa)|Remaining health/life % (only if explicitly reported)|Оставшееся здоровье/ресурс % (если явно указано утилитой)'],['temp','Disk sıcaklığı °C|Drive temperature °C|Температура диска °C'],['read','SEQ1M okuma MB/s|SEQ1M read MB/s|SEQ1M чтение МБ/с'],['write','SEQ1M yazma MB/s|SEQ1M write MB/s|SEQ1M запись МБ/с']]}
};
// Rapor satırı: l (0 iyi, 1 dikkat, 2 sorun), h başlık, t açıklama, tips öneriler. Metinler tr|en|ru
function analyse(c, model, v, T) {
  const out = [];
  const P = x => T(...x.split('|'));
  const add = (l,h,t,...tips) => out.push({l, h:P(h), t:P(t), tips:tips.map(P)});
  // Accept Turkish/English decimal and thousands separators: 23.500 -> 23500, 83,5 -> 83.5.
  const num = k => {
    let raw = String(v[k] ?? '').trim().replace(/\s+/g,'').replace(/[^\d,.-]/g,'');
    if (!raw || !/[\d]/.test(raw)) return NaN;
    const comma = raw.lastIndexOf(','), dot = raw.lastIndexOf('.');
    if (comma >= 0 && dot >= 0) {
      const decimal = comma > dot ? ',' : '.';
      raw = raw.replace(/[.,]/g, (m, offset) => m === decimal && offset === (decimal === ',' ? comma : dot) ? '.' : '');
    } else if (comma >= 0) {
      raw = /^-?\d{1,3}(,\d{3})+$/.test(raw) ? raw.replace(/,/g,'') : raw.replace(',','.');
    } else if (dot >= 0) {
      raw = /^-?\d{1,3}(\.\d{3})+$/.test(raw) ? raw.replace(/\./g,'') : raw;
    }
    const n = Number(raw);
    return Number.isFinite(n) ? n : NaN;
  };
  const yes = k => /^(evet|yes|да|true|1)$/i.test(String(v[k] ?? '').trim());
  const no = k => /^(hayır|hayir|no|нет|false|0)$/i.test(String(v[k] ?? '').trim());
  const present = k => String(v[k] ?? '').trim() !== '';

  if (c==='cpu') {
    const temp=num('temp'), multi=num('multi'), single=num('single'), throttled=yes('throttle'), throttleKnown=yes('throttle')||no('throttle');
    const key=Object.keys(REF).find(k=>model.endsWith(k));
    if (multi>0 && key) {
      const pct=Math.round(multi/REF[key]*100), level=pct<80?2:pct<90?1:0;
      add(level,'Cinebench R23 Multi Core sonucu|Cinebench R23 Multi Core result|Результат Cinebench R23 Multi Core',
        `${multi} puan; kayıtlı yaklaşık referans ${REF[key]} puanın %${pct}’i. Bu referans kesin standart değildir; test süresi, soğutma, güç profili, BIOS ve arka plan yükü sonucu değiştirir.|${multi} points; ${pct}% of the stored rough reference ${REF[key]}. This is not a fixed standard; duration, cooling, power profile, BIOS and background load affect the result.|${multi} баллов; ${pct}% от ориентировочного значения ${REF[key]}. Это не строгий стандарт: на результат влияют длительность, охлаждение, питание, BIOS и фоновые процессы.`,
        ...(level?['Aynı Cinebench sürümü, test süresi ve benzer güç/soğutma koşullarıyla tekrar ölç; CPU Package Power ve Effective Clock değerlerini de karşılaştır.|Retest with the same Cinebench version, duration and comparable power/cooling; also compare CPU Package Power and Effective Clock.|Повторите тест с той же версией Cinebench, длительностью и сопоставимыми условиями; сравните CPU Package Power и Effective Clock.']:[]));
    } else if (multi>0) {
      add(1,'CPU referansı bulunamadı|No CPU reference available|Нет ориентира для CPU',`${multi} puan kaydedildi. Bu işlemci modeli için Lighter veritabanında doğrulanmış referans yok; yalnızca aynı model ve aynı test koşullarıyla karşılaştır.|${multi} points recorded. Lighter has no validated reference for this CPU; compare only with the same model and test conditions.|Записано ${multi} баллов. У Lighter нет проверенного ориентира для этой модели; сравнивайте только с той же моделью и условиями.`);
    }
    if (single>0) add(0,'Cinebench R23 Single Core sonucu|Cinebench R23 Single Core result|Результат Cinebench R23 Single Core',`${single} puan kaydedildi. Aynı işlemci modeli, test sürümü ve arka plan koşullarıyla karşılaştır.|${single} points recorded. Compare with the same CPU model, test version and background conditions.|Записано ${single} баллов. Сравнивайте с той же моделью CPU, версией теста и фоновыми условиями.`);
    if (temp>0) add(0,'CPU sıcaklığı kaydedildi|CPU temperature recorded|Температура CPU записана',`${temp} °C. Bu değer tek başına sorun veya yeterli soğutma kanıtı değildir. İşlemci modelinin üretici tarafından belirtilen sıcaklık sınırı, kullanılan sensör ve test sırasındaki davranışla birlikte değerlendirilmelidir.|${temp} °C. This value alone does not prove a fault or adequate cooling. Interpret it with the CPU maker’s temperature limit, sensor type and behaviour during the test.|${temp} °C. Само по себе это значение не доказывает неисправность или достаточность охлаждения. Учитывайте предел производителя, тип датчика и поведение во время теста.`);
    if (throttled) add(2,'CPU Thermal Throttling bildirildi|CPU thermal throttling reported|Сообщён Thermal Throttling CPU','HWiNFO test sırasında termal sınırlama bildirdi. Bu, işlemcinin ilgili koşullarda sıcaklık/limit yönetimine girdiğini gösterir; nedenini tek başına belirlemez.|HWiNFO reported thermal throttling during the test. This shows the CPU reached a thermal/limit-management condition, but does not identify the cause by itself.|HWiNFO сообщил о термальном ограничении во время теста. Это указывает на срабатывание ограничения, но само по себе не определяет причину.','Soğutucu montajını, fan/pompa çalışmasını, hava akışını ve işlemci üreticisinin sıcaklık/güç sınırlarını incele.|Check cooler mounting, fan/pump operation, airflow and the CPU maker’s thermal/power limits.|Проверьте установку кулера, вентиляторы/помпу, воздушный поток и пределы производителя.');
    else if (throttleKnown) add(0,'CPU Thermal Throttling bildirilmedi|No CPU thermal throttling reported|Thermal Throttling CPU не обнаружен','Girilen HWiNFO verisine göre test sırasında Thermal Throttling bildirilmedi.|Based on the HWiNFO value entered, no thermal throttling was reported during the test.|По введённым данным HWiNFO термальное ограничение во время теста не отмечено.');
    else if (present('throttle')) add(1,'CPU sınırlama durumu belirsiz|CPU limit status unknown|Состояние ограничений CPU неизвестно','Thermal Throttling alanı Evet/Hayır olarak girilmedi. HWiNFO sensöründen tekrar kontrol et.|Thermal Throttling was not entered as Yes/No. Check the HWiNFO sensor again.|Поле Thermal Throttling не заполнено ответом Да/Нет. Проверьте датчик HWiNFO.');
    if (/i[3579]-1[34]\d{3}/i.test(model)) add(1,'Intel 13./14. nesil BIOS kontrolü|Intel 13th/14th Gen BIOS check|Проверка BIOS Intel 13/14-го поколения','Bu işlemci ailesinde anakart üreticisinin güncel BIOS sürümünü ve Intel varsayılan güç profillerini kontrol etmek faydalı olabilir.|For this CPU family, check the motherboard maker’s current BIOS and Intel default power settings.|Для этого семейства CPU полезно проверить актуальный BIOS платы и настройки питания Intel по умолчанию.','BIOS güncellemesini yalnızca tam anakart modeli ve üretici yönergeleri doğrulandıktan sonra değerlendir.|Consider a BIOS update only after verifying the exact motherboard model and maker instructions.|Рассматривайте обновление BIOS только после проверки точной модели платы и инструкций производителя.');
  }

  if (c==='gpu') {
    const furmark=num('fm'), furmarkMode=String(v.fmMode??'').trim(), mins=num('mins'), markScore=num('markScore'), markTest=String(v.markTest??'').trim(), temp=num('temp'), hot=num('hot'), vram=num('vram'), fan=num('fan'), throttled=yes('throttle'), throttleKnown=yes('throttle')||no('throttle');
    if (present('fmMode')) add(0,'FurMark 2 test bilgisi|FurMark 2 test details|Параметры теста FurMark 2',`Test modu/preseti: ${furmarkMode}. Sonuçları aynı GPU modeli, FurMark sürümü, çözünürlük ve test moduyla karşılaştır.|Test mode/preset: ${furmarkMode}. Compare only with the same GPU model, FurMark version, resolution and test mode.|Режим/пресет: ${furmarkMode}. Сравнивайте только с той же моделью GPU, версией FurMark, разрешением и режимом теста.`);
    if (mins>0) add(0,'FurMark test süresi|FurMark test duration|Длительность теста FurMark',`${mins} dakika kaydedildi. Bu süre tek başına kararlılık garantisi değildir; test sonucu sensörler ve olası hatalarla birlikte değerlendirilmelidir.|${mins} minutes recorded. Duration alone does not prove stability; interpret it with sensor data and any reported errors.|Записано ${mins} минут. Одна длительность не гарантирует стабильность; оценивайте её вместе с датчиками и зарегистрированными ошибками.`);
    if (furmark>0) add(0,'FurMark 2 benchmark sonucu|FurMark 2 benchmark result|Результат benchmark FurMark 2',`${furmark} puan kaydedildi. Yalnızca aynı GPU modeli, FurMark sürümü, test modu, çözünürlük ve ayarlarla karşılaştır. Bu puan farklı modlardaki stres testleriyle kıyaslanamaz.|${furmark} points recorded. Compare only with the same GPU model, FurMark version, test mode, resolution and settings. Scores from different stress-test modes are not comparable.|Записано ${furmark} баллов. Сравнивайте только с той же моделью GPU, версией FurMark, режимом, разрешением и настройками. Баллы разных режимов стресс-теста несопоставимы.`);
    if (markTest) add(0,'3DMark Demo test bilgisi|3DMark Demo test details|Данные теста 3DMark Demo',`Seçilen test: ${markTest}. Sonuçları yalnızca aynı 3DMark testi, sürümü, çözünürlük ve ayarlarla karşılaştır.|Selected test: ${markTest}. Compare only with the same 3DMark test, version, resolution and settings.|Выбранный тест: ${markTest}. Сравнивайте только с тем же тестом 3DMark, версией, разрешением и настройками.`);
    if (markScore>0) add(0,'3DMark Demo GPU performans sonucu|3DMark Demo GPU performance result|Результат GPU в 3DMark Demo',`${markScore} puan kaydedildi. Time Spy veya Fire Strike gibi testlerde GPU Graphics Score alanını kullan; toplam 3DMark puanını GPU puanıyla karıştırma. Sonuçları aynı test, GPU modeli, sürücü ve ayarlarla karşılaştır.|${markScore} points recorded. For tests such as Time Spy or Fire Strike, use the GPU Graphics Score; do not confuse the overall 3DMark score with the GPU score. Compare using the same test, GPU model, driver and settings.|Записано ${markScore} баллов. В тестах Time Spy или Fire Strike используйте GPU Graphics Score; не путайте общий балл 3DMark с оценкой GPU. Сравнивайте при том же тесте, модели GPU, драйвере и настройках.`);
    if (temp>0) add(0,'GPU sıcaklığı kaydedildi|GPU temperature recorded|Температура GPU записана',`${temp} °C. Core sıcaklığı kart modeline ve sensöre göre yorumlanmalıdır; tek bir evrensel eşik kullanılamaz.|${temp} °C. Interpret core temperature using the exact card model and sensor; there is no universal threshold.|${temp} °C. Температуру ядра нужно оценивать по конкретной модели и датчику; универсального порога нет.`);
    if (hot>0) add(0,'GPU Hot Spot kaydedildi|GPU hot spot recorded|Hot Spot GPU записан',`${hot} °C. Core–Hot Spot farkını kart üreticisinin teknik bilgileri, kart modeli ve yük koşullarıyla birlikte değerlendir.|${hot} °C. Interpret the core-to-hot-spot delta with the card maker’s specifications, exact model and load conditions.|${hot} °C. Оценивайте разницу Core–Hot Spot с учётом спецификации производителя, модели и нагрузки.`);
    if (vram>0) add(0,'VRAM sıcaklığı kaydedildi|VRAM temperature recorded|Температура VRAM записана',`${vram} °C. Sınırlar bellek türüne ve ekran kartı modeline göre değişir; üretici verisi olmadan otomatik sorun kararı verilmez.|${vram} °C. Limits vary by memory type and GPU model; do not automatically classify it as a problem without maker data.|${vram} °C. Пределы зависят от типа памяти и модели GPU; без данных производителя нельзя автоматически считать это проблемой.`);
    if (fan>=0 && present('fan')) add(0,'GPU fan bilgisi kaydedildi|GPU fan data recorded|Данные вентилятора GPU записаны',`Fan hızı %${fan}. Bu değer fan eğrisi, sıcaklık ve kartın soğutma tasarımıyla birlikte yorumlanmalıdır.|Fan speed ${fan}%. Interpret it with the fan curve, temperature and cooler design.|Скорость вентилятора ${fan}%. Оценивайте вместе с кривой, температурой и конструкцией охлаждения.`);
    if (throttled) add(2,'GPU Thermal Throttling bildirildi|GPU thermal throttling reported|Сообщён Thermal Throttling GPU','HWiNFO test sırasında termal sınırlama bildirdi. Sensörün adını ve limit nedenini incele.|HWiNFO reported thermal throttling during the test. Review the sensor name and limit reason.|HWiNFO сообщил о термальном ограничении. Проверьте имя датчика и причину лимита.','Fanların çalışmasını, kartın hava akışını ve üreticinin sıcaklık sınırlarını kontrol et. Güç limitini gelişigüzel düşürme.|Check fan operation, card airflow and maker temperature limits. Do not arbitrarily lower the power limit.|Проверьте вентиляторы, обдув карты и температурные пределы производителя. Не снижайте лимит мощности произвольно.');
    else if (throttleKnown) add(0,'GPU Thermal Throttling bildirilmedi|No GPU thermal throttling reported|Thermal Throttling GPU не обнаружен','Girilen HWiNFO verisine göre test sırasında termal sınırlama bildirilmedi.|Based on the HWiNFO value entered, no thermal throttling was reported during the test.|По введённым данным HWiNFO термальное ограничение во время теста не отмечено.');
    if (yes('artifacts')) add(2,'Görüntü hatası veya sürücü sıfırlanması bildirildi|Artifacts or driver reset reported|Сообщены артефакты или сброс драйвера','Test sırasında görüntü bozulması, donma veya sürücü sıfırlanması yaşandı. Bu tek başına GPU arızasını kanıtlamaz; ayar, sürücü, güç ve sıcaklık koşulları birlikte incelenmeli.|Artifacts, a freeze or a driver reset occurred. This alone does not prove GPU failure; settings, driver, power and temperature should be reviewed together.|Во время теста были артефакты, зависание или сброс драйвера. Это само по себе не доказывает отказ GPU; проверьте настройки, драйвер, питание и температуру.','Testi durdur; fabrika varsayılanı ayarlarda ve üretici sürücüsüyle yeniden değerlendir. Tekrarlarsa üretici tanılamasına/servise başvur.|Stop the test; reassess at stock settings with the maker’s driver. If it repeats, use vendor diagnostics or service.|Остановите тест; проверьте на заводских настройках с драйвером производителя. При повторении обратитесь к диагностике производителя/в сервис.');
    else if (present('artifacts')) add(0,'Görüntü hatası bildirilmedi|No artifacts reported|Артефакты не отмечены','Girilen bilgiye göre test sırasında görüntü hatası, donma veya sürücü sıfırlanması yaşanmadı.|Based on the entered information, no artifact, freeze or driver reset occurred during the test.|По введённым данным артефактов, зависания или сброса драйвера во время теста не было.');
  }

  if (c==='ram') {
    const speed=num('speed'), rated=num('rated'), errors=num('err'), mins=num('mins'), temp=num('temp');
    const read=num('read'), write=num('write'), copy=num('copy'), latency=num('latency');
    if (errors>0) add(2,'Bellek testinde hata bildirildi|Memory test error reported|Сообщена ошибка теста памяти',`${errors} hata girildi. Bu, test koşullarında bellek alt sisteminin hatasız çalışmadığını gösterir; tek başına arızalı modülü belirlemez.|${errors} errors were entered. Memory was not error-free under these conditions; this alone does not identify a faulty module.|Указано ошибок: ${errors}. Память не прошла тест без ошибок; это не определяет неисправный модуль.`, 'Önce varsayılan bellek ayarlarında tekrar test et; ardından modülleri, BIOS uyumluluğunu ve bellek kontrolcüsünü incele.|Retest at default memory settings first, then review modules, BIOS compatibility and the memory controller.|Сначала повторите тест на настройках памяти по умолчанию, затем проверьте модули, совместимость BIOS и контроллер памяти.');
    else if (mins>0) add(0,'Bellek kararlılık testi süresi|Memory stability-test duration|Длительность теста стабильности памяти',`${mins} dakika kaydedildi. Hata bildirilmemesi olumlu bir bulgudur ancak kısa/tek oturum tüm kullanım koşullarında kararlılığı garanti etmez.|${mins} minutes recorded. No reported errors is positive, but one session does not guarantee stability in every workload.|Записано ${mins} минут. Отсутствие ошибок — хороший признак, но один сеанс не гарантирует стабильность во всех нагрузках.`);
    const vals=[['Read',read,'MB/s'],['Write',write,'MB/s'],['Copy',copy,'MB/s'],['Latency',latency,'ns']].filter(x=>Number.isFinite(x[1])&&x[1]>0);
    if (vals.length) add(0,'RAM bant genişliği ve gecikme|RAM bandwidth and latency|Пропускная способность и задержка RAM',vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Sonuçları aynı platform, bellek hızı, zamanlama ve AIDA64 sürümüyle karşılaştır.|'+vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Compare on the same platform, memory speed, timings and AIDA64 version.|'+vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Сравнивайте на той же платформе, частоте, таймингах и версии AIDA64.');
    if (speed>0 && rated>0) {
      const pct=Math.round(speed/rated*100);
      add(pct<90?1:0,'RAM çalışma hızı|RAM operating speed|Рабочая скорость RAM',`${speed} MT/s girildi; kitin ilan edilen hızı ${rated} MT/s (%${pct}). İlan edilen profil hızı her CPU/anakart kombinasyonunda garanti değildir.|${speed} MT/s entered; the kit’s rated profile is ${rated} MT/s (${pct}%). The rated profile is not guaranteed on every CPU/motherboard combination.|Указано ${speed} MT/s; заявленный профиль комплекта — ${rated} MT/s (${pct}%). Он не гарантируется для каждой комбинации CPU и платы.`,...(pct<90?['BIOS’ta XMP/EXPO durumunu, anakart QVL listesini ve işlemci bellek denetleyicisi desteğini kontrol et. Profili açmadan önce kararlılığı değerlendir.|Check XMP/EXPO, the motherboard QVL and CPU memory-controller support. Consider stability before enabling a profile.|Проверьте XMP/EXPO, список QVL платы и поддержку контроллера памяти CPU. Перед включением профиля оцените стабильность.']:[]));
    }
    if (temp>0) add(0,'CPU sıcaklığı RAM testi sırasında kaydedildi|CPU temperature recorded during RAM test|Температура CPU во время теста RAM',`${temp} °C. Bu CPU sensör değeridir; RAM modül sıcaklığıyla karıştırma. DIMM sensörü varsa ayrıca kaydet.|${temp} °C. This is a CPU sensor value, not RAM-module temperature. Record DIMM temperature separately if available.|${temp} °C. Это датчик CPU, а не модулей RAM. При наличии отдельно запишите температуру DIMM.`);
  }

  if (c==='ssd') {
    const status=String(v.status??'').trim().toLocaleLowerCase('tr').normalize('NFD').replace(/[\u0300-\u036f]/g,''), health=num('health'), temp=num('temp'), read=num('read'), write=num('write');
    if (/(kotu|kritik|bad|poor|unhealthy)/i.test(status)) add(2,'SMART sağlık uyarısı|SMART health warning|Предупреждение SMART','Disk aracı kötü/kritik durum bildiriyor. Önemli dosyaları hemen yedekle ve disk üreticisinin tanılama aracını kullan.|The drive utility reports a bad/critical state. Back up important files and use the drive maker’s diagnostic utility.|Утилита сообщает о плохом/критическом состоянии. Создайте резервную копию и запустите диагностику производителя.');
    else if (/(dikkat|uyari|caution|warning)/i.test(status)) add(1,'SMART dikkat uyarısı|SMART caution warning|Предупреждение SMART','Disk aracı dikkat/uyarı durumu bildiriyor. Hangi SMART özniteliğinin uyarı verdiğini ve üretici açıklamasını incele.|The drive utility reports a caution state. Review the SMART attribute and vendor explanation that triggered it.|Утилита сообщает предупреждение. Проверьте атрибут SMART и пояснение производителя.','Önemli verilerini yedekle.|Back up important data.|Сделайте резервную копию важных данных.');
    else if (/(iyi|good|healthy|ok)/i.test(status)) add(0,'SMART durumu iyi olarak raporlandı|SMART status reported as good|SMART сообщает о хорошем состоянии','Bu, aracın mevcut sağlık değerlendirmesidir; düzenli yedeklemenin yerini tutmaz.|This is the utility’s current health assessment; it does not replace regular backups.|Это текущая оценка утилиты; она не заменяет резервное копирование.');
    if (health>=0 && present('health')) add(0,'Kalan sağlık/ömür değeri kaydedildi|Remaining health/life value recorded|Записан остаточный ресурс',`%${health} girildi. Yalnızca CrystalDiskInfo veya üretici aracı açıkça kalan sağlık/ömür yüzdesi gösteriyorsa bu alanı kullan. NVMe “Percentage Used” kalan ömür yüzdesiyle aynı değildir.|${health}% entered. Use this only when the tool explicitly reports remaining health/life. NVMe “Percentage Used” is not the same as remaining life.|Введено ${health}%. Используйте это поле только для явно указанного остаточного ресурса. NVMe “Percentage Used” — не то же самое, что оставшийся ресурс.`);
    if (temp>0) add(0,'Disk sıcaklığı kaydedildi|Drive temperature recorded|Температура накопителя записана',`${temp} °C. Sıcaklık sınırları sürücü modeline ve sensöre göre değişir; üretici teknik verisiyle karşılaştır.|${temp} °C. Temperature limits vary by drive model and sensor; compare with maker specifications.|${temp} °C. Температурные пределы зависят от модели и датчика; сравните со спецификацией производителя.`);
    const nm=(v.name||'SSD').trim();
    for (const [got,rated,label] of [[read,num('rread'),'Okuma'],[write,num('rwrite'),'Yazma']]) {
      if (!(got>0)) continue;
      if (!(rated>0)) add(0,`${label} hızı kaydedildi|${label} speed recorded|Записана скорость ${label.toLowerCase()}`,`${got} MB/s. Katalog hızı girilmedi; karşılaştırma yapılmadı.|${got} MB/s. No rated speed was entered, so no comparison was made.|${got} МБ/с. Паспортная скорость не введена; сравнение не выполнено.`);
      else {
        const pct=Math.round(got/rated*100);
        add(pct<65?1:0,'Katalog hızına göre yaklaşık karşılaştırma|Approximate comparison with rated speed|Приблизительное сравнение с паспортной скоростью',`${nm}: ${got} MB/s; girilen katalog değeri ${rated} MB/s (%${pct}). Bu oran arıza teşhisi değildir; test profili, kuyruk derinliği, doluluk, sıcaklık, önbellek ve güç yönetimi sonucu etkiler.|${nm}: ${got} MB/s; entered rated value ${rated} MB/s (${pct}%). This ratio is not a fault diagnosis; profile, queue depth, fill level, temperature, cache and power management affect results.|${nm}: ${got} МБ/с; указано ${rated} МБ/с (${pct}%). Это не диагностика неисправности: влияют профиль, очередь, заполнение, температура, кэш и питание.`,...(pct<65?['Aynı test profili ve disk koşullarında tekrar ölç; üreticinin katalog hızının hangi koşullarda alındığını doğrula.|Retest with the same profile and drive conditions; verify the conditions used for the maker’s rated speed.|Повторите тест с тем же профилем и условиями; проверьте условия измерения паспортной скорости.']:[]));
      }
    }
  }
  if (!out.length) add(1,'Veri girilmedi|No data entered|Нет данных','Analiz için önceki adımda en az bir değer gir.|Enter at least one value in the previous step.|Введите хотя бы одно значение.');
  return out.sort((a,b)=>b.l-a.l);
}
class Component extends DCLogic {
state = { lang:'tr', dark:true, cat:-1, n:0, q:'', ap:{}, tag:'', modal:-1, page:'opt', g:-1, open:true, rp:true, menu:'', on:{} };
renderVals() {
const V = this.base(), s = this.state, q = s.q.trim(); if (!q) return {...V, searching:false};
const li = ['tr','en','ru'].indexOf(s.lang), low = x => String(x).toLocaleLowerCase(s.lang), has = (...a) => low(a.join(' ')).includes(low(q));
const go = o => () => this.setState({q:'', ...o, n:s.n+1});
const found = [
...V.groups.flatMap(g => g.items.map(r => ({t:r.t, where:V.optName+' · '+g.name, box:true, on:r.on, toggle:r.toggle, open:go({page:'opt'})}))),
...V.appGroups.flatMap(g => g.items.map(r => ({t:r.t, where:V.aName+' · '+g.name, box:true, on:r.on, toggle:r.toggle, open:go({page:'apps'})}))),
...V.guides.map((r,i) => ({...r, i})).filter(r => has(r.t,r.d)).map(r => ({t:r.t, where:V.gName, open:go({page:'guide', g:r.i})})),
...V.stApps.filter(a => has(a.name,a.pub)).map(a => ({t:a.name, where:V.stT, open:go({page:'start'})})),
...V.sys.flatMap(c => c.rows.filter(r => !c.manage && has(c.name,r.k,r.v)).map(r => ({t:r.k+': '+r.v, where:V.sName+' · '+c.name, open:go({page:'sys', scan:2})})))
];
return {...V, searching:true, isOpt:false, isApps:false, isGuide:false, isSys:false, isStart:false, isBench:false, found, none:!found.length,
foundT:found.length+[' sonuç',' results',' результатов'][li], noneT:['Sonuç bulunamadı.','Nothing found.','Ничего не найдено.'][li], openT:['Git','Open','Открыть'][li]};
}
base() {
const s = this.state, u = U[s.lang], li = ['tr','en','ru'].indexOf(s.lang), X = XT[li];
const sel = a => a ? {bg:'var(--ac)', fg:'var(--on)'} : {bg:'transparent', fg:'var(--fg)'};
const go = o => this.setState({q:'', ...o, n:s.n+1});
const groups = G.map(([name,list],gi) => ({gi, name:name.split('|')[li], items:list.map((x,i) => { const p = x.split('|'), k = gi+'-'+i; return {t:p[li], perm:IRR.includes(p[0]), permT:['Geri alınamaz','Can’t be undone','Нельзя отменить'][li], d:p[3].split('~')[li], color:p[4]==='a'?'var(--warn)':'var(--fg)', on:!!s.on[k], toggle:() => this.setState({on:pick(s.on,k)})}; }).filter(r => r.t.toLocaleLowerCase(s.lang).includes(s.q.toLocaleLowerCase(s.lang)))})).filter(g => (s.cat<0 || g.gi===s.cat) && g.items.length);
const all = G.flatMap(([,list],gi) => list.map((x,i) => { const p = x.split('|'); return {k:gi+'-'+i, tr:p[0], t:p[li], risk:p[4]==='a'||IRR.includes(p[0]), flag:p[4]}; }));
const inP = (x,i) => SETS[i].includes(x.tr);
const M = s.modal<0 ? null : {add:all.filter(x => inP(x,s.modal) && !s.on[x.k]), del:all.filter(x => !inP(x,s.modal) && s.on[x.k]), risk:all.filter(x => inP(x,s.modal) && x.risk)};
const W = [['Eklenecekler','Kaldırılacak seçimler','Dikkat: aşağıdaki işlemler sorun çıkarabilir','Silinen dosyalar ve kaldırılan uygulamalar geri yükleme noktasıyla geri gelmeyebilir.','Onaylıyorum','Vazgeç','Değişiklik yok','Seçimi temizle'],
['Will be added','Will be deselected','Caution: these can cause problems','Deleted files and removed apps may not come back with a restore point.','I approve','Cancel','No changes','Clear selection'],
['Будет добавлено','Будет снято','Внимание: возможны проблемы','Удалённые файлы и приложения могут не восстановиться из точки восстановления.','Подтверждаю','Отмена','Нет изменений','Сбросить']][li];
const svg = b => 'data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 30 20">'+b+'</svg>');
const F = { tr:svg('<path fill="#e30a17" d="M0 0h30v20H0z"/><circle cx="11" cy="10" r="5" fill="#fff"/><circle cx="12.3" cy="10" r="4" fill="#e30a17"/><path fill="#fff" d="M15 10l5-1.6-3 4.1V7.5l3 4.1z"/>'),
en:svg('<path fill="#012169" d="M0 0h30v20H0z"/><path stroke="#fff" stroke-width="4" d="M0 0l30 20M30 0L0 20"/><path stroke="#c8102e" stroke-width="1.6" d="M0 0l30 20M30 0L0 20"/><path stroke="#fff" stroke-width="7" d="M15 0v20M0 10h30"/><path stroke="#c8102e" stroke-width="4" d="M15 0v20M0 10h30"/>'),
ru:svg('<path fill="#fff" d="M0 0h30v7H0z"/><path fill="#0039a6" d="M0 7h30v6H0z"/><path fill="#d52b1e" d="M0 13h30v7H0z"/>') };
const moon = svg('<path fill="#4cc2ff" d="M17 2a8 8 0 1 0 6 13 7 7 0 0 1-6-13z"/>'), sun = svg('<g stroke="#e8a400" stroke-width="2"><circle cx="15" cy="10" r="4" fill="#e8a400"/><path d="M15 1v3M15 16v3M6 10h3M21 10h3M9 4l2 2M19 14l2 2M21 4l-2 2M11 14l-2 2"/></g>');
const tog = m => () => this.setState({menu:s.menu===m?'':m});
const sa = s.sa||{};
const stRows = [...ST].sort((a,b) => b[2]-a[2] || b[4]-a[4]).map(([name,pub,imp,cpu,ram]) => { const a = sa[name]||{}; const set = v => () => this.setState({sa:{...sa,[name]:{...a,...v}}});
return {name, pub, l:name[0], impact:[['Düşük','Low','Низкое'],['Orta','Medium','Среднее'],['Yüksek','High','Высокое']][imp-1][li], ic:['var(--mut)','var(--hd)','var(--warn)'][imp-1], cpu:a.stop?'0%':cpu+'%', ram:a.stop?'0 MB':ram+' MB',
status:a.stop?['Durduruldu','Stopped','Остановлено'][li]:a.eco?['Güç tasarrufunda','Efficiency mode','Экономия энергии'][li]:['Çalışıyor','Running','Работает'][li],
stopT:a.stop?['Başlat','Start','Запустить'][li]:['Durdur','Stop','Остановить'][li], stop:set({stop:!a.stop, eco:false}),
ecoT:a.eco?['Tasarrufu kapat','Turn saving off','Выкл. экономию'][li]:['Güç tasarrufu','Power saving','Экономия'][li], eco:set({eco:!a.eco}), canEco:!a.stop && name!=='Windows Güvenliği', canStop:name!=='Windows Güvenliği'}; });
return { theme:s.dark?'dark':'light', langIcon:F[s.lang], themeIcon:s.dark?moon:sun, langToggle:tog('lang'), themeToggle:tog('theme'), langOpen:s.menu==='lang', themeOpen:s.menu==='theme',
themes:[true,false].map(d => ({name:d?u[5]:u[4], icon:d?moon:sun, ...sel(d===s.dark), pick:() => this.setState({dark:d, menu:''})})),
isOpt:s.page==='opt', isGuide:s.page==='guide', goOpt:() => go({page:'opt'}), goGuide:() => go({page:'guide'}),
optBg:sel(s.page==='opt').bg, optFg:sel(s.page==='opt').fg, gBg:sel(s.page==='guide').bg, gFg:sel(s.page==='guide').fg, gName:['Rehberler','Guides','Руководства'][li],
videos:VID.map(([id,title,ch],i) => ({name:title||'Video '+(i+1)+' · başlık bekleniyor', ch:ch||'YouTube', hue:'hsl('+(200+i*17)+' 55% 30%)', bd:s.vid===i?'var(--ac)':'var(--line)', pick:() => this.setState({vid:s.vid===i?null:i})})),
vOpen:s.vid!=null, vName:s.vid!=null ? VID[s.vid][1]||'Video '+(s.vid+1) : '', vUrl:s.vid!=null ? 'https://www.youtube.com/watch?v='+VID[s.vid][0] : '',
vSum:s.vid!=null ? (VID[s.vid][3].length ? VID[s.vid][3] : ['Bu videonun özeti henüz eklenmedi.']) : [],
written:['Yazılı rehberler','Written guides','Текстовые гайды'][li],
vT:['Videoyu izle','Watch video','Смотреть видео'][li], vNo:['Video bağlantısı eklenecek','Video link to be added','Видео будет добавлено'][li],
guides:R[s.lang].map(([t,d],i) => ({t, d, video:VIDEOS[i]||'', noVideo:!VIDEOS[i], open:s.g===i, toggle:() => this.setState({g:s.g===i?-1:i})})),
isApps:s.page==='apps', goApps:() => go({page:'apps'}), aBg:sel(s.page==='apps').bg, aFg:sel(s.page==='apps').fg, aName:['Uygulamalar','Apps','Приложения'][li],
appGroups:APPS.map(([n,list],gi) => ({name:n.split('|')[li], items:list.filter(x => x[0].toLowerCase().includes(s.q.toLowerCase()) && (!s.tag || (META[x[0]]||[''])[0].includes(s.tag))).map(([t,d]) => { const [tg='',c='',ar=''] = META[t]||[];
const T = [...tg].map(k => TAG[k][li]).join(' · ') || X[0];
return {t, os:tg.includes('O'), bd:s.ap[t]?'var(--ac)':'var(--line)', bg:s.ap[t]?'rgba(0,120,212,.28)':'var(--card)', l:t.replace('.','')[0], hue:'hsl('+(gi*37+200)%360+' 60% 42%)', tags:T, d:d.split('/')[li], lic:X[1]+': '+(c?X[{y:2,k:3,p:4}[c]]:X[0]), arch:ar==='a'?'x64 · ARM64':'ARM64: '+X[0], on:!!s.ap[t], toggle:() => this.setState({ap:{...s.ap,[t]:!s.ap[t]}})}; })})).filter(g => g.items.length).map(g => { const shut = !!(s.fold||{})[g.name]; return {...g, shown:shut?[]:g.items, sign:shut?'+':'−', fold:() => this.setState({fold:{...(s.fold||{}),[g.name]:!shut}})}; }),
chips:['',...Object.keys(TAG)].map(k => ({name:k?TAG[k][li]:u[0], ...sel(s.tag===k), pick:() => go({tag:k})})),
updateT:['Güncelle','Update','Обновить'][li]+' ('+Object.values(s.ap).filter(Boolean).length+')', update:() => this.setState({upd:true}), umsg:s.upd?['Taslakta güncelleme yapılmaz; PowerShell sürümünde seçilenler güncellenecek.','No real update in this draft; the PowerShell version will update the selection.','В макете обновления нет; это сделает версия PowerShell.'][li]:'',
appClear:() => this.setState({ap:{}}), install:['İndir','Install','Установить'][li]+' ('+Object.values(s.ap).filter(Boolean).length+')',
isSys:s.page==='sys', goSys:() => go({page:'sys'}), sBg:sel(s.page==='sys'||s.page==='start').bg, sFg:sel(s.page==='sys'||s.page==='start').fg, sName:['Sistem','System','Система'][li],
sysT:['Sistem Analizi','System analysis','Анализ системы'][li], sysSub:['Donanım ve Windows bilgileri bu bilgisayardan taranır. Bazı sensörler için ek araç gerekebilir.','Hardware and Windows information is read from this PC. Some sensors may require an additional tool.','Сведения о железе и Windows считываются с этого ПК. Для некоторых датчиков может понадобиться дополнительная программа.'][li],
scanT:['Analizi başlat','Run analysis','Начать анализ'][li], wait:['Bilgisayar inceleniyor…','Checking your PC…','Проверяем компьютер…'][li], scanning:s.scan===1, done:s.scan===2,
scan:() => { if (s.scan===1) return; this.setState({scan:1}); setTimeout(() => this.setState({scan:2}), 1600); },
recT:['Sisteminiz için Standart ön ayarını öneriyoruz','We recommend the Standard preset for your system','Для вашей системы советуем набор «Стандарт»'][li],
recD:['Günlük kullanım için dengeli; uygulamadan önce değişiklikleri görüp onaylarsınız.','Balanced for daily use; you review and approve the changes first.','Подходит для повседневной работы; изменения сначала нужно подтвердить.'][li],
useT:['Ön ayarı uygula','Apply preset','Применить набор'][li], useRec:() => this.setState({modal:1, menu:''}),
stats:STATS.map(([k,v]) => ({k:k.split('|')[li], v})),
stApps:stRows, isStart:s.page==='start', back:() => go({page:'sys'}), backT:['Geri','Back','Назад'][li], stT:['Başlangıç uygulamaları','Startup apps','Автозагрузка'][li],
stSum:stRows.length+['  uygulama · etkisi büyükten küçüğe','  apps · highest impact first','  приложений · по убыванию влияния'][li],
stH:[['Uygulama','App','Приложение'],['Etki','Impact','Влияние'],['CPU'],['RAM'],['Durum','Status','Состояние']].map(h => h[li]||h[0]),
sys:SYS.map(([n,rows]) => n.startsWith('Başlangıç') ? {name:n.split('|')[li], manage:() => go({page:'start'}), manageT:['Yönet','Manage','Управлять'][li], rows:stRows.slice(0,4).map(a => ({k:a.name, v:a.impact+' · '+a.status}))} : ({name:n.split('|')[li], rows:rows.map(([k,v]) => ({k:k.split('|')[li]||k, v:v.split('|')[li]||v}))})),
...(() => {
const T = (...a) => a[li], b = s.bm||{c:'cpu', step:0, v:{}, fx:'bench-fade-b'}, set = o => this.setState({bm:{...b, msg:'', ...o}}), stageSet = o => set({...o, fx:b.fx==='bench-fade-a'?'bench-fade-b':'bench-fade-a'}), B = BM[b.c];
const pickd = (b.sel||{})[b.c]||{}, src = b.c==='gpu'?GPUS:CPUS, sock = pickd.sock||Object.keys(src)[0], models = b.c==='gpu' ? src[sock].map(g => g[0]) : src[sock].flatMap(([p,l]) => l.split(' ').map(x => p+x.replace('_',' ')));
const vals = b.v[b.c]||{}, L = ['İyi|Good|Хорошо','Dikkat|Caution|Внимание','Sorun|Problem|Проблема'];
return { isBench:s.page==='bench', goBench:() => go({page:'bench'}), bBg:sel(s.page==='bench').bg, bFg:sel(s.page==='bench').fg, bName:'Benchmark',
parts:Object.keys(BM).map(k => ({name:BM[k].n, ...sel(k===b.c), ...(k===b.c?{}:{bg:'var(--card)'}), on:k===b.c, time:BM[k].min+T(' dk',' min',' мин'), icon:{cpu:'M6 6h12v12H6zM10 10h4v4h-4zM9 2v4M15 2v4M9 18v4M15 18v4M2 9h4M2 15h4M18 9h4M18 15h4',gpu:'M2 4v17M2 7h19v10H2M15 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6M6 10h4M6 14h4M6 17v3h8v-3',ram:'M3 7h18v9H3zM7 10v3M11 10v3M15 10v3M6 16v3M10 16v3M14 16v3M18 16v3',ssd:'M5 3h14v18H5zM8 7h8v6H8zM8 17h.01M12 17h4'}[k], pick:() => { if (k===b.c) return; stageSet({c:k, step:0, open:''}); }})),
steps:[T('1 · Hazırlık','1 · Setup','1 · Подготовка'),T('2 · Test','2 · Test','2 · Тест'),T('3 · Sonuçlar','3 · Results','3 · Результаты'),T('4 · Analiz','4 · Analysis','4 · Анализ')].map((name,i) => ({name:name.slice(4), n:i<b.step?'✓':i+1, c:i<=b.step?'var(--ac)':'var(--line)', bg:i<=b.step?'var(--ac)':'var(--solid)', fg:i<=b.step?'var(--on)':'var(--mut)'})),
s0:b.step===0, s1:b.step===1, s2:b.step===2, s3:b.step===3, benchFx:b.fx==='bench-fade-b'?'bench-fade-b':'bench-fade-a', showPrev:b.step>0, isCpu:b.c==='cpu'||b.c==='gpu', isSsd:b.c==='ssd', isRam:b.c==='ram',
introEyebrow:b.c==='cpu'?T('İŞLEMCİ TESTİ','CPU TEST','ТЕСТ CPU'):b.c==='gpu'?T('EKRAN KARTI TESTİ','GPU TEST','ТЕСТ GPU'):b.c==='ram'?T('BELLEK TESTİ','MEMORY TEST','ТЕСТ ПАМЯТИ'):T('DEPOLAMA TESTİ','STORAGE TEST','ТЕСТ НАКОПИТЕЛЯ'),
introDesc:b.c==='cpu'?T('Soket ve tam işlemci modelini seçin. Lighter, Cinebench R23 sonuçlarını aynı işlemci modeline ait referanslarla değerlendirsin.','Choose the socket and exact processor model. Lighter will compare Cinebench R23 results with references for that processor.','Выберите сокет и точную модель процессора. Lighter сравнит Cinebench R23 с результатами для этой модели.'):b.c==='gpu'?T('Üretici ve ekran kartı modelini seçin. FurMark sıcaklık ve kararlılık kontrolü için; 3DMark Demo ise isteğe bağlı grafik performansı ölçümü içindir.','Choose the vendor and GPU model. FurMark checks thermals and stability; 3DMark Demo is an optional graphics-performance test.','Выберите производителя и модель GPU. FurMark проверяет температуру и стабильность, а 3DMark Demo — дополнительный тест графической производительности.'):b.c==='ram'?T('Test öncesinde çalışan bellek hızınızı ve XMP/EXPO durumunu not edin. Hız ölçümü ile kararlılık testinin farklı amaçları olduğunu unutmayın.','Before testing, note the current memory speed and XMP/EXPO status. Performance and stability tests serve different purposes.','Перед тестом запишите текущую скорость памяти и состояние XMP/EXPO. Тест скорости и проверка стабильности решают разные задачи.'):T('Disk modelini ve üreticinin belirttiği sıralı okuma/yazma hızlarını girin. Sonuçlar, aynı test profili ve benzer koşullarla değerlendirilir.','Enter the drive model and the manufacturer’s rated sequential read/write speeds. Results should be compared under the same profile and similar conditions.','Введите модель накопителя и заявленные производителем скорости последовательного чтения/записи. Сравнивайте результаты при одинаковом профиле и похожих условиях.'),
ramPerfTitle:T('Performans ölçümü · AIDA64','Performance · AIDA64','Производительность · AIDA64'),ramPerfDesc:T('Read, Write, Copy ve Latency değerlerini kaydedin. Bunlar bellek bant genişliği ve gecikmesini gösterir.','Record Read, Write, Copy and Latency. These describe memory bandwidth and latency.','Запишите Read, Write, Copy и Latency. Они показывают пропускную способность и задержку памяти.'),ramStabilityTitle:T('Kararlılık kontrolü · Prime95','Stability check · Prime95','Стабильность · Prime95'),ramStabilityDesc:T('Blend testi hız benchmarkı değildir; CPU’yu da yükler. Hata sayısını ve test süresini ayrı kaydedin.','Blend is not a speed benchmark and also loads the CPU. Record errors and duration separately.','Blend — не тест скорости и также нагружает CPU. Записывайте ошибки и длительность отдельно.'),
 socks:Object.keys(b.c==='gpu'?GPUS:CPUS), sock, models, model:pickd.model||'', choose:b.c==='gpu'?T('Ekran kartı modelinizi seçin','Choose your graphics card model','Выберите модель видеокарты'):T('İşlemci modelinizi seçin','Choose your processor model','Выберите модель процессора'),
spec:[['name',T('SSD modeli','SSD model','Модель SSD')],['rread',T('Katalog sıralı okuma hızı (MB/s)','Rated sequential read (MB/s)','Паспортное последовательное чтение (МБ/с)')],['rwrite',T('Katalog sıralı yazma hızı (MB/s)','Rated sequential write (MB/s)','Паспортная последовательная запись (МБ/с)')]].map(([k,name]) => ({name, v:vals[k]||'', set:e => set({v:{...b.v,[b.c]:{...vals,[k]:e.target.value}}})})),
specHeading:T('Sürücü bilgileri','Drive details','Сведения о накопителе'), specT:T('Modeli ve üreticinin teknik sayfasında belirtilen sıralı okuma/yazma hızlarını girin. Bu değerler karşılaştırma içindir; farklı test profilleri birebir karşılaştırılamaz.','Enter the model and the sequential read/write speeds listed by the manufacturer. These are comparison references; different test profiles are not directly comparable.','Введите модель и заявленные производителем скорости последовательного чтения/записи. Это ориентиры; разные профили тестирования напрямую несопоставимы.'),
sockT:b.c==='gpu'?T('Ekran kartı üreticisi','Graphics card vendor','Производитель видеокарты'):T('İşlemci soketi / ailesi','Processor socket / family','Сокет / семейство процессора'), modelT:b.c==='gpu'?T('Ekran kartı modeli','Graphics card model','Модель видеокарты'):T('İşlemci modeli','Processor model','Модель процессора'), sockHelp:b.c==='gpu'?T('Önce ekran kartınızın üreticisini seçin.','First choose your graphics card vendor.','Сначала выберите производителя видеокарты.'):T('İşlemcinizin kullandığı soket veya platformu seçin.','Choose the socket or platform used by your processor.','Выберите сокет или платформу процессора.'), modelHelp:b.c==='gpu'?T('Tam model seçimi, test sonuçlarının doğru ekran kartıyla karşılaştırılmasını sağlar.','Selecting the exact model keeps benchmark comparisons relevant.','Точная модель позволяет корректно сравнивать результаты теста.'):T('Tam model seçimi, Cinebench referanslarının doğru işlemciyle eşleşmesini sağlar.','Selecting the exact model matches the correct Cinebench references.','Точная модель позволяет подобрать правильные результаты Cinebench.'),
sockOpen:b.open==='sock', modelOpen:b.open==='model', sockArrow:b.open==='sock'?'▴':'▾', modelArrow:b.open==='model'?'▴':'▾', modelLabel:pickd.model||(b.c==='gpu'?T('Ekran kartı modelinizi seçin','Choose your graphics card model','Выберите модель видеокарты'):T('İşlemci modelinizi seçin','Choose your processor model','Выберите модель процессора')),
sockToggle:() => set({open:b.open==='sock'?'':'sock'}), modelToggle:() => set({open:b.open==='model'?'':'model'}),
sockList:Object.keys(src).map(k => ({name:k, ...sel(k===sock), pick:() => set({open:'', sel:{...b.sel,[b.c]:{sock:k, model:''}}})})),
modelList:models.map(m => ({name:m, ...sel(m===pickd.model), pick:() => set({open:'', sel:{...b.sel,[b.c]:{sock, model:m}}})})),
setSock:e => set({sel:{...b.sel,[b.c]:{sock:e.target.value, model:''}}}), setModel:e => set({sel:{...b.sel,[b.c]:{sock, model:e.target.value}}}), siteT:T('Resmi site','Official site','Официальный сайт'),
tools:B.tools.map(([name,url,role]) => ({name, role:role?role.split('|')[li]:'', ini:name[0], url, icon:'/logo/'+encodeURIComponent(name), alt:DOM[name]?['https://www.google.com/s2/favicons?sz=64&domain='+DOM[name],'https://icons.duckduckgo.com/ip3/'+DOM[name]+'.ico','https://'+DOM[name]+'/favicon.ico'].join('|'):'', label:T('Uygulamalara ekle','Add to apps','Добавить в приложения'), get:() => { this.setState({ap:{...s.ap,[name]:true}}); set({msg:T(name+' Uygulamalar listesinde işaretlendi.',name+' is ticked in the Apps list.',name+' отмечено в списке приложений.')}); }})),
timeT:T('Tahmini süre: '+B.min+' dakika','Estimated time: '+B.min+' minutes','Примерно '+B.min+' минут'), how:B.how.map((h,i) => ({n:i+1, t:h.split('|')[li]})),
ask:B.ask.map(([k,n]) => ({name:n.split('|')[li], v:vals[k]||'', set:e => set({v:{...b.v,[b.c]:{...vals,[k]:e.target.value}}})})),
who:pickd.model || (b.c==='ssd' && vals.name) || B.n, res:b.step===3 ? analyse(b.c, pickd.model||'', vals, T).map(r => ({...r, i:['✓','!','✕'][r.l], c:['#16a34a','#e8890c','#e5484d'][r.l], tag:L[r.l].split('|')[li]})) : [],
sum:(() => { if (b.step!==3) return []; const a = analyse(b.c, pickd.model||'', vals, T); return [[0,'✓','#16a34a'],[1,'!','#e8890c'],[2,'✕','#e5484d']].map(([l,i,c]) => ({i, c, n:a.filter(r => r.l===l).length, name:L[l].split('|')[li]})); })(),
bmsg:b.msg||'', prevT:T('Geri','Back','Назад'), nextT:b.step===3 ? T('Yeni test','New test','Новый тест') : b.step===2 ? T('Analiz et','Analyse','Анализировать') : T('Sonraki adım','Next step','Далее'),
prev:() => stageSet({step:Math.max(0,b.step-1)}),
next:() => { if (b.step===0 && (b.c==='cpu'||b.c==='gpu') && !pickd.model) return set({msg:T('Önce modelini seç.','Choose your model first.','Сначала выберите модель.')});
if (b.step===0 && b.c==='ssd' && !vals.rread) return set({msg:T('Katalog okuma hızını gir.','Enter the rated read speed.','Введите паспортную скорость чтения.')});
if (b.step===3) return stageSet({step:0, v:{...b.v,[b.c]:{}}}); stageSet({step:b.step+1, open:''}); } };
})(),
navW:s.open?'158px':'52px', navOp:s.open?1:0, navToggle:() => this.setState({open:!s.open}), navLabel:['Menüyü aç veya kapat','Toggle menu','Меню'][li], optName:['Optimizasyon','Optimization','Оптимизация'][li],
langs:['tr','en','ru'].map(k => ({name:{tr:'Türkçe',en:'English',ru:'Русский'}[k], icon:F[k], ...sel(k===s.lang), pick:() => go({lang:k, menu:''})})),
presets:u[3].map((name,i) => ({name, warn:i===3?' ⚠':'', pick:() => this.setState({modal:i, menu:''})})),
modal:!!M, mT:M?u[3][s.modal]:'', addT:W[0]+(M?' ('+M.add.length+')':''), delT:W[1]+(M?' ('+M.del.length+')':''), adds:M&&M.add.length?M.add:[{t:W[6]}], dels:M&&M.del.length?M.del:[{t:W[6]}],
warn:!!M&&M.risk.length>0, warnT:W[2], warnList:M?M.risk.map(x => x.t).join(', '):'', warnD:'', ok:W[4], no:W[5], clearT:W[7],
close:() => this.setState({modal:-1}),
 clear:() => this.setState({on:{}}),
confirm:() => { const on = {}; all.forEach(x => { if (inP(x,s.modal)) on[x.k] = true; }); this.setState({on, modal:-1}); },
rp:s.rp, rpToggle:() => this.setState({rp:!s.rp}),
rpT:['Geri yükleme noktası oluştur','Create a restore point','Создать точку восстановления'][li],
rpD:['Olası bir olumsuz durumda tekrar eskiye dönebilmeniz için açık bırakmanızı öneriyoruz.','We recommend leaving this on so you can roll back if something goes wrong.','Рекомендуем не отключать, чтобы можно было всё вернуть, если что-то пойдёт не так.'][li],
groups, q:s.q, type:e => this.setState({q:e.target.value}), search:u[1], rec:u[2], apply:u[6], undo:u[7], count:Object.values(s.on).filter(Boolean).length+u[8], anim:'f'+(s.n%2)+' .3s ease' };
}
}

const TOKEN=location.hash.slice(1);
const api=async(cmd,body)=>{ const r=await fetch('/api/'+cmd,{method:'POST',headers:{'X-Token':TOKEN},body:JSON.stringify(body||{})}); if(!r.ok) throw new Error(await r.text()); return r.json(); };
const DOM={'Brave':'brave.com','Edge':'microsoft.com','Zen Browser':'zen-browser.app','Vivaldi':'vivaldi.com','Firefox':'mozilla.org','Helium':'helium.computer','LibreWolf':'librewolf.net','Steam':'store.steampowered.com','Epic Games Launcher':'epicgames.com','Battle.net':'battle.net','EA App':'ea.com','Ubisoft Connect':'ubisoft.com','CurseForge':'curseforge.com','Modrinth':'modrinth.com','HWiNFO':'hwinfo.com','HWMonitor':'cpuid.com','CPU-Z':'cpuid.com','GPU-Z':'techpowerup.com','CrystalDiskMark':'crystalmark.info','CrystalDiskInfo':'crystalmark.info','MSI Afterburner':'msi.com','NVIDIA App':'nvidia.com','AMD Software Adrenalin':'amd.com','Ryzen Master':'amd.com','Cinebench R23':'maxon.net','FurMark':'geeks3d.com','3DMark Demo':'3dmark.com','Prime95':'mersenne.org','AIDA64':'aida64.com','CapFrameX':'capframex.com','Everything':'voidtools.com','WizTree':'diskanalyzer.com','Google Drive':'drive.google.com','Dropbox':'dropbox.com','qBittorrent':'qbittorrent.org','WinRAR':'win-rar.com','7-Zip':'7-zip.org','VLC':'videolan.org','GIMP':'gimp.org','OBS Studio':'obsproject.com','ShareX':'getsharex.com','Audacity':'audacityteam.org','AIMP':'aimp.ru','Discord':'discord.com','Telegram':'telegram.org','WhatsApp Desktop':'whatsapp.com','Zoom':'zoom.us','TeamViewer':'teamviewer.com','AnyDesk':'anydesk.com','TeamSpeak 3':'teamspeak.com','Blender':'blender.org','Claude Desktop':'claude.ai','Claude Code':'claude.ai','Codex':'openai.com','Git':'git-scm.com','GitHub Desktop':'github.com','VS Code':'code.visualstudio.com','Python':'python.org','NodeJS':'nodejs.org','NodeJS LTS':'nodejs.org','Ollama':'ollama.com','LM Studio':'lmstudio.ai','Wireshark':'wireshark.org','Proton VPN':'protonvpn.com','Windhawk':'windhawk.net','AutoHotkey':'autohotkey.com','Rainmeter':'rainmeter.net','Start11':'stardock.com'};
Object.assign(DOM,{"Files": "files.community", "Explorer++": "explorerplusplus.com", "Revo Uninstaller": "revouninstaller.com", "Bulk Crap Uninstaller": "bcuninstaller.com", "Internet Download Manager": "internetdownloadmanager.com", "FxSound": "fxsound.com", "Equalizer APO": "sourceforge.net", "Peace Equalizer": "sourceforge.net", "Voicemeeter": "vb-audio.com", "FFmpeg": "ffmpeg.org", "mpv": "mpv.io", "Git Extensions": "gitextensions.github.io", "Notepad++": "notepad-plus-plus.org", "Visual Studio 2022": "visualstudio.microsoft.com", "Display Driver Uninstaller": "wagnardsoft.com", "OpenRGB": "openrgb.org", "NVCleanstall": "techpowerup.com", "ZenTimings": "zentimings.com", "Process Lasso": "bitsum.com", "SCS Killer": "github.com", "NVIDIA Profile Inspector": "github.com", "MacType": "mactype.net", "Advanced IP Scanner": "advanced-ip-scanner.com", "Angry IP Scanner": "angryip.org", "Cloudflare WARP": "cloudflare.com", "NetLimiter": "netlimiter.com", "Twinkle Tray": "twinkletray.com", "EarTrumpet": "eartrumpet.app", "StartAllBack": "startallback.com", "TranslucentTB": "github.com", "PowerToys": "microsoft.com", ".NET Desktop Runtime 10": "microsoft.com", ".NET Desktop Runtime": "microsoft.com", ".NET Runtime": "microsoft.com", ".NET SDK": "microsoft.com", ".NET Framework 3.5": "microsoft.com", "ASP.NET Core Runtime": "microsoft.com", "Visual C++ Redistributable": "microsoft.com", "Edge WebView2 Runtime": "microsoft.com", "Windows SDK": "microsoft.com", "Windows App SDK Runtime": "microsoft.com", "DirectX End-User Runtime": "microsoft.com", "Autoruns": "microsoft.com"});
let prefs={}; try{ prefs=JSON.parse(localStorage.getItem('lighter')||'{}'); }catch(e){}
class App extends Component {
  constructor(){ super(); this.state={...this.state,...prefs,startup:[],dlg:null}; }
  say(title,text,ok){ this.setState({dlg:{title,text,ok}}); }
  async run(cmd,body){ this.say('Lighter',this.T('Çalışıyor, lütfen bekle…','Working, please wait…','Выполняется, подождите…'));
    try{ const r=await api(cmd,body); this.say('Lighter',r.message); return r; }catch(e){ this.say(this.T('Hata','Error','Ошибка'),String(e.message||e)); } }
  T(...a){ return a[['tr','en','ru'].indexOf(this.state.lang)]; }
  async loadSystem(){
    const d=await api('system'); SYS.length=0;
    d.cards.forEach(c=>SYS.push([c.title,c.rows])); SYS.push(['Başlangıç uygulamaları|Startup apps|Автозагрузка',[]]);
    STATS.length=0; d.stats.forEach(x=>STATS.push(x)); this.setState({startup:d.startup,scan:2});
  }
  renderVals(){
    const v=super.renderVals(), s=this.state, T=(...a)=>this.T(...a);
    try{ localStorage.setItem('lighter',JSON.stringify({lang:s.lang,dark:s.dark,open:s.open})); }catch(e){}
    const chosen=()=>{ const out=[]; G.forEach(([,list],gi)=>list.forEach((x,i)=>{ if(s.on[gi+'-'+i]) out.push(x.split('|')[0]); })); return out; };
    const ask=(cmd,text,body)=>()=>this.say('Lighter',text,()=>this.run(cmd,body));
    const tweaks=(cmd,word)=>()=>{
      const names=chosen();
      if(!names.length) return;
      const irreversible=cmd==='apply'?names.filter(name=>IRR.includes(name)):[];
      const warning=irreversible.length
        ? T('\n\n⚠ DİKKAT: Bu seçimde geri alınamayan işlemler var. Geri yükleme noktası silinen dosyaları veya kaldırılan uygulamaları geri getirmez. Uygulama paketlerini kaldırmak diğer kullanıcı profillerini ve yeni kullanıcı kurulumunu da etkileyebilir:\n','\n\n⚠ WARNING: This selection contains irreversible actions. A restore point does not recover deleted files or removed apps. Removing app packages can also affect other and future user profiles:\n','\n\n⚠ ВНИМАНИЕ: в выборе есть необратимые действия. Точка восстановления не вернёт файлы или приложения. Удаление пакетов может повлиять на другие и новые профили пользователей:\n')+irreversible.join('\n')
        : '';
      ask(cmd,names.length+' '+word+'\n\n'+names.join('\n')+warning,{names,restore:s.rp})();
    };
    v.doApply=tweaks('apply',T('ayar uygulanacak:','settings will be applied:','настроек будет применено:'));
    v.doUndo=tweaks('undo',T('ayar geri alınacak:','settings will be undone:','настроек будет отменено:'));
    const apps=Object.keys(s.ap).filter(k=>s.ap[k]);
    const pkg=verb=>()=>{ if(apps.length) ask('apps',apps.join('\n'),{names:apps,verb})(); };
    v.doInstall=pkg('install'); v.update=pkg('upgrade'); v.umsg='';
    v.appGroups.forEach(g=>g.shown.forEach(r=>{ const h=DOM[r.t]; r.icon='/logo/'+encodeURIComponent(r.t); r.alt=h?['https://www.google.com/s2/favicons?sz=64&domain='+h,'https://icons.duckduckgo.com/ip3/'+h+'.ico','https://'+h+'/favicon.ico'].join('|'):''; }));
    v.videos.forEach((x,i)=>x.img='https://i.ytimg.com/vi/'+VID[i][0]+'/mqdefault.jpg');
    v.videos.forEach((x,i)=>{ const y=(s.ch||{})[VID[i][0]]||{}; x.ch=y.author||VID[i][2]||''; x.name=VID[i][1]||y.title||'Video '+(i+1); });
    const CATS=[T('Tümü','All','Все'),T('Ekran','Display','Экран'),T('Ekran kartı','Graphics','Видеокарта'),T('Oyun','Gaming','Игры'),T('Donanım','Hardware','Железо')];
    const OF=CAT, gc=s.gcat||0;
    v.gchips=CATS.map((name,i)=>({name, bg:i===gc?'var(--ac)':'transparent', fg:i===gc?'var(--on)':'var(--fg)', pick:()=>this.setState({gcat:i})}));
    v.vids=v.videos.map((x,i)=>({...x, cat:CATS[OF[i]], k:OF[i]})).filter(x=>!gc||x.k===gc);
    v.gSub=v.vids.length+' video';
    v.wg=v.guides.map((g,i)=>({...g, n:i+1, sign:g.open?'−':'+', bd:g.open?'var(--ac)':'var(--line)'}));
    const cur=s.vid!=null?v.videos[s.vid]:null, inf=(cur&&INFO[VID[s.vid][0]])||['Bu videonun açıklaması henüz hazırlanmadı. Aşağıdaki bağlantıdan izleyebilirsin.',[],''];
    if(cur){ v.vName=cur.name; } v.vIntro=inf[0]; v.vParts=inf[1].map((p,i)=>({n:i+1,h:p[0],t:p[1]})); v.vHas=inf[1].length>0; v.vNote=inf[2]; v.vHasNote=!!inf[2];
    v.idle=s.scan!==1&&s.scan!==2; v.againT=T('Yeniden analiz et','Analyse again','Повторить анализ');
    v.heroT=T('Bilgisayarının donanımını, disk sağlığını ve eksiklerini tek seferde incele. Analiz hiçbir şeyi değiştirmez.','Check your hardware, disk health and missing items in one go. The analysis changes nothing.','Проверьте железо, здоровье дисков и чего не хватает. Анализ ничего не меняет.');
    v.tiles=[[T('Donanım','Hardware','Железо'),T('İşlemci, ekran kartı, RAM, anakart','CPU, GPU, RAM, motherboard','CPU, GPU, RAM, плата')],[T('Diskler','Disks','Диски'),T('Sağlık durumu ve boş alan','Health and free space','Здоровье и место')],[T('Başlangıç','Startup','Автозагрузка'),T('Açılışta çalışan uygulamalar','Apps that start with Windows','Программы автозапуска')],[T('Runtime ve sürücüler','Runtimes and drivers','Среды и драйверы'),T('Kurulu bileşen sürümleri ve eksik sürücüler','Installed component versions and missing drivers','Версии компонентов и отсутствующие драйверы')]].map(([h,t],i)=>({h,t,d:(i*0.3)+'s'}));
    const IC=['M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4','M3 7h18v10H3zM8 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM15 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM6 17v3','M3 8h18v8H3zM7 16v3M12 16v3M17 16v3M7 11v2M12 11v2M17 11v2','M4 4h16v16H4zM8 8h5v5H8zM16 8v8M8 16h5','M3 5l8-1v7H3zM13 4l8-1v8h-8zM3 13h8v7l-8-1zM13 13h8v8l-8-1z','M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6z','M4 5h16v6H4zM4 13h16v6H4zM8 8h1M8 16h1','M3 12h18M12 3c5 5 5 13 0 18-5-5-5-13 0-18zM12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z','M12 3l10 17H2zM12 10v4M12 17h.01','M13 2L4 14h7l-1 8 9-12h-7z'];
    const GOOD='#22c55e', WARN='#e8890c';
    const fmt=(k,x,i)=>{ let t=String(x), bg='var(--fg)';
      if(t==='On'||t==='True'){ t=T('Açık','On','Вкл.'); bg=GOOD; } else if(t==='Off'||t==='False'){ t=T('Kapalı','Off','Выкл.'); bg=WARN; }
      else if(/^Healthy/.test(t)){ t=t.replace('Healthy',T('Sağlıklı','Healthy','Исправен')); bg=GOOD; } else if(/^(Warning|Unhealthy)/.test(t)){ bg=WARN; }
      else if(i===8){ bg=/Kurulu görünmüyor|Not detected|Не обнаружен/.test(t)||/Sürücü sorunu|Driver problem|Проблема драйвера/.test(k)?WARN:/görünmüyor|Nothing|Всё|Runtime.*(sürüm|version|версии)/i.test(t+' '+k)?GOOD:WARN; }
      return {k,v:t,fg:bg}; };
    v.sys.forEach((c,i)=>{ c.ic=IC[i]||IC[0]; c.rows=c.manage?v.stApps.slice(0,4).map(a=>({k:a.name,v:a.impact+' · '+a.status,bg:'transparent'})):c.rows.map(r=>fmt(r.k,r.v,i)); });
    v.rings=v.stats.map(t=>({...t, g:parseInt(t.v,10)>85?'#e5484d':'#00498c 0,#2b9bf0'}));
    const first=i=>v.sys[i]&&v.sys[i].rows[0]?v.sys[i].rows[0]:null;
    v.specs=[first(0)&&first(0).v, first(1)&&first(1).k, first(2)&&first(2).v+' RAM', first(4)&&first(4).v].filter(Boolean);
    const disk=v.stats[2]?parseInt(v.stats[2].v,10):0; v.full=disk>85; v.fullT=T('C: diskinin %'+disk+'’i dolu. Bakım bölümünden yer açabilirsin.','Drive C: is '+disk+'% full. You can free space in Care.','Диск C: заполнен на '+disk+'%. Освободите место в разделе обслуживания.');
    v.vImg=s.vid!=null?'https://i.ytimg.com/vi/'+VID[s.vid][0]+'/hqdefault.jpg':''; v.vCh=s.vid!=null?v.videos[s.vid].ch:''; v.vClose=()=>this.setState({vid:null}); v.vShut=T('Kapat','Close','Закрыть');
    v.scan=()=>{ this.setState({scan:1}); this.loadSystem().catch(e=>{ this.setState({scan:0}); this.say('Lighter',String(e.message)); }); };
    const act=(item,action)=>async()=>{
      const body={name:item.name,id:item.id,location:item.location,action};
      if(action==='startup-disable'||action==='startup-enable'){
        const msg=action==='startup-disable'
          ? T(item.name+' başlangıçta otomatik açılmayacak. Devam edilsin mi?',item.name+' will no longer start automatically. Continue?',item.name+' больше не будет запускаться автоматически. Продолжить?')
          : T(item.name+' başlangıçta yeniden etkinleştirilecek. Devam edilsin mi?',item.name+' will be enabled at startup. Continue?',item.name+' снова будет запускаться автоматически. Продолжить?');
        this.say('Lighter',msg,()=>{ (async()=>{ const r=await this.run('process',body); if(r) await this.loadSystem(); })(); });
        return;
      }
      const r=await this.run('process',body); if(r) this.loadSystem();
    };
    v.stApps=s.startup.map(a=>{ const lv=a.impact; return {name:a.name.replace(/_[0-9A-F]{16,}$/i,'').replace(/^MicrosoftEdgeAutoLaunch$/,'Microsoft Edge'),pub:a.publisher||'',l:a.name[0],
      impact:T('Açılış: ','Boot: ','Запуск: ')+(lv<0?T('ölçülmedi','not measured','нет данных'):[T('düşük','low','низкое'),T('orta','medium','среднее'),T('yüksek','high','высокое')][lv]), ic:lv<0?'var(--mut)':['var(--mut)','var(--hd)','var(--warn)'][lv],
      cpu:'-', ram:a.ram+' MB', status:a.running?T('Çalışıyor','Running','Работает'):T('Kapalı','Not running','Не запущено'),
      canStop:a.running, canEco:a.running, canToggleStartup:a.managed===true,
      startupT:a.enabled?T('Başlangıçtan çıkar','Disable startup','Отключить запуск'):T('Başlangıca ekle','Enable startup','Включить запуск'),
      stopT:T('İşlemi durdur','Stop process','Остановить процесс'), ecoT:T('EcoQoS uygula','Apply EcoQoS','Включить EcoQoS'),
      stop:act(a,'stop'), eco:act(a,'eco'), startup:act(a,a.enabled?'startup-disable':'startup-enable')}; });
    v.sys.forEach(c=>{ if(c.manage) c.rows=v.stApps.slice(0,4).map(a=>({k:a.name,v:a.impact+' · '+a.status})); });
    v.others=v.sys.filter(c=>!c.manage); v.stTop=v.stApps.slice(0,6); v.stGo=()=>this.setState({page:'start',n:s.n+1}); v.stGoT=T('Yönet','Manage','Управлять');
    const measured=s.startup.filter(a=>a.impact>=0), hi=measured.filter(a=>a.impact===2).length;
    v.stHint=measured.length
      ? s.startup.length+T(' başlangıç öğesi · ',' startup entries · ',' элементов автозагрузки · ')+hi+T(' yüksek etkili (',' high impact (',' с высоким влиянием (')+measured.length+T(' ölçüldü)',' rated)',' оценено)')
      : s.startup.length+T(' başlangıç öğesi · Windows etki bilgisi ölçülmedi',' startup entries · Windows impact rating unavailable',' элементов автозагрузки · оценка влияния Windows недоступна');
    v.specLine=(v.specs||[]).join('  ·  ');
    const d=s.dlg; v.dlg=!!d; v.dT=d&&d.title; v.dX=d&&d.text; v.dAsk=!!(d&&d.ok);
    v.dNo=d&&d.ok?T('Vazgeç','Cancel','Отмена'):T('Kapat','Close','Закрыть'); v.dYes=T('Onaylıyorum','I approve','Подтверждаю');
    v.dClose=()=>this.setState({dlg:null}); v.dRun=()=>{ const f=d.ok; this.setState({dlg:null}); f(); };
    return v;
  }
}
VID.push(['G6NajL0Np1U','Bozuk ya da soluk NVAPI HDR nasıl düzeltilir?','',[]],['UeDyXWxlO7I','RHI: DLSS, RenoDX HDR ve OptiScaler tek uygulamada','',[]],['Q62GdKl4T3Q','CS2 gecikme ayarları testi: G-Sync, V-Sync, Reflex','',[]],['R34OIW8pf_g','Eski RTX kartlarda DLSS 5','',[]],['RwhXRchczPg','','',[]]);
// [kısaca, [[alt başlık, açıklama]], uyarı notu]
const INFO={
Sb5excrfbHk:['Windows’un renk yönetimi özelliği, monitörünün renklerini sen fark etmeden değiştirebiliyor.',[['Sorun ne?','“Uygulamalar için rengi otomatik yönet” açıkken renkler beklediğinden farklı görünebilir.'],['Nerede?','Ayarlar → Sistem → Ekran bölümündeki renk ayarlarına bak.'],['Nasıl anlarsın?','Özelliği kapatıp açarak tanıdık bir görselde renkleri karşılaştır.']],'Renk hassas iş yapıyorsan değiştirmeden önce mevcut ayarını not al.'],
'2ei1STveLYc':['PC’de oyun oynayan herkese yönelik 12 ipucu.',[['İçerik','On iki maddenin ayrıntılı dökümü henüz eklenmedi; videoyu izleyerek görebilirsin.'],['Dil','Türkçe altyazı mevcut.']],''],
'5mWMP96UdGU':['Görüntü yırtılmasını önlerken gecikmeyi düşük tutmanın doğru yolu.',[['Sık yapılan hata','FPS’i tam yenileme hızına sabitlemek. 240 Hz’de 240 FPS sınırı eşitlemeyi devre dışı bırakır.'],['Gizli tuzak','G-Sync + V-Sync açık ve sınır yoksa düz V-Sync gibi davranır; videodaki ölçümde 25–26 ms.'],['Yöntem 1','G-Sync + V-Sync + Reflex “On + Boost”. 240 Hz’de FPS 224’te tutulur.'],['Yöntem 2','G-Sync + V-Sync + yenileme hızının 3 altında FPS sınırı (240 Hz’de 237).'],['En düşük gecikme','Sınırsız FPS + Reflex; fark küçüktür ve yırtılma görülür.']],'İki yöntemi de dene ve hangisinin sana daha iyi geldiğine bak.'],
Lu6X6lhSU_U:['CS2’de daha yüksek FPS için baştan sona bir rehber.',[['Kapsam','Otomatik Windows kurulumundan BIOS tarafındaki ayarlara kadar uzanıyor.'],['Son bölüm','Load Line Calibration (LLC) ayarı da ele alınıyor.']],'LLC bir voltaj ayarıdır. Lighter voltaj değişikliği önermez; bu kısmı kendi sorumluluğunda değerlendir.'],
bI0WaBPpGzc:['Fare ve klavyeyi hangi USB portuna takmanın gecikmeyi en aza indirdiği test ediliyor.',[['Test yöntemi','Portların gecikmesinin nasıl ölçüldüğü anlatılıyor.'],['Karşılaştırma','İşlemciye bağlı portlar, yonga setine bağlı portlar ve USB hub.'],['Ek konular','MSI modu, kesme önceliği ve yoklama hızının (polling rate) etkisi.']],'Kendi anakartında hangi portun işlemciye bağlı olduğunu kılavuzundan kontrol et.'],
lRrVmrAfro4:['CS2’de tuş girişlerinin nasıl işlendiği ve klavyenin nasıl ayarlanacağı.',[['Temel','Subtick sistemi girişleri nasıl işliyor?'],['Hareket','Micro strafing ile counter strafing farkı.'],['Manyetik klavyeler','Rapid trigger ve tuş algılama mesafesi, tepki süresi testi.'],['Yoklama hızı','1000 Hz ile 8000 Hz karşılaştırması ve önerilen ayarlar.']],''],
cbvdf8PPwJo:['NVIDIA kartlarda G-Sync ve Denetim Masası ayarları, adım adım (Fransızca anlatım).',[['Bağlantı','Mümkünse DisplayPort; monitör menüsünde Adaptive Sync / VRR açık.'],['Ekran','En yüksek çözünürlük ve yenileme hızı, RGB, “Tam” aralık. G-Sync yalnızca tam ekran modunda.'],['3D ayarları','Düşük gecikme: Ultra. Güç: maksimum performans. Gölgelendirici önbelleği: sınırsız.'],['FPS sınırı','Yenileme hızının 3 altı (120 Hz’de 117).'],['Rekabetçi oyunlar','O oyuna özel V-Sync, FPS sınırı ve düşük gecikme modunu kapat.']],'Sürücü güncellemeleri bazı ayarları sıfırlayabilir; güncellemeden sonra kontrol et.'],
j08cAZGMhTM:['NVIDIA App içindeki ekran, grafik ve katman ayarlarının nasıl yapılacağı.',[['Ekran ayarları','Videoda 02:10’da başlıyor.'],['Grafik ayarları','07:27’de genel ve oyun bazlı ayarlar.'],['NVIDIA katmanı','12:32’de oyun içi menü.'],['RTX HDR','15:30’da anlatılıyor.']],'Aynı içeriğin yazılı hali TechSpot’ta da var.'],
r87cOPfXIyA:['AMD ekran kartı sahipleri için Adrenalin yazılımında açılacak ve kapatılacak ayarlar.',[['Ekran','Windows’tan en yüksek yenileme hızını seç; FreeSync / VRR’yi aç.'],['Renk','RGB 4:4:4 tam aralık; gerekirse 8 bite in.'],['FSR','Desteklenen kartlarda FSR sürücü yükseltmesini açık bırak; Alt+R ile doğrula.'],['Kapalı tut','HYPR-RX, Super Resolution, Fluid Motion Frames, Enhanced Sync, Boost.'],['Duruma göre','Anti-Lag oyun bazında; Image Sharpening 2; FPS sınırı için Chill.']],'Anti-Lag sonrası takılma olursa kapat.'],
mOSHbCGyJ9c:['DLSS 4.5 ile gelen yenilikler, ön ayarların farkı ve nasıl açılacağı.',[['Yenilik','İkinci nesil Transformer modeli; 6X dinamik kare üretimi yalnızca RTX 50’de.'],['K / M / L','K hafif, M performans modu için, L ultra performans için en ağırı.'],['Açma','Sürücüyü güncelle → NVIDIA App → Grafik → DLSS geçersiz kılma → Önerilen.'],['Kontrol','Alt+Z katmanındaki istatistiklerden aktif ön ayarı gör.']],'RTX 20 ve 30 serisinde M ve L daha çok performans götürür.'],
G6NajL0Np1U:['NVAPI HDR bozuk ya da soluk göründüğünde nasıl düzeltileceğini anlatan rehber.',[['Araçlar','Video açıklamasında ReShade ve uyumlu oyunlara RenoDX kuran RHI aracı paylaşılıyor.'],['Ne zaman?','Oyunda HDR renkleri yıkanmış ya da yanlış görünüyorsa.']],'ReShade gibi araçlar çevrim içi oyunlarda hile koruması sorunu çıkarabilir.'],
UeDyXWxlO7I:['RHI, oyunlara görüntü modlarını tek uygulamadan kurup güncellemeyi sağlayan bir araç.',[['Tek tıkla kurulum','Modları ayrı ayrı indirmek yerine aynı uygulamadan kurup güncelliyorsun.'],['RenoDX HDR','Uyumlu oyunlarda HDR görüntüsünü iyileştiren mod.'],['DLSS ve OptiScaler','Ölçekleme teknolojilerini oyunlarda değiştirmeye ya da eklemeye yarıyor.'],['Kare üretimi','Videoda tüm RTX kartlar için kare üretiminden söz ediliyor; Display Commander’ın kareleri daha akıcı sıraladığı anlatılıyor.'],['İndirme','Video açıklamasında RHI’nin GitHub sayfasının bağlantısı var.']],'Oyun dosyalarını değiştiren araçları çevrim içi oyunlarda kullanma; önce oyun dosyalarının yedeğini al.'],
R34OIW8pf_g:['Eski nesil RTX ekran kartlarında DLSS 5 konusunu ele alan video.',[['Resmi durum','NVIDIA önceliği RTX 50’ye verdi, RTX 40 desteğini sonradan açıkladı. RTX 30 ve 20 için resmi plan duyurulmadı (genel bilgi).'],['Eski kartlar','Bu kartlarda DLSS 5 topluluk modlarıyla deneysel olarak çalıştırılıyor (genel bilgi).'],['Performans','Desteklenmeyen kartlarda FPS çok ciddi düşebilir; önce tek bir oyunda dene (genel bilgi).']],'Modları çevrim içi oyunlarda kullanma; hile koruması hesabını engelleyebilir.'],
Q62GdKl4T3Q:['CS2’de gecikmeyi etkileyen eşitleme ve düşük gecikme ayarlarının testi.',[['Test edilenler','G-Sync, V-Sync, NVIDIA Reflex ve Low Latency modu.'],['Amaç','Hangi birleşimin daha düşük gecikme verdiğini görmek.']],'Sonuçlar monitör ve sisteme göre değişebilir.']};
const CAT=[1,3,1,3,4,4,2,2,2,2,1,2,3,0,0];
// Bakım: [kimlik, tr|en|ru ad, tr|en|ru ne yapılacağı, tür] tür: clean = siler, check = yalnızca inceler, repair = onarır
const CARE=[
['temp','Geçici dosyalar|Temporary files|Временные файлы','Windows ve uygulamaların geçici dosyalarının bulunduğu alanlar temizlenir. Yalnızca 1 günden eski dosyalar alınır; kullanımda olanlar atlanır. Belgeler, Masaüstü ve İndirilenler klasörlerine dokunulmaz.|Cleans temporary files created by Windows and apps. Only files older than 1 day are removed; files in use are skipped. Documents, Desktop and Downloads are not touched.|Очищаются временные файлы Windows и приложений старше одного дня; используемые файлы пропускаются. Документы, рабочий стол и загрузки не затрагиваются.','clean'],
['dns','DNS önbelleği|DNS cache|Кэш DNS','DNS önbelleği temizlenir. Dosya silinmez.|Flushes the DNS cache. No files are deleted.|Очищает кэш DNS.','clean'],
['bin','Geri dönüşüm kutusu|Recycle bin|Корзина','Kutudaki her şey KALICI olarak silinir.|Everything in the bin is deleted permanently.|Всё в корзине удаляется навсегда.','clean'],
['wu','Windows Update önbelleği|Windows Update cache|Кэш обновлений','İndirilmiş güncelleme dosyaları silinir; Windows gerekirse yeniden indirir.|Deletes downloaded update files; Windows downloads them again if needed.|Удаляет скачанные обновления.','clean'],
['sfc','SFC taraması|SFC scan|Проверка SFC','Sistem dosyaları kontrol edilir ve bozuk olanlar onarılır (sfc /scannow).|Checks and repairs system files (sfc /scannow).|Проверяет и чинит системные файлы.','repair'],
['dism','DISM onarımı|DISM repair|Восстановление DISM','Windows bileşen deposu kontrol edilip onarılır. İnternet gerekebilir.|Repairs the Windows component store; may need internet.|Чинит хранилище компонентов.','repair'],
['disk','Disk kontrolü|Disk check|Проверка диска','C: diski hata için taranır, hiçbir şey değiştirilmez.|Scans drive C: for errors without changing anything.|Проверяет диск C: без изменений.','check'],
['store','Bileşen deposu analizi|Component store analysis|Анализ компонентов','Deponun boyutu ve temizlik gerekip gerekmediği gösterilir.|Shows the store size and whether cleanup is recommended.|Показывает размер хранилища.','check']];
class CareApp extends App {
  async scanCare(){ this.setState({careBusy:true}); try{ const d=await api('scan'); this.setState({care:d,careBusy:false}); }catch(e){ this.setState({careBusy:false}); this.say('Lighter',String(e.message)); } }
  async runCare(ids){ await this.run('maint',{ids}); this.scanCare(); }
  renderVals(){
    const v=super.renderVals(), s=this.state, T=(...a)=>this.T(...a), li=['tr','en','ru'].indexOf(s.lang), L=x=>x.split('|')[li];
    const d=s.care||{}, sel=s.csel||{}, size=b=>b==null?'—':b>=1073741824?(b/1073741824).toFixed(1)+' GB':b>=1048576?(b/1048576).toFixed(1)+' MB':Math.round(b/1024)+' KB';
    const preview=ids=>()=>{
      if(!ids.length) return this.say('Lighter',T('Önce işlem seç.','Select something first.','Сначала выберите.'));
      const details=CARE.filter(c=>ids.includes(c[0])).map(c=>'• '+L(c[1])+(d[c[0]]!=null?' ('+size(d[c[0]])+')':'')+'\n'+L(c[2])).join('\n\n');
      const warnings=[];
      if(ids.includes('temp')) warnings.push(T('Windows ve uygulamaların geçici dosyaları arasından yalnızca 1 günden eski olanlar kaldırılır. Bu dosyalar Geri Dönüşüm Kutusu’na taşınmaz. Belgeler, Masaüstü ve İndirilenler klasörlerine dokunulmaz.','Only temporary files older than one day are removed. They are not moved to the Recycle Bin. Documents, Desktop and Downloads are not touched.','Удаляются только временные файлы старше одного дня. Они не перемещаются в корзину. Документы, рабочий стол и загрузки не затрагиваются.'));
      if(ids.includes('bin')) warnings.push(T('Geri Dönüşüm Kutusu boşaltılır. İçindeki dosyalar kalıcı olarak silinir.','The Recycle Bin is emptied. Its contents are permanently deleted.','Корзина очищается; её содержимое удаляется безвозвратно.'));
      if(ids.includes('wu')) warnings.push(T('İndirilmiş Windows Update dosyaları silinir. Windows ihtiyaç duyarsa bunları yeniden indirir.','Downloaded Windows Update files are removed. Windows can download them again if needed.','Загруженные файлы Windows Update удаляются; при необходимости Windows скачает их снова.'));
      const warning=warnings.length?'\n\n⚠ '+warnings.join('\n'):'';
      this.say(T('Şunlar yapılacak','This will happen','Будет выполнено'), details+warning, ()=>this.runCare(ids));
    };
    v.isCare=s.page==='care'&&!v.searching; v.cName=T('Bakım','Care','Обслуживание');
    v.cBg=s.page==='care'?'var(--ac)':'transparent'; v.cFg=s.page==='care'?'var(--on)':'var(--fg)';
    v.goCare=()=>{ this.setState({page:'care',q:'',n:s.n+1}); this.scanCare(); };
    const total=['temp','bin','wu'].reduce((a,k)=>a+(d[k]||0),0);
    v.cTitle=T('Windows Bakım Merkezi','Windows Care Center','Центр обслуживания');
    v.cSub=T('Her işlemden önce hangi alanın temizleneceğini ve nelerin etkileneceğini görebilirsin. Geçici dosyalar ve indirilen Windows Update paketleri temizlenir. Geri Dönüşüm Kutusu’nu boşaltmak içindekileri kalıcı olarak kaldırır.','Before each cleanup, you can see which area is affected. Temporary files and downloaded Windows Update packages are removed. Emptying the Recycle Bin permanently removes its contents.','Перед очисткой можно увидеть, какие данные будут затронуты. Временные файлы и загруженные пакеты Windows Update удаляются. Очистка корзины удаляет её содержимое навсегда.');
    v.cStats=[[T('Temizlenebilir','Cleanable','Можно очистить'),s.care?size(total):'—'],[T('Toplam temizlenen','Total cleaned','Всего очищено'),size(d.cleaned||0)],[T('C: boş alan','C: free','Свободно на C:'),size(d.free)],[T('Durum','Status','Статус'),s.careBusy?T('Taranıyor…','Scanning…','Сканирование…'):T('Hazır','Ready','Готово')]].map(([k,x])=>({k,v:x}));
    v.cUsed=d.total?Math.round(100-100*d.free/d.total)+'%':'0%';
    const card=c=>({name:L(c[1]), desc:L(c[2]), size:d[c[0]]!=null?size(d[c[0]]):'', badge:c[0]==='bin'?T('Kalıcı silme','Permanent delete','Удаление навсегда'):c[0]==='temp'?T('Geçici dosya temizliği','Temporary file cleanup','Очистка временных файлов'):c[0]==='wu'?T('Yeniden indirilebilir','Can be redownloaded','Можно скачать снова'):'', on:!!sel[c[0]], bd:['temp','bin','wu'].includes(c[0])?'var(--warn)':sel[c[0]]?'var(--ac)':'var(--line)', toggle:()=>this.setState({csel:{...sel,[c[0]]:!sel[c[0]]}}), run:preview([c[0]])});
    v.cClean=CARE.filter(c=>c[3]==='clean').map(card); v.cTools=CARE.filter(c=>c[3]!=='clean').map(card);
    v.cCleanT=T('Temizlik','Cleanup','Очистка'); v.cToolT=T('Kontrol ve onarım','Check and repair','Проверка и ремонт');
    v.cScanT=T('Yeniden tara','Scan again','Сканировать'); v.cScan=()=>this.scanCare();
    v.cGoT=T('Seçilenleri temizle','Clean selected','Очистить выбранное'); v.cGo=preview(CARE.filter(c=>c[3]==='clean'&&sel[c[0]]).map(c=>c[0]));
    v.cRunT=T('İncele ve çalıştır','Review and run','Запустить');
    return v;
  }
}
// Ek ayarlar: [grup sırası, 'tr|en|ru|açıklama tr~en~ru|işaret', Gelişmiş ön ayarında mı]
[[0,'Pano geçmişini kapat|No clipboard history|Без журнала буфера|Win+V pano geçmişi tutulmaz.~Turns off Win+V clipboard history.~Отключает журнал буфера Win+V.|',0],
[0,'Tarayıcı ve Office telemetrisi|Browser and Office telemetry|Телеметрия браузеров и Office|Chrome, Firefox ve Office’in kullanım verisi göndermesini politika ile kapatır.~Turns off usage data in Chrome, Firefox and Office by policy.~Отключает телеметрию Chrome, Firefox и Office.|',1],
[1,'Klasör türü algılamayı kapat|No folder type detection|Без определения типа папок|Büyük klasörler Dosya Gezgini’nde daha hızlı açılabilir.~Large folders may open faster in Explorer.~Большие папки могут открываться быстрее.|',1],
[1,'svchost bölmesini kapat|No svchost splitting|Без разделения svchost|Servisler daha az işlemde toplanır. İşlem sayısı azalır ama bir servis çökerse diğerlerini etkileyebilir.~Groups services into fewer processes; one crash may affect others.~Меньше процессов, но сбой затронет соседние службы.|a',0],
[2,'Filtre ve geçiş tuşlarını kapat|No filter and toggle keys|Без фильтрации клавиш|Oyunda tuşa uzun basınca çıkan erişilebilirlik uyarıları engellenir.~Stops accessibility prompts from long key presses.~Без подсказок при долгом нажатии.|',1],
[4,'IPv6’yı tamamen kapat|Disable IPv6 fully|Полностью откл. IPv6|Bazı ağ, VPN ve Xbox özellikleri çalışmayabilir. Sorun yoksa kapatma.~May break some network, VPN and Xbox features.~Может нарушить сеть, VPN и Xbox.|a',0],
[5,'Galeriyi gizle, Bu Bilgisayar ile aç|Hide Gallery, open This PC|Скрыть Галерею|Dosya Gezgini “Bu Bilgisayar” ile açılır, Galeri gizlenir.~Explorer opens This PC and hides Gallery.~Проводник открывает «Этот компьютер».|',0],
[5,'Bildirim merkezini kapat|Disable notification center|Откл. центр уведомлений|Bildirimler ve takvim açılır penceresi kapanır. Önemli uyarıları kaçırabilirsin.~No notifications or calendar flyout; you may miss alerts.~Без уведомлений и календаря.|a',0],
[5,'Saati UTC olarak yorumla|Read clock as UTC|Часы в UTC|Yalnızca Linux ile çift önyükleme yapıyorsan gerekir.~Only needed when dual booting with Linux.~Нужно только при двойной загрузке с Linux.|a',0],
[5,'Uzun dosya yollarını aç|Enable long paths|Длинные пути|260 karakter yol sınırını destekleyen programlarda kaldırır.~Removes the 260 character limit for supporting apps.~Снимает лимит 260 символов.|',1],
[6,'OneDrive eşitlemesini kapat|Turn off OneDrive sync|Откл. синхронизацию OneDrive|OneDrive kaldırılmaz ama dosya eşitlemez.~OneDrive stays installed but stops syncing.~OneDrive остаётся, но не синхронизирует.|a',0],
[7,'BIOS yazılım enjeksiyonunu engelle|Disable WPBT|Отключить WPBT|Anakart üreticisinin Windows’a kendiliğinden program yüklemesini engeller (WPBT).~Stops firmware from installing software into Windows (WPBT).~Запрещает прошивке ставить программы.|',1],
[7,'Kayıt defteri yedeğini aç|Enable registry backup|Резервная копия реестра|Windows kayıt defterini düzenli olarak yedekler.~Windows backs up the registry periodically.~Периодическая копия реестра.|',1]
].forEach(([g,x,adv])=>{ G[g][1].push(x); if(adv) SETS[2].push(x.split('|')[0]); });
U.tr[3][2]='Kapsamlı'; U.en[3][2]='Advanced'; U.ru[3][2]='Продвинутый';
app=new CareApp(); draw();
(async()=>{ let ch={}; try{ ch=JSON.parse(localStorage.getItem('lighter-ch')||'{}'); }catch(e){}
  app.setState({ch});
  try{ Object.assign(ch, await api('channels',{ids:VID.map(x=>x[0]).filter(id=>!ch[id])})); }catch(e){}
  app.setState({ch:{...ch}});
  await Promise.all(VID.map(async x=>{ if(ch[x[0]]&&ch[x[0]].author) return;
    try{ const d=await (await fetch('https://noembed.com/embed?url=https://www.youtube.com/watch?v='+x[0])).json(); if(d.author_name){ ch[x[0]]={author:d.author_name,title:d.title}; app.setState({ch:{...ch}}); } }catch(e){} }));
  try{ localStorage.setItem('lighter-ch',JSON.stringify(ch)); }catch(e){}
})();
const lighterHeartbeat=setInterval(()=>api('ping').catch(()=>{}),15000);
addEventListener('pagehide',()=>{ clearInterval(lighterHeartbeat); fetch('/api/bye',{method:'POST',headers:{'X-Token':TOKEN},body:'{}',keepalive:true}).catch(()=>{}); });
addEventListener('keydown',e=>{ if(e.key==='Escape') app.setState({vid:null,dlg:null}); });

</script></body></html>
'@
$logoDir = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'logolar' }
$token = [guid]::NewGuid().ToString('N'); $hostName = '127.0.0.1:47831'
$web = New-Object Net.HttpListener; $web.Prefixes.Add("http://$hostName/")
try { $web.Start() } catch { Write-Warning "Lighter zaten açık olabilir: $_"; Start-Sleep 5; return }
$url = "http://$hostName/#$token"
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (Test-Path $edge) {
  # Kısayol explorer ile açılır; böylece tarayıcı yönetici haklarıyla çalışmaz
  $lnk = Join-Path $dir 'ac.lnk'; $s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
  $s.TargetPath = $edge; $s.Arguments = "--app=$url --window-size=1120,760"; $s.Save()
  Start-Process explorer.exe "`"$lnk`""; Start-Sleep 4; Remove-Item $lnk -ErrorAction SilentlyContinue
} else { Write-Host "Tarayıcıda aç: $url" }
Write-Host 'Lighter çalışıyor. Bu pencereyi kapatırsan program durur.'
$pending = $web.GetContextAsync()
$lastHeartbeat = Get-Date
$closing = $false
while ($true) {
  if (-not $pending.Wait(5000)) {
    if ($closing -or ((Get-Date) - $lastHeartbeat).TotalSeconds -gt 90) { break }
    continue
  }
  $ctxt = $pending.Result; $rq = $ctxt.Request; $rs = $ctxt.Response; $status = 200; $type = 'application/json'
  try {
    if ($rq.UserHostName -ne $hostName) { $status = 403; $out = 'yasak' }
    elseif ($rq.HttpMethod -eq 'GET' -and $rq.Url.AbsolutePath -eq '/') { $out = $html; $type = 'text/html' }
    elseif ($rq.HttpMethod -eq 'GET' -and $rq.Url.AbsolutePath.StartsWith('/logo/')) {
      # logolar klasöründeki dosyalar; yalnızca klasörde listelenen ada eşleşen sunulur
      $want = [uri]::UnescapeDataString($rq.Url.AbsolutePath.Substring(6))
      $file = if ($logoDir -and (Test-Path $logoDir)) { Get-ChildItem $logoDir -File | Where-Object { $_.BaseName -eq $want -and $_.Extension -in '.png', '.jpg', '.jpeg', '.ico', '.svg', '.webp' } | Select-Object -First 1 }
      if ($file) {
        $img = [IO.File]::ReadAllBytes($file.FullName)
        $rs.ContentType = @{ '.png' = 'image/png'; '.jpg' = 'image/jpeg'; '.jpeg' = 'image/jpeg'; '.ico' = 'image/x-icon'; '.svg' = 'image/svg+xml'; '.webp' = 'image/webp' }[$file.Extension.ToLower()]
        $rs.OutputStream.Write($img, 0, $img.Length)
      } else { $rs.StatusCode = 404 }
      $rs.Close(); $pending = $web.GetContextAsync(); continue
    }
    elseif ($rq.HttpMethod -ne 'POST' -or $rq.Headers['X-Token'] -cne $token) { $status = 403; $out = 'yasak' }
    else {
      $req = (New-Object IO.StreamReader($rq.InputStream, [Text.Encoding]::UTF8)).ReadToEnd() | ConvertFrom-Json
      $res = switch ($rq.Url.AbsolutePath) {
        '/api/ping' { $lastHeartbeat = Get-Date; @{} }
        '/api/bye' { $closing = $true; @{} }
        '/api/scan' { Get-Care }
        '/api/maint' { @{ message = Invoke-Care $req.ids } }
        '/api/channels' { Get-Channels $req.ids }
        '/api/system' { Get-System }
        '/api/apply' { @{ message = Invoke-Tweaks $req $false } }
        '/api/undo' { @{ message = Invoke-Tweaks $req $true } }
        '/api/apps' { @{ message = Invoke-Apps $req } }
        '/api/process' { @{ message = Invoke-Process $req } }
        default { throw 'bilinmeyen istek' }
      }
      $out = $res | ConvertTo-Json -Depth 8 -Compress
    }
  } catch { $status = 500; $out = $_.Exception.Message; Log "HATA $_" }
  try { $bytes = [Text.Encoding]::UTF8.GetBytes([string]$out); $rs.StatusCode = $status; $rs.ContentType = "$type; charset=utf-8"; $rs.OutputStream.Write($bytes, 0, $bytes.Length); $rs.Close() } catch { }
  if ($closing) { break }
  $pending = $web.GetContextAsync()
}
try { $web.Stop() } catch { }
try { $web.Close() } catch { }
[Environment]::Exit(0)
) {
    $hive = if ($rawLocation -match '(?i)\\Users\\Public\\|\\ProgramData\\') { 'HKLM' } else { 'HKCU' }
    return "$($hive):\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder"
  }
  if ($loc -match '^(HKCU|HKLM)\\.*\\Run
    $hive = $Matches[1]
    $kind = if ($loc -match 'WOW6432Node') { 'Run32' } else { 'Run' }
    return "$($hive):\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\$kind"
  }
  if ($loc -match '^(HKCU|HKLM)\\.*Startup') {
    $hive = $Matches[1]
    return "$($hive):\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder"
  }
  return $null
}
function Get-StartupEnabled($approvalPath, $name) {
  if (-not $approvalPath) { return $true }
  $key = Get-Item -LiteralPath $approvalPath -ErrorAction SilentlyContinue
  if ($key -and ($key.GetValueNames() -contains $name)) {
    $bytes = $key.GetValue($name)
    if ($bytes -is [byte[]] -and $bytes.Length -gt 0) { return (($bytes[0] % 2) -eq 0) }
  }
  return $true
}
function Get-Startup {
  $procs = Get-Process
  $boot = Get-BootImpact
  $items = @()
  $runLocations = @(
    @{ path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; location = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKCU:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; location = 'HKCU\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; location = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; location = 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' }
  )
  foreach ($source in $runLocations) {
    $key = Get-Item -LiteralPath $source.path -ErrorAction SilentlyContinue
    if (-not $key) { continue }
    foreach ($valueName in $key.GetValueNames()) {
      $command = [string]$key.GetValue($valueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
      $exePath = ''
      if ($command -match '^\s*"([^"]+\.exe)"') { $exePath = $Matches[1] }
      elseif ($command -match '^\s*(.+?\.exe)(?:\s|$)') { $exePath = $Matches[1].Trim('"') }
      $exe = if ($exePath) { [IO.Path]::GetFileNameWithoutExtension($exePath) } else { '' }
      $running = if ($exe) { @(Get-Process -Name $exe -ErrorAction SilentlyContinue) } else { @() }
      $publisher = if ($running.Count) { [string]$running[0].Company } elseif ($exePath -and (Test-Path -LiteralPath $exePath)) {
        try { [string](Get-Item -LiteralPath $exePath).VersionInfo.CompanyName } catch { '' }
      } else { '' }
      $approvalPath = Get-StartupApprovalPath $source.location
      $items += [pscustomobject]@{
        id = "$($source.location)|$valueName"
        name = $valueName
        location = $source.location
        command = $command
        exe = $exe
        publisher = $publisher
        running = [bool]$running
        ram = [int](($running | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
        impact = $(if ($exe -and $boot.ContainsKey($exe)) { $boot[$exe] } else { -1 })
        managed = [bool]$approvalPath
        enabled = Get-StartupEnabled $approvalPath $valueName
        approvalPath = $approvalPath
      }
    }
  }
  foreach ($entry in @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue)) {
    $name = [string]$entry.Name
    $location = [string]$entry.Location
    $command = [string]$entry.Command
    if (@($items | Where-Object { $_.name -eq $name -and $_.command -eq $command }).Count -gt 0) { continue }
    $exePath = ''
    if ($command -match '^\s*"([^"]+\.exe)"') { $exePath = $Matches[1] }
    elseif ($command -match '^\s*(.+?\.exe)(?:\s|$)') { $exePath = $Matches[1].Trim('"') }
    $exe = if ($exePath) { [IO.Path]::GetFileNameWithoutExtension($exePath) } else { '' }
    $running = if ($exe) { @(Get-Process -Name $exe -ErrorAction SilentlyContinue) } else { @() }
    $approvalPath = Get-StartupApprovalPath $location
    $items += [pscustomobject]@{
      id = "$location|$name"
      name = $name
      location = $location
      command = $command
      exe = $exe
      publisher = "$(($running | Select-Object -First 1).Company)"
      running = [bool]$running
      ram = [int](($running | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
      impact = $(if ($exe -and $boot.ContainsKey($exe)) { $boot[$exe] } else { -1 })
      managed = [bool]$approvalPath
      enabled = Get-StartupEnabled $approvalPath $name
      approvalPath = $approvalPath
    }
  }
  $items | Sort-Object { $_.ram } -Descending
}
function Card($title, $rows) { @{ title = $title; rows = @($rows | ForEach-Object { , @($_.k, $_.v) }) } }
function Row($k, $v) { @{ k = $k; v = "$v" } }
function Get-System {
  $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem; $cpu = @(Get-CimInstance Win32_Processor)[0]
  $mb = Get-CimInstance Win32_BaseBoard; $bios = Get-CimInstance Win32_BIOS; $gpus = @(Get-CimInstance Win32_VideoController); $mem = @(Get-CimInstance Win32_PhysicalMemory)
  $vol = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  $disks = foreach ($d in Get-PhysicalDisk) { Row $d.FriendlyName "$($d.HealthStatus) · $([int]($d.Size / 1GB)) GB" }
  $free = foreach ($d in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3') { Row "$($d.DeviceID) boş|$($d.DeviceID) free|$($d.DeviceID) свободно" "$([int]($d.FreeSpace / 1GB)) GB" }
  $net = foreach ($n in Get-NetAdapter -Physical | Where-Object Status -eq 'Up') { Row $n.Name $n.LinkSpeed }
  $sb = try { if (Confirm-SecureBootUEFI) { 'On' } else { 'Off' } } catch { '-' }
  $tpm = try { (Get-Tpm).TpmPresent } catch { '-' }
  $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode -ne 0)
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
      (Card 'Runtime ve sürücü durumu|Runtime and driver status|Состояние сред и драйверов' $missing))
    stats = @(@(
      (Row 'CPU kullanımı|CPU usage|Загрузка CPU' "$($cpu.LoadPercentage)%"),
      (Row 'RAM kullanımı|RAM usage|Загрузка RAM' "$([int](100 - 100 * $os.FreePhysicalMemory / $os.TotalVisibleMemorySize))%"),
      (Row 'C: doluluk|C: used|Занято на C:' "$([int](100 - 100 * $vol.FreeSpace / $vol.Size))%")) | ForEach-Object { , @($_.k, $_.v) })
    startup = @(Get-Startup) }
}
Add-Type -Namespace Lighter -Name Qos -MemberDefinition '[StructLayout(LayoutKind.Sequential)] public struct State { public uint Version, ControlMask, StateMask; } [DllImport("kernel32.dll", SetLastError=true)] public static extern bool SetProcessInformation(IntPtr h, int cls, ref State s, int size);'
function Set-EcoQos($proc) {
  # EcoQoS is a power-throttling hint, not a process-priority setting.
  $q = New-Object Lighter.Qos+State
  $q.Version = 1; $q.ControlMask = 1; $q.StateMask = 1
  if (-not [Lighter.Qos]::SetProcessInformation($proc.Handle, 4, [ref]$q, 12)) {
    $code = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
    throw "EcoQoS uygulanamadı (Windows hata kodu: $code)"
  }
}
function Invoke-Process($req) {
  $item = Get-Startup | Where-Object {
    if ($req.id) { $_.id -eq $req.id }
    else { $_.name -eq $req.name -and (-not $req.location -or $_.location -eq $req.location) }
  } | Select-Object -First 1
  if (-not $item) { throw 'Başlangıç girdisi listede bulunamadı. Listeyi yenileyip tekrar dene.' }

  if ($req.action -in @('startup-disable', 'startup-enable')) {
    if ('explorer', 'SecurityHealthSystray' -contains $item.exe) {
      throw 'Bu kritik Windows bileşeninin başlangıç durumu Lighter üzerinden değiştirilemez.'
    }
    if (-not $item.managed -or -not $item.approvalPath) {
      throw 'Bu başlangıç girdisi Windows tarafından listeleniyor ancak Lighter üzerinden yönetilemiyor.'
    }
    if ($req.action -eq 'startup-disable' -and -not $item.enabled) { return "$($item.name) başlangıçta zaten devre dışı." }
    if ($req.action -eq 'startup-enable' -and $item.enabled) { return "$($item.name) başlangıçta zaten etkin." }
    if (-not (Test-Path -LiteralPath $item.approvalPath)) {
      New-Item -Path $item.approvalPath -Force | Out-Null
    }
    $approvalKey = Get-Item -LiteralPath $item.approvalPath -ErrorAction Stop
    $oldBytes = $null
    if ($approvalKey.GetValueNames() -contains $item.name) { $oldBytes = $approvalKey.GetValue($item.name) }
    $bytes = New-Object byte[] 12
    if ($req.action -eq 'startup-disable') {
      # StartupApproved: tek değer devre dışı, kalan 8 bayt devre dışı bırakılma zamanıdır.
      $bytes[0] = [byte]3
      $fileTime = [BitConverter]::GetBytes([DateTime]::UtcNow.ToFileTimeUtc())
      [Array]::Copy($fileTime, 0, $bytes, 4, 8)
    } else {
      # 02 = etkin. Etkin durumda kalan baytlar sıfırlanır.
      $bytes[0] = [byte]2
    }
    New-ItemProperty -LiteralPath $item.approvalPath -Name $item.name -Value $bytes -PropertyType Binary -Force | Out-Null
    $stateText = if ($req.action -eq 'startup-disable') { 'devre dışı bırakıldı' } else { 'yeniden etkinleştirildi' }
    Log "Başlangıç kaydı $stateText : $($item.name) [$($item.location)]"
    return "$($item.name) başlangıç kaydı $stateText. Değişiklik bir sonraki oturum açılışında geçerli olur."
  }

  if ('explorer', 'SecurityHealthSystray' -contains $item.exe) { throw 'Bu sistem bileşeni durdurulamaz' }
  if (-not $item.exe) { throw 'Bu kayıt için çalışan işlem eşleştirilemedi.' }
  if ($req.action -eq 'stop') {
    $running = @(Get-Process -Name $item.exe -ErrorAction SilentlyContinue)
    if (-not $running) { return "$($item.name) şu anda çalışmıyor." }
    $running | Stop-Process -ErrorAction Stop
    return "$($item.name) işlemi durduruldu. Bu işlem başlangıç kaydını devre dışı bırakmaz."
  }
  $running = @(Get-Process -Name $item.exe -ErrorAction SilentlyContinue)
  if (-not $running) { throw 'Uygulama şu anda çalışmıyor; EcoQoS yalnızca çalışan işlem için uygulanabilir.' }
  $running | ForEach-Object { Set-EcoQos $_ }
  "$($item.name) işlemlerine EcoQoS güç tasarrufu ipucu uygulandı. Uygulama yeniden başlatıldığında tekrar uygulanması gerekir."
}

# Video kanal adları YouTube oEmbed bilgisinden okunur
function Get-Channels($ids) {
  $map = @{}
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  foreach ($id in $ids) {
    if ($id -notmatch '^[A-Za-z0-9_-]{11}$') { continue }
    try { $r = Invoke-WebRequest "https://www.youtube.com/oembed?format=json&url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3D$id" -TimeoutSec 4 -UseBasicParsing; $map[$id] = ([Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) | ConvertFrom-Json) | ForEach-Object { @{ author = $_.author_name; title = $_.title } } } catch { Log "Kanal adı alınamadı $id $_" }
  }
  $map
}

# Bakım merkezi: yalnızca Temp, güncelleme önbelleği ve geri dönüşüm kutusu; kişisel klasörlere dokunulmaz
function Get-TempFiles {
  $limit = (Get-Date).AddDays(-1)
  $roots = @($env:TEMP, (Join-Path $env:windir 'Temp')) | Where-Object { $_ } | Select-Object -Unique
  foreach ($p in $roots) {
    if (Test-Path -LiteralPath $p) {
      Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt $limit }
    }
  }
}
function Clear-TempFiles {
  [long]$freed = 0
  $removed = 0
  $skipped = 0
  foreach ($file in @(Get-TempFiles)) {
    try {
      $length = [long]$file.Length
      Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
      $freed += $length
      $removed++
    } catch {
      $skipped++
    }
  }
  [pscustomobject]@{ Freed = $freed; Removed = $removed; Skipped = $skipped }
}
function Get-Sum($items) { [long](($items | Measure-Object Length -Sum).Sum) }
function Get-WuFiles { Get-ChildItem "$env:windir\SoftwareDistribution\Download" -Recurse -File -Force -ErrorAction SilentlyContinue }
function Get-BinSize { $sum = 0; try { foreach ($i in (New-Object -ComObject Shell.Application).NameSpace(10).Items()) { $sum += $i.ExtendedProperty('Size') } } catch { }; [long]$sum }
function Get-Cleaned { $f = Join-Path $dir 'temizlenen.txt'; if (Test-Path $f) { [long](Get-Content $f) } else { [long]0 } }
function Get-Care {
  $vol = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  @{ temp = Get-Sum (Get-TempFiles); wu = Get-Sum (Get-WuFiles); bin = Get-BinSize; free = [long]$vol.FreeSpace; total = [long]$vol.Size; cleaned = Get-Cleaned }
}
function Invoke-Care($ids) {
  $done = @(); $freed = [long]0
  $long = @{ sfc = 'sfc /scannow'; dism = 'DISM /Online /Cleanup-Image /RestoreHealth'; disk = "Repair-Volume -DriveLetter $("$env:SystemDrive"[0]) -Scan"; store = 'DISM /Online /Cleanup-Image /AnalyzeComponentStore' }
  $run = @()
  foreach ($id in $ids) {
    try {
      if ($id -eq 'temp') { $result = Clear-TempFiles; $freed += [long]$result.Freed; $done += "Geçici dosyalar temizlendi: $($result.Removed) dosya. Atlanan: $($result.Skipped) dosya." }
      elseif ($id -eq 'dns') { Clear-DnsClientCache; $done += 'DNS önbelleği temizlendi.' }
      elseif ($id -eq 'bin') { $len = Get-BinSize; Clear-RecycleBin -Force -ErrorAction SilentlyContinue; $freed += $len - (Get-BinSize); $done += 'Geri dönüşüm kutusu boşaltıldı.' }
      elseif ($id -eq 'wu') {
        $before = Get-Sum (Get-WuFiles)
        Clear-WindowsUpdateCache
        $freed += [math]::Max([long]0, ($before - (Get-Sum (Get-WuFiles))))
        $done += 'Güncelleme önbelleği temizlendi; Windows Update servisinin önceki çalışma durumu korundu.'
      }
      elseif ($long.ContainsKey($id)) { $run += $long[$id]; $done += "$id ayrı pencerede çalışıyor." }
    } catch { $done += "$id yapılamadı: $($_.Exception.Message)"; Log "HATA bakım $id $_" }
  }
  if ($run) { Start-Process powershell.exe -ArgumentList "-NoExit -NoProfile -Command $($run -join '; ')" }
  if ($freed -gt 0) { Set-Content (Join-Path $dir 'temizlenen.txt') ((Get-Cleaned) + $freed) }
  Log "Bakım: $($ids -join ',')"
  ($done -join "`n") + "`n`nBoşaltılan alan: $([math]::Round($freed / 1MB, 1)) MB"
}

$html = @'
<!doctype html>
<html lang="tr"><head><meta charset="utf-8"><title>Lighter 1.1.0-dev.1</title>
<link href="https://fonts.googleapis.com/css2?family=Figtree:wght@400;600;800&display=swap" rel="stylesheet">
<style>
body{margin:0}
.dark{--bg:linear-gradient(to bottom,#000 0%,#02050a 50%,#081830 100%);--fg:#f4f4f5;--mut:#b4b4bc;--card:rgba(255,255,255,.07);--line:rgba(255,255,255,.12);--ac:#0078d4;--hd:#4cc2ff;--warn:#ff9d9d;--on:#fff;--solid:#0b1424}
.light{--bg:linear-gradient(to bottom,#fff 0%,#eef3fa 45%,#c3d6f0 100%);--fg:#18181b;--mut:#4b4b53;--card:rgba(255,255,255,.75);--line:rgba(0,0,0,.12);--ac:#0067c0;--hd:#005a9e;--warn:#b3261e;--on:#fff;--solid:#fff}
button{font:inherit;cursor:pointer;border:0;border-radius:99px;color:var(--fg);background:transparent;transition:background .25s,color .25s}
button:hover{background:var(--card)}
input[type=checkbox]{width:14px;height:14px;margin:0;accent-color:var(--ac);flex:none}
@keyframes f0{from{opacity:0;transform:translateY(8px)}}
@keyframes f1{from{opacity:0;transform:translateY(8px)}}
@media (prefers-reduced-motion:reduce){*{animation:none!important;transition:none!important}}
.i{position:relative;display:flex;align-items:center;gap:7px;height:22px;font-size:12.5px;white-space:nowrap;cursor:pointer}
.tip{position:absolute;left:0;top:23px;width:240px;white-space:normal;padding:10px 12px;border-radius:14px;background:var(--solid);color:var(--fg);border:1px solid var(--ac);box-shadow:0 10px 28px rgba(0,0,0,.45);transform:translateY(-6px);font-size:12px;line-height:1.35;opacity:0;pointer-events:none;transition:opacity .2s,transform .2s;z-index:5}
.i:hover .tip,.i:has(:focus-visible) .tip{opacity:1;transform:none;transition-delay:.25s}
section:nth-child(4n):not(.ag section) .tip{left:auto;right:0}
.app{height:40px;padding:0 4px;border-radius:12px;transition:background .2s}
.app:hover{background:var(--card)}
.app .tip{top:41px}
section:nth-child(4n):not(.ag section) .tip{left:auto;right:0}
.card{height:44px;gap:9px;padding:0 10px;border:1px solid;border-radius:12px;transition:background .2s,border-color .2s,transform .2s}
.card:hover{transform:translateY(-1px);border-color:var(--ac)!important}
.card:focus-within{outline:2px solid var(--hd)}
.card .tip{top:47px;left:0;right:auto}
.card:nth-of-type(4n) .tip{left:auto;right:0}
.i:hover,.i:focus-within{z-index:30}
@keyframes load{from{width:0}to{width:100%}}
html,body{width:100%;height:100%;overflow:hidden}
*{scrollbar-width:thin;scrollbar-color:rgba(128,140,170,.4) transparent}
</style>
<link rel="icon" type="image/svg+xml" href="data:image/svg+xml,%3Csvg%20xmlns%3D%22http%3A//www.w3.org/2000/svg%22%20viewBox%3D%220%200%2024%2024%22%20fill%3D%22none%22%20stroke%3D%22%234cc2ff%22%20stroke-width%3D%222.2%22%20stroke-linecap%3D%22round%22%3E%3Cpath%20d%3D%22M20%204C11%203%206%209%206%2017c8%200%2014-4%2014-13zM3%2021L15%209M9%2015h6%22/%3E%3C/svg%3E"><style>span:has(>img[data-ok]){background:transparent!important;color:transparent!important}.vid{transition:transform .22s ease,box-shadow .22s ease}.vid:hover,.vid:focus-visible{transform:scale(1.06);box-shadow:0 14px 34px rgba(0,0,0,.55);border-color:var(--ac)!important;position:relative;z-index:5}@media (prefers-reduced-motion:reduce){.vid{transition:none}}</style><style>.chip{padding:6px 16px;border:1px solid var(--line)}.vid .play{position:absolute;left:50%;top:50%;width:46px;height:46px;margin:-23px 0 0 -23px;border-radius:50%;background:rgba(0,120,212,.92);color:#fff;font-size:18px;display:flex;align-items:center;justify-content:center;opacity:0;transform:scale(.7);transition:.22s}.vid:hover .play,.vid:focus-visible .play{opacity:1;transform:none}</style><style>.orb{position:relative;width:120px;height:120px;display:flex;align-items:center;justify-content:center}.orb span{width:96px;height:96px;border-radius:50%;background:linear-gradient(145deg,#2b9bf0,#004a86);display:flex;align-items:center;justify-content:center;box-shadow:0 12px 34px rgba(0,120,212,.45);animation:float 3.5s ease-in-out infinite}.orb i{position:absolute;inset:10px;border-radius:50%;border:2px solid #2b9bf0;opacity:0;animation:ring 3s ease-out infinite}.orb i+i{animation-delay:1.5s}.orb.busy i{animation-duration:1.4s}.orb.busy i+i{animation-delay:.7s}@keyframes ring{0%{transform:scale(.85);opacity:.8}100%{transform:scale(1.45);opacity:0}}@keyframes float{50%{transform:translateY(-5px)}}button.go{height:48px;padding:0 40px;font-size:16px;font-weight:700;background:var(--ac);color:#fff;box-shadow:0 8px 24px rgba(0,120,212,.45);transition:transform .2s}button.go:hover{background:var(--ac);transform:scale(1.05)}.tile{padding:12px 14px;border-radius:16px;background:var(--card);border:1px solid var(--line);text-align:left;animation:f0 .5s ease backwards}.slide{width:40%;height:100%;border-radius:9px;background:var(--ac);animation:slide 1.3s ease-in-out infinite}@keyframes slide{0%{transform:translateX(-100%)}100%{transform:translateX(250%)}}.pulse{padding:5px 12px;border-radius:99px;border:1px solid var(--line);font-size:12px;animation:pulse 2.4s ease-in-out infinite}@keyframes pulse{0%,60%,100%{background:transparent;color:var(--mut)}30%{background:var(--ac);color:#fff}}</style><style>.hero{display:flex;align-items:center;gap:16px;flex-wrap:wrap;padding:18px 20px;border-radius:22px;background:linear-gradient(120deg,#0078d4,#00386b);color:#fff}.box{padding:14px 16px;border-radius:20px;background:var(--card);border:1px solid var(--line)}.lift{transition:transform .2s,border-color .2s}.lift:hover{transform:translateY(-3px);border-color:var(--ac)}</style><style>[style*="background:var(--ac)"],button.go,.slide,.vid .play,.orb span{background-image:linear-gradient(120deg,#0078d4,#00386b)!important}</style></head><body><div id="root"></div>
<template id="tpl">
<div class="{{theme}}" style="position:relative;width:100%;height:100vh;overflow:hidden;box-sizing:border-box;display:flex;gap:10px;padding:10px;background:var(--bg);color:var(--fg);font-family:Figtree,'Segoe UI',sans-serif;font-size:13px">
<nav style="width:{{navW}};flex:none;box-sizing:border-box;overflow:hidden;border-radius:20px;background:var(--card);padding:12px 8px;display:flex;flex-direction:column;gap:8px;transition:width .35s cubic-bezier(.4,0,.2,1)">
<div style="display:flex;align-items:center;gap:6px;height:30px;padding:0 8px;font-size:22px;font-weight:800;white-space:nowrap"><svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="var(--hd)" stroke-width="1.8" stroke-linecap="round" aria-hidden="true" style="vertical-align:-2px;flex:none"><path d="M20 4C11 3 6 9 6 17c8 0 14-4 14-13zM3 21L15 9M9 15h6"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">Lighter</span></div>
<button aria-label="{{navLabel}}" onClick="{{navToggle}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 6h16M4 12h16M4 18h16"/></svg></button>
<button onClick="{{goSys}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{sBg}};color:{{sFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M3 4h18v12H3zM8 20h8M12 16v4"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{sName}}</span></button><button onClick="{{goOpt}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{optBg}};color:{{optFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M13 2L4 14h7l-1 8 9-12h-7z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{optName}}</span></button><button onClick="{{goCare}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{cBg}};color:{{cFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="flex:none"><path d="M14 6a4 4 0 0 0-5 5l-6 6 4 4 6-6a4 4 0 0 0 5-5l-3 3-3-1-1-3z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{cName}}</span></button>
<button onClick="{{goApps}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{aBg}};color:{{aFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{aName}}</span></button><button onClick="{{goBench}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{bBg}};color:{{bFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 18a8 8 0 1 1 16 0M12 18l4-5"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{bName}}</span></button><button onClick="{{goGuide}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{gBg}};color:{{gFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 5h6l2 2 2-2h6v14h-6l-2 2-2-2H4zM12 7v14"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{gName}}</span></button>
</nav>
<main style="flex:1;min-width:0;min-height:0;display:flex;flex-direction:column;gap:8px">
<div style="display:flex;gap:8px">
<input aria-label="{{search}}" placeholder="{{search}}" value="{{q}}" onChange="{{type}}" style="flex:1;height:30px;border-radius:99px;border:1px solid var(--line);background:var(--card);color:var(--fg);padding:0 14px;font:inherit">
<div style="position:relative"><button aria-label="Dil" onClick="{{langToggle}}" style="height:30px;display:flex;align-items:center;gap:6px;padding:0 10px;background:var(--card)"><img src="{{langIcon}}" alt="" width="20" height="14" style="border-radius:4px">▾</button><template data-if="{{langOpen}}"><div style="position:absolute;right:0;top:34px;z-index:9;background:var(--solid);border:1px solid var(--line);border-radius:14px;padding:4px;min-width:130px;display:flex;flex-direction:column"><template data-for="{{langs}}" data-as="o"><button onClick="{{o.pick}}" style="display:flex;align-items:center;gap:8px;padding:7px 10px;background:{{o.bg}};color:{{o.fg}}"><img src="{{o.icon}}" alt="" width="20" height="14" style="border-radius:4px">{{o.name}}</button></template></div></template></div>
<div style="position:relative"><button aria-label="Tema" onClick="{{themeToggle}}" style="height:30px;display:flex;align-items:center;gap:6px;padding:0 10px;background:var(--card)"><img src="{{themeIcon}}" alt="" width="20" height="14" style="border-radius:4px">▾</button><template data-if="{{themeOpen}}"><div style="position:absolute;right:0;top:34px;z-index:9;background:var(--solid);border:1px solid var(--line);border-radius:14px;padding:4px;min-width:130px;display:flex;flex-direction:column"><template data-for="{{themes}}" data-as="o"><button onClick="{{o.pick}}" style="display:flex;align-items:center;gap:8px;padding:7px 10px;background:{{o.bg}};color:{{o.fg}}"><img src="{{o.icon}}" alt="" width="20" height="14" style="border-radius:4px">{{o.name}}</button></template></div></template></div>
</div>
<template data-if="{{isOpt}}"><div style="display:contents">
<label style="display:flex;align-items:center;gap:10px;padding:8px 14px;border-radius:14px;background:var(--card);border:1px solid var(--ac);cursor:pointer"><input type="checkbox" checked="{{rp}}" onChange="{{rpToggle}}"><span><b style="display:block">{{rpT}}</b><span style="font-size:12px;color:var(--mut)">{{rpD}}</span></span></label>
<div style="display:flex;gap:6px;align-items:center"><span style="color:var(--mut);margin-right:4px">{{rec}}</span>
<template data-for="{{presets}}" data-as="p"><button onClick="{{p.pick}}" style="flex:1;height:28px;border:1px solid var(--line)">{{p.name}}{{p.warn}}</button></template></div>
<div style="flex:1;display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:8px;align-content:start;min-height:0;overflow:auto;padding-bottom:60px;animation:{{anim}}">
<template data-for="{{groups}}" data-as="g"><section style="background:var(--card);border-radius:16px;padding:8px 10px"><div style="font-weight:800;color:var(--hd);padding-bottom:4px">{{g.name}}</div>
<template data-for="{{g.items}}" data-as="r"><label class="i"><input type="checkbox" checked="{{r.on}}" onChange="{{r.toggle}}"><span style="overflow:hidden;text-overflow:ellipsis;color:{{r.color}}">{{r.t}}</span><template data-if="{{r.perm}}"><span role="img" aria-label="{{r.permT}}" title="{{r.permT}}" style="flex:none;margin-left:auto;display:grid;place-items:center;width:20px;height:20px;border-radius:50%;color:var(--warn);border:1px solid var(--line);background:var(--card)"><svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 11h12v9H6zM9 11V8a3 3 0 0 1 6 0v3"></path></svg></span></template><span class="tip">{{r.d}}<template data-if="{{r.perm}}"><br><b style="color:var(--warn)">{{r.permT}}</b></template></span></label></template></section></template>
</div>
<div style="display:flex;gap:8px;align-items:center">
<div style="flex:1;color:var(--mut)">{{count}}</div>
<button onClick="{{clear}}" style="height:34px;padding:0 14px">{{clearT}}</button>
<button style="height:34px;padding:0 18px;border:1px solid var(--line)" onClick="{{doUndo}}">{{undo}}</button>
<button style="height:34px;padding:0 22px;background:var(--ac);color:var(--on);font-weight:600" onClick="{{doApply}}">{{apply}}</button>
</div>
</div></template>
<template data-if="{{isApps}}"><div style="display:flex;gap:6px;flex-wrap:wrap"><template data-for="{{chips}}" data-as="c"><button onClick="{{c.pick}}" style="padding:4px 12px;border:1px solid var(--line);background:{{c.bg}};color:{{c.fg}}">{{c.name}}</button></template></div>
<div class="ag" style="flex:1;min-height:0;overflow:auto;padding-bottom:110px;animation:{{anim}}">
<template data-for="{{appGroups}}" data-as="g"><section><button onClick="{{g.fold}}" style="padding:4px 8px;margin:4px 0;font-weight:800;font-size:14px;color:var(--hd)">{{g.name}}</button>
<div style="display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:6px"><template data-for="{{g.shown}}" data-as="r"><label class="i card" style="border-color:{{r.bd}};background:{{r.bg}}"><input type="checkbox" checked="{{r.on}}" onChange="{{r.toggle}}" style="position:absolute;opacity:0"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:{{r.hue}};color:#fff;font-weight:800;text-align:center;line-height:26px;position:relative">{{r.l}}<template data-if="{{r.icon}}"><img src="{{r.icon}}" data-alt="{{r.alt}}" alt="" referrerpolicy="no-referrer" style="position:absolute;inset:0;width:26px;height:26px;border-radius:6px;object-fit:contain"></template></span><span style="overflow:hidden;text-overflow:ellipsis;font-weight:600">{{r.t}}</span><span class="tip"><b>{{r.d}}</b><br>{{r.tags}}<br>{{r.lic}}<br>{{r.arch}}</span></label></template></div></section></template></div>
<div style="display:flex;justify-content:flex-end;align-items:center;gap:8px"><span style="flex:1;color:var(--mut);font-size:12px">{{umsg}}</span><button onClick="{{appClear}}" style="height:34px;padding:0 14px">{{clearT}}</button><button style="height:34px;padding:0 22px;background:var(--ac);color:var(--on);font-weight:600" onClick="{{doInstall}}">{{install}}</button><button onClick="{{update}}" style="height:34px;padding:0 22px;border:1px solid var(--ac);font-weight:600">{{updateT}}</button></div></template>
<template data-if="{{isSys}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:10px;animation:{{anim}}">
<template data-if="{{done}}"><div style="flex:none;display:flex;align-items:center;gap:12px"><h1 style="flex:1;margin:0;font-size:22px">{{sysT}}</h1><button onClick="{{scan}}" style="height:36px;padding:0 22px;border:1px solid var(--ac)">{{againT}}</button></div></template>
<template data-if="{{idle}}"><div style="margin:auto;width:100%;max-width:720px;display:flex;flex-direction:column;align-items:center;gap:16px;text-align:center;padding:10px 0">
<div class="orb"><i></i><i></i><span><svg width="46" height="46" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 4h18v12H3zM8 20h8M12 16v4M6 11h3l2-4 3 7 2-3h2"/></svg></span></div>
<div><h1 style="margin:0;font-size:28px">{{sysT}}</h1><p style="margin:8px auto 0;max-width:460px;color:var(--mut);line-height:1.55">{{heroT}}</p></div>
<button class="go" onClick="{{scan}}">{{scanT}}</button>
<div style="width:100%;display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin-top:6px"><template data-for="{{tiles}}" data-as="t"><div class="tile" style="animation-delay:{{t.d}}"><b style="display:block;color:var(--hd)">{{t.h}}</b><span style="font-size:12px;color:var(--mut)">{{t.t}}</span></div></template></div>
</div></template>
<template data-if="{{scanning}}"><div role="status" style="margin:auto;display:flex;flex-direction:column;align-items:center;gap:16px;text-align:center">
<div class="orb busy"><i></i><i></i><span><svg width="46" height="46" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" aria-hidden="true"><path d="M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM16 16l4 4"/></svg></span></div>
<b style="font-size:18px">{{wait}}</b>
<div style="width:280px;height:6px;border-radius:9px;background:var(--line);overflow:hidden"><div class="slide"></div></div>
<div style="display:flex;gap:8px;flex-wrap:wrap;justify-content:center;max-width:520px"><template data-for="{{tiles}}" data-as="t"><span class="pulse" style="animation-delay:{{t.d}}">{{t.h}}</span></template></div>
</div></template>
<template data-if="{{done}}"><div style="flex:none;display:flex;flex-direction:column;gap:12px;padding:0 4px 14px;animation:f0 .4s ease">
<div class="hero"><div style="flex:1;min-width:220px"><b style="font-size:18px;display:block">{{recT}}</b><div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:10px"><template data-for="{{specs}}" data-as="x"><span style="padding:4px 12px;border-radius:99px;background:rgba(255,255,255,.14);font-size:12px">{{x}}</span></template></div></div><button onClick="{{useRec}}" style="height:40px;padding:0 24px;background:#fff;color:#004a86;font-weight:700">{{useT}}</button></div>
<section class="box" style="border-color:var(--ac)"><div style="display:flex;align-items:center;gap:12px"><div style="flex:1"><b style="font-size:16px">{{stT}}</b><div style="color:var(--mut);font-size:12px">{{stHint}}</div></div><button onClick="{{stGo}}" style="height:34px;padding:0 20px;background:var(--ac);color:var(--on);font-weight:600">{{stGoT}}</button></div>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));column-gap:28px;margin-top:8px"><template data-for="{{stTop}}" data-as="a"><div style="display:flex;align-items:center;gap:10px;padding:8px 0;border-top:1px solid var(--line)"><span aria-hidden="true" style="flex:none;width:8px;height:8px;border-radius:50%;background:{{a.ic}}"></span><span style="flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">{{a.name}}</span><span style="color:{{a.ic}};font-size:12px">{{a.impact}}</span><span style="color:var(--mut);font-size:12px;width:62px;text-align:right">{{a.ram}}</span></div></template></div></section>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:12px"><template data-for="{{rings}}" data-as="t"><div class="box" style="display:flex;align-items:center;gap:14px"><div style="flex:none;width:68px;height:68px;border-radius:50%;background:conic-gradient({{t.g}} {{t.v}},var(--line) 0);display:flex;align-items:center;justify-content:center"><b style="width:52px;height:52px;border-radius:50%;background:var(--solid);display:flex;align-items:center;justify-content:center;font-size:15px">{{t.v}}</b></div><span style="color:var(--mut)">{{t.k}}</span></div></template></div>
<template data-if="{{full}}"><div class="box" style="display:flex;align-items:center;gap:12px;border-color:#e8890c"><span style="flex:1">⚠ {{fullT}}</span><button onClick="{{goCare}}" style="padding:6px 16px;border:1px solid var(--ac)">{{cName}}</button></div></template>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:12px"><template data-for="{{others}}" data-as="c"><section class="box lift"><div style="display:flex;align-items:center;gap:10px;margin-bottom:6px"><span style="flex:none;width:34px;height:34px;border-radius:12px;background:var(--ac);color:#fff;display:flex;align-items:center;justify-content:center"><svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{{c.ic}}"/></svg></span><b style="font-size:14px">{{c.name}}</b></div><template data-for="{{c.rows}}" data-as="r"><div style="display:flex;justify-content:space-between;gap:12px;padding:7px 0;border-top:1px solid var(--line)"><span style="color:var(--mut);min-width:0;overflow:hidden;text-overflow:ellipsis">{{r.k}}</span><span style="text-align:right;font-weight:600;color:{{r.fg}}">{{r.v}}</span></div></template></section></template></div>
</div></template>
</div></template>
<template data-if="{{isStart}}"><div style="flex:1;min-height:0;display:flex;flex-direction:column;gap:8px;animation:{{anim}}">
<div style="display:flex;align-items:center;gap:10px"><button onClick="{{back}}" style="height:32px;padding:0 14px;border:1px solid var(--line)">← {{backT}}</button><div><h1 style="margin:0;font-size:20px">{{stT}}</h1><div style="color:var(--mut);font-size:12px">{{stSum}}</div></div></div>
<div style="flex:1;min-height:0;overflow:auto;background:var(--card);border:1px solid var(--line);border-radius:18px">
<div style="display:grid;grid-template-columns:minmax(0,1fr) 60px 40px 60px 100px 310px;gap:8px;padding:10px 14px;color:var(--mut);border-bottom:1px solid var(--line)"><template data-for="{{stH}}" data-as="h"><span>{{h}}</span></template><span></span></div>
<template data-for="{{stApps}}" data-as="a"><div style="display:grid;grid-template-columns:minmax(0,1fr) 60px 40px 60px 100px 310px;gap:8px;align-items:center;padding:7px 14px;border-bottom:1px solid var(--line)">
<span style="display:flex;align-items:center;gap:8px;min-width:0"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:var(--ac);color:#fff;font-weight:800;text-align:center;line-height:26px">{{a.l}}</span><span style="min-width:0"><b style="display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{{a.name}}</b><span style="font-size:11px;color:var(--mut)">{{a.pub}}</span></span></span>
<b style="color:{{a.ic}}">{{a.impact}}</b><span>{{a.cpu}}</span><span>{{a.ram}}</span><span style="font-size:12px">{{a.status}}</span>
<span style="display:flex;gap:6px;justify-content:flex-end"><template data-if="{{a.canStop}}"><button onClick="{{a.stop}}" style="padding:4px 10px;border:1px solid var(--line)">{{a.stopT}}</button></template><template data-if="{{a.canEco}}"><button onClick="{{a.eco}}" style="padding:4px 8px;border:1px solid var(--ac);font-size:11px;white-space:nowrap">{{a.ecoT}}</button></template><template data-if="{{a.canToggleStartup}}"><button onClick="{{a.startup}}" style="padding:4px 8px;border:1px solid var(--warn);font-size:11px;white-space:nowrap">{{a.startupT}}</button></template></span></div></template></div></div></template>
<template data-if="{{searching}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:6px"><div role="status" style="color:var(--mut)">{{foundT}}</div>
<template data-if="{{none}}"><div>{{noneT}}</div></template>
<template data-for="{{found}}" data-as="f"><div style="display:flex;align-items:center;gap:10px;padding:7px 14px;border-radius:14px;background:var(--card)"><template data-if="{{f.box}}"><input type="checkbox" aria-label="{{f.t}}" checked="{{f.on}}" onChange="{{f.toggle}}"></template><span style="flex:1;min-width:0"><b style="display:block">{{f.t}}</b><span style="font-size:11px;color:var(--mut)">{{f.where}}</span></span><button onClick="{{f.open}}" style="padding:4px 14px;border:1px solid var(--line)">{{openT}} →</button></div></template></div></template>
<template data-if="{{isBench}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:10px"><style>.bw{width:100%;max-width:780px;margin:0 auto;display:flex;flex-direction:column;gap:14px;padding:0 6px 16px;box-sizing:border-box}.bp{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px}.bp button{display:flex;flex-direction:column;align-items:center;gap:6px;padding:18px 8px;border:1px solid var(--line);border-radius:20px;font-size:16px;cursor:pointer;transition:transform .25s ease,border-color .32s ease,background-color .32s ease,color .32s ease,box-shadow .32s ease}.bp button:hover{transform:translateY(-2px);border-color:var(--hd)}.bp small{font-size:12px;opacity:.8}.bc{box-shadow:inset 0 1px 0 var(--line);background:var(--card);border:1px solid var(--line);border-radius:18px;padding:18px 20px}
@keyframes benchFadeA{0%{opacity:0;transform:translate3d(0,12px,0) scale(.992);filter:blur(1.5px)}65%{opacity:.88;filter:blur(.35px)}100%{opacity:1;transform:translate3d(0,0,0) scale(1);filter:blur(0)}}
@keyframes benchFadeB{0%{opacity:0;transform:translate3d(0,12px,0) scale(.992);filter:blur(1.5px)}65%{opacity:.88;filter:blur(.35px)}100%{opacity:1;transform:translate3d(0,0,0) scale(1);filter:blur(0)}}
.bench-fade-a,.bench-fade-b{will-change:opacity,transform,filter;animation-duration:.58s;animation-timing-function:cubic-bezier(.22,1,.36,1);animation-fill-mode:both}
.bench-fade-a{animation-name:benchFadeA}
.bench-fade-b{animation-name:benchFadeB}
.bench-intro{display:flex;flex-direction:column;gap:7px;padding:2px 2px 5px}
.bench-eyebrow{font-size:10px;font-weight:800;letter-spacing:.13em;text-transform:uppercase;color:var(--hd)}
.bench-intro h2{margin:0;font-size:21px;line-height:1.25;font-weight:750;color:var(--fg)}
.bench-intro p{margin:0;max-width:680px;color:var(--mut);font-size:13px;line-height:1.6}
.bench-help{display:block;color:var(--mut);font-size:11px;line-height:1.45;margin-top:1px}
.bench-note-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:10px}
.bench-note{padding:12px 14px;border:1px solid var(--line);border-radius:13px;background:var(--solid);display:flex;flex-direction:column;gap:5px}
.bench-note b{font-size:12px;color:var(--hd)}.bench-note b.bench-eyebrow{font-size:10px;line-height:1.4;font-weight:800;letter-spacing:.13em;text-transform:uppercase;color:var(--hd)}
.bench-note span{font-size:12px;line-height:1.5;color:var(--mut)}
@media (prefers-reduced-motion:reduce){.bench-fade-a,.bench-fade-b{animation:none!important;filter:none!important;transform:none!important}}.bf{height:40px;border-radius:12px;border:1px solid var(--line);background:var(--solid);color:var(--fg);padding:0 12px;font:inherit;width:100%;box-sizing:border-box}.bn{flex:none;width:28px;height:28px;border-radius:50%;display:grid;place-items:center;font-weight:700;border:2px solid var(--line);box-sizing:border-box;transition:background-color .42s ease,border-color .42s ease,color .42s ease}</style><div class="bw">
<h1 style="margin:0;font-size:28px">Benchmark</h1>
<div class="bp"><template data-for="{{parts}}" data-as="p"><button onClick="{{p.pick}}" aria-pressed="{{p.on}}" style="background:{{p.bg}};color:{{p.fg}}"><svg width="34" height="34" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{{p.icon}}"></path></svg><b>{{p.name}}</b><small>{{p.time}}</small></button></template></div>
<div style="display:flex;padding:4px 0"><template data-for="{{steps}}" data-as="t"><div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12px;position:relative"><div style="position:absolute;top:13px;left:0;right:0;height:2px;background:{{t.c}};transition:background-color .42s ease"></div><span class="bn" style="position:relative;background:{{t.bg}};border-color:{{t.c}};color:{{t.fg}}">{{t.n}}</span><span>{{t.name}}</span></div></template></div>
<template data-if="{{s0}}"><div style="display:flex;flex-direction:column;gap:16px" class="bc bench-stage {{benchFx}}">
<div class="bench-intro"><span class="bench-eyebrow">{{introEyebrow}}</span><p>{{introDesc}}</p></div>
<template data-if="{{isCpu}}"><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:14px;align-items:start"><div style="position:relative;display:flex;flex-direction:column;gap:6px"><span class="bench-eyebrow">{{sockT}}</span><button onClick="{{sockToggle}}" aria-expanded="{{sockOpen}}" style="display:flex;justify-content:space-between;align-items:center;gap:8px;height:42px;padding:0 18px;border-radius:99px;border:1px solid var(--line);background:var(--solid);color:var(--fg);cursor:pointer;text-align:left"><span>{{sock}}</span><span aria-hidden="true">{{sockArrow}}</span></button><small class="bench-help">{{sockHelp}}</small><template data-if="{{sockOpen}}"><div style="position:absolute;top:100%;left:0;right:0;z-index:20;margin-top:6px;padding:6px;max-height:260px;overflow:auto;border-radius:18px;border:1px solid var(--line);background:var(--solid);box-shadow:0 12px 32px rgba(0,0,0,.35);display:flex;flex-direction:column;gap:2px"><template data-for="{{sockList}}" data-as="o"><button onClick="{{o.pick}}" style="flex:none;padding:9px 14px;border:0;border-radius:99px;text-align:left;cursor:pointer;background:{{o.bg}};color:{{o.fg}}">{{o.name}}</button></template></div></template></div><div style="position:relative;display:flex;flex-direction:column;gap:6px"><span class="bench-eyebrow">{{modelT}}</span><button onClick="{{modelToggle}}" aria-expanded="{{modelOpen}}" style="display:flex;justify-content:space-between;align-items:center;gap:8px;height:42px;padding:0 18px;border-radius:99px;border:1px solid var(--line);background:var(--solid);color:var(--fg);cursor:pointer;text-align:left"><span>{{modelLabel}}</span><span aria-hidden="true">{{modelArrow}}</span></button><small class="bench-help">{{modelHelp}}</small><template data-if="{{modelOpen}}"><div style="position:absolute;top:100%;left:0;right:0;z-index:20;margin-top:6px;padding:6px;max-height:260px;overflow:auto;border-radius:18px;border:1px solid var(--line);background:var(--solid);box-shadow:0 12px 32px rgba(0,0,0,.35);display:flex;flex-direction:column;gap:2px"><template data-for="{{modelList}}" data-as="o"><button onClick="{{o.pick}}" style="flex:none;padding:9px 14px;border:0;border-radius:99px;text-align:left;cursor:pointer;background:{{o.bg}};color:{{o.fg}}">{{o.name}}</button></template></div></template></div></div></template>
<template data-if="{{isRam}}"><div class="bench-note-grid"><div class="bench-note"><b class="bench-eyebrow">{{ramPerfTitle}}</b><span>{{ramPerfDesc}}</span></div><div class="bench-note"><b class="bench-eyebrow">{{ramStabilityTitle}}</b><span>{{ramStabilityDesc}}</span></div></div></template>
<template data-if="{{isSsd}}"><div style="display:flex;flex-direction:column;gap:8px"><span class="bench-eyebrow">{{specHeading}}</span><span class="bench-help">{{specT}}</span><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:10px"><template data-for="{{spec}}" data-as="q"><label style="flex:1;display:flex;flex-direction:column;gap:3px;font-size:12px">{{q.name}}<input value="{{q.v}}" onChange="{{q.set}}" class="bf"></label></template></div></div></template>
<template data-for="{{tools}}" data-as="d"><div style="display:flex;align-items:center;gap:14px;border-top:1px solid var(--line);padding-top:14px"><span aria-hidden="true" style="width:40px;height:40px;border-radius:12px;display:grid;place-items:center;background:var(--solid);border:1px solid var(--line);color:var(--hd);font-weight:800;font-size:17px;position:relative;flex:none">{{d.ini}}<img src="{{d.icon}}" data-alt="{{d.alt}}" alt="" referrerpolicy="no-referrer" style="position:absolute;inset:0;margin:auto;width:28px;height:28px;border-radius:6px;object-fit:contain;background:var(--solid)"></span><span style="flex:1;min-width:0;display:flex;flex-direction:column;gap:2px"><b>{{d.name}}</b><small style="color:var(--mut);font-size:11px">{{d.role}}</small></span><button onClick="{{d.get}}" style="padding:8px 18px;border:0;border-radius:99px;background:var(--ac);color:var(--on)">{{d.label}}</button><a href="{{d.url}}" target="_blank" rel="noopener" style="color:var(--hd)">{{siteT}} ↗</a></div></template></div></template>
<template data-if="{{s1}}"><div class="bc bench-stage {{benchFx}}"><b style="display:block;font-size:16px;padding-bottom:6px">{{timeT}}</b><template data-for="{{how}}" data-as="h"><div style="display:flex;gap:14px;align-items:center;padding-top:12px;line-height:1.5"><b class="bn" style="border-color:var(--ac);color:var(--hd)">{{h.n}}</b><span>{{h.t}}</span></div></template></div></template>
<template data-if="{{s2}}"><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:16px" class="bc bench-stage {{benchFx}}"><template data-for="{{ask}}" data-as="q"><label style="display:flex;flex-direction:column;gap:4px">{{q.name}}<input inputmode="decimal" value="{{q.v}}" onChange="{{q.set}}" class="bf"></label></template></div></template>
<template data-if="{{s3}}"><div class="bench-stage {{benchFx}}" style="display:flex;flex-direction:column;gap:8px"><b style="font-size:15px">{{who}}</b>
<div style="display:flex;gap:8px"><template data-for="{{sum}}" data-as="m"><div style="background:var(--card);border:1px solid var(--line);border-radius:18px;padding:16px;flex:1;display:flex;flex-direction:column;align-items:center;gap:6px"><span aria-hidden="true" style="flex:none;width:28px;height:28px;border-radius:50%;background:{{m.c}};color:#fff;font-weight:800;text-align:center;line-height:28px">{{m.i}}</span><b style="font-size:28px">{{m.n}}</b><span style="color:var(--mut)">{{m.name}}</span></div></template></div>
<template data-for="{{res}}" data-as="r"><div style="background:var(--card);border:1px solid var(--line);border-left:4px solid {{r.c}};border-radius:14px;padding:14px 16px;display:flex;gap:14px;align-items:flex-start"><span role="img" aria-label="{{r.tag}}" style="flex:none;width:28px;height:28px;border-radius:50%;background:{{r.c}};color:#fff;font-weight:800;text-align:center;line-height:28px">{{r.i}}</span><div style="line-height:1.5"><b style="display:block;font-size:14px">{{r.h}}</b><div>{{r.t}}</div><template data-for="{{r.tips}}" data-as="p"><div style="color:var(--mut)">→ {{p}}</div></template></div></div></template></div></template>
<div style="display:flex;justify-content:space-between;align-items:center;gap:8px"><template data-if="{{showPrev}}"><button onClick="{{prev}}" style="height:40px;padding:0 24px;border-radius:99px;border:1px solid var(--line)">{{prevT}}</button></template><span style="color:var(--warn);font-size:12px;flex:1">{{bmsg}}</span><button onClick="{{next}}" style="height:40px;padding:0 28px;border:0;border-radius:99px;background:var(--ac);color:var(--on);font-weight:600">{{nextT}}</button></div>
</div></div></template>
<template data-if="{{isCare}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:12px;padding:0 6px 16px;animation:{{anim}}">
<div style="flex:none"><h1 style="margin:0;font-size:24px">{{cTitle}}</h1><div style="color:var(--mut)">{{cSub}}</div></div>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px"><template data-for="{{cStats}}" data-as="t"><div style="background:var(--card);border:1px solid var(--line);border-radius:18px;padding:12px 14px"><span style="color:var(--mut)">{{t.k}}</span><b style="display:block;font-size:20px">{{t.v}}</b></div></template></div>
<div style="flex:none;height:8px;border-radius:9px;background:var(--line);overflow:hidden"><div style="height:100%;width:{{cUsed}};background:var(--ac)"></div></div>
<div style="flex:none;display:flex;align-items:center;gap:8px;flex-wrap:wrap"><b style="flex:1;font-size:16px">{{cCleanT}}</b><button onClick="{{cScan}}" style="height:34px;padding:0 16px;border:1px solid var(--line)">{{cScanT}}</button><button onClick="{{cGo}}" style="height:34px;padding:0 20px;background:var(--ac);color:var(--on);font-weight:600">{{cGoT}}</button></div>
<template data-for="{{cClean}}" data-as="c"><label style="flex:none;display:flex;align-items:center;gap:14px;padding:12px 16px;border-radius:16px;background:var(--card);border:1px solid {{c.bd}};cursor:pointer"><input type="checkbox" checked="{{c.on}}" onChange="{{c.toggle}}"><span style="flex:1"><span style="display:flex;align-items:center;gap:8px;flex-wrap:wrap"><b>{{c.name}}</b><template data-if="{{c.badge}}"><small style="padding:2px 7px;border-radius:8px;border:1px solid var(--warn);color:var(--warn);font-size:10px">{{c.badge}}</small></template></span><span style="color:var(--mut);font-size:12px">{{c.desc}}</span></span><b style="color:var(--hd);white-space:nowrap">{{c.size}}</b></label></template>
<b style="flex:none;font-size:16px;margin-top:6px">{{cToolT}}</b>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:10px"><template data-for="{{cTools}}" data-as="c"><div style="display:flex;flex-direction:column;gap:8px;padding:14px;border-radius:16px;background:var(--card);border:1px solid var(--line)"><b>{{c.name}}</b><span style="flex:1;color:var(--mut);font-size:12px">{{c.desc}}</span><button onClick="{{c.run}}" style="align-self:flex-start;padding:6px 16px;border:1px solid var(--ac)">{{cRunT}}</button></div></template></div>
</div></template>
<template data-if="{{isGuide}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:12px;padding:0 6px 16px;animation:{{anim}}">
<div style="flex:none;display:flex;align-items:center;gap:8px;flex-wrap:wrap"><div style="flex:1;min-width:180px"><h1 style="margin:0;font-size:24px">{{gName}}</h1><div style="color:var(--mut)">{{gSub}}</div></div><template data-for="{{gchips}}" data-as="c"><button class="chip" onClick="{{c.pick}}" style="background:{{c.bg}};color:{{c.fg}}">{{c.name}}</button></template></div>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:12px;padding:4px"><template data-for="{{vids}}" data-as="v"><button class="vid" onClick="{{v.pick}}" style="display:flex;flex-direction:column;text-align:left;padding:0;overflow:hidden;border-radius:18px;border:1px solid var(--line);background:var(--card)"><span style="display:block;width:100%;position:relative;aspect-ratio:16/9;background:{{v.hue}}"><img src="{{v.img}}" alt="" style="display:block;width:100%;height:100%;object-fit:cover"><span class="play" aria-hidden="true">▶</span></span><span style="display:flex;flex-direction:column;gap:6px;padding:10px 12px 12px;flex:1"><b style="font-size:13.5px;line-height:1.35;flex:1">{{v.name}}</b><span style="display:flex;justify-content:space-between;gap:8px;font-size:11px"><span style="color:var(--mut)">{{v.ch}}</span></span></span></button></template></div>
</div></template>
</main>
<template data-if="{{modal}}"><div style="position:absolute;inset:0;z-index:20;background:rgba(0,0,0,.6);display:flex;align-items:center;justify-content:center;animation:f0 .25s ease">
<div role="dialog" aria-label="{{mT}}" style="width:560px;background:var(--solid);border:1px solid var(--line);border-radius:24px;padding:22px;display:flex;flex-direction:column;gap:12px;box-shadow:0 24px 60px rgba(0,0,0,.5);animation:f1 .3s ease">
<h2 style="margin:0;font-size:20px">{{mT}}</h2>
<div style="display:flex;gap:10px"><div style="flex:1;min-width:0;background:var(--card);border-radius:14px;padding:10px;overflow:auto;max-height:230px;line-height:1.7"><b style="color:var(--hd)">{{addT}}</b><template data-for="{{adds}}" data-as="x"><div>{{x.t}}</div></template></div><div style="flex:1;min-width:0;background:var(--card);border-radius:14px;padding:10px;overflow:auto;max-height:230px;line-height:1.7"><b style="color:var(--mut)">{{delT}}</b><template data-for="{{dels}}" data-as="x"><div>{{x.t}}</div></template></div></div>
<template data-if="{{warn}}"><div style="border:1px solid var(--warn);border-radius:14px;padding:10px;line-height:1.45;max-height:100px;overflow:auto"><b style="color:var(--warn)">⚠ {{warnT}}</b><div>{{warnList}}</div><div style="color:var(--mut)">{{warnD}}</div></div></template>
<div style="display:flex;justify-content:flex-end;gap:8px"><button onClick="{{close}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{no}}</button><button onClick="{{confirm}}" style="height:36px;padding:0 24px;background:var(--ac);color:var(--on);font-weight:600">{{ok}}</button></div>
</div></div></template>
<template data-if="{{vOpen}}"><div style="position:fixed;inset:0;z-index:45;background:rgba(0,0,0,.7);display:flex;align-items:center;justify-content:center;padding:16px;box-sizing:border-box"><div role="dialog" aria-label="{{vName}}" style="width:700px;max-width:100%;max-height:100%;overflow:auto;background:var(--solid);border:1px solid var(--ac);border-radius:24px;animation:f0 .3s ease"><a href="{{vUrl}}" target="_blank" rel="noopener" style="display:block;position:relative"><img src="{{vImg}}" alt="" style="display:block;width:100%;aspect-ratio:16/9;object-fit:cover"><span style="position:absolute;inset:0;display:flex;align-items:center;justify-content:center;font-size:54px;color:#fff;text-shadow:0 2px 12px #000">▶</span></a><div style="padding:16px 22px;line-height:1.6"><h2 style="margin:0;font-size:20px">{{vName}}</h2><div style="color:var(--mut)">{{vCh}}</div><p style="margin:14px 0;padding:12px 16px;border-radius:16px;background:var(--card);border-left:4px solid var(--ac);font-size:15px">{{vIntro}}</p><template data-if="{{vHas}}"><b style="color:var(--hd)">Videoda neler var?</b><template data-for="{{vParts}}" data-as="q"><div style="display:flex;gap:12px;margin-top:10px;padding:10px 12px;border-radius:14px;background:var(--card)"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:var(--ac);color:var(--on);font-weight:800;display:flex;align-items:center;justify-content:center">{{q.n}}</span><div><b style="display:block">{{q.h}}</b><span style="color:var(--mut)">{{q.t}}</span></div></div></template></template><template data-if="{{vHasNote}}"><div style="margin-top:12px;padding:10px 14px;border-radius:14px;border:1px solid #e8890c">⚠ {{vNote}}</div></template><p style="margin:12px 0 0;word-break:break-all"><a href="{{vUrl}}" target="_blank" rel="noopener" style="color:var(--hd)">{{vUrl}}</a></p><div style="display:flex;justify-content:flex-end;gap:8px;margin-top:14px"><button onClick="{{vClose}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{vShut}}</button><a href="{{vUrl}}" target="_blank" rel="noopener" style="padding:8px 20px;border-radius:99px;background:var(--ac);color:var(--on);text-decoration:none">▶ {{vT}}</a></div></div></div></div></template><template data-if="{{dlg}}"><div style="position:absolute;inset:0;z-index:50;background:rgba(0,0,0,.6);display:flex;align-items:center;justify-content:center"><div role="dialog" aria-label="{{dT}}" style="width:460px;background:var(--solid);border:1px solid var(--line);border-radius:24px;padding:22px;animation:f0 .25s ease"><h2 style="margin:0 0 10px;font-size:19px">{{dT}}</h2><div style="white-space:pre-line;max-height:300px;overflow:auto;line-height:1.5">{{dX}}</div><div style="display:flex;justify-content:flex-end;gap:8px;margin-top:14px"><button onClick="{{dClose}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{dNo}}</button><template data-if="{{dAsk}}"><button onClick="{{dRun}}" style="height:36px;padding:0 22px;background:var(--ac);color:var(--on)">{{dYes}}</button></template></div></div></div></template></div></template>
<script>
class DCLogic { setState(o){ this.state={...this.state,...o}; schedule(); } }
let app, queued=false; const tpl=document.getElementById('tpl');
function schedule(){ if(!queued){ queued=true; queueMicrotask(draw); } }
const get=(s,p)=>p.trim().split('.').reduce((o,k)=>o==null?o:o[k],s);
const fill=(t,s)=>{ const one=t.match(/^\{\{([^}]*)\}\}$/); return one?get(s,one[1]):t.replace(/\{\{([^}]*)\}\}/g,(_,p)=>get(s,p)??''); };
function build(n,s,out){
  if(n.nodeType===3){ out.push({text:String(fill(n.nodeValue,s)??'')}); return; }
  if(n.nodeType!==1) return;
  if(n.localName==='template'){
    const kids=[...n.content.childNodes];
    if(n.dataset.for){ (get(s,n.dataset.for.slice(2,-2))||[]).forEach(x=>kids.forEach(k=>build(k,{...s,[n.dataset.as]:x},out))); }
    else if(fill(n.dataset.if,s)) kids.forEach(k=>build(k,s,out));
    return;
  }
  const v={tag:n.localName,ns:n.namespaceURI,attrs:{},ev:{},kids:[]};
  for(const a of n.attributes){ const val=fill(a.value,s);
    if(a.name.startsWith('on')) v.ev[a.name.slice(2)]=val;
    else if(a.name==='value'||a.name==='checked') v[a.name]=val;
    else if(val!=null && val!==false) v.attrs[a.name]=String(val); }
  n.childNodes.forEach(k=>build(k,s,v.kids)); out.push(v);
}
function make(v){ if(v.text!==undefined) return document.createTextNode(v.text); return document.createElementNS(v.ns,v.tag); }
function patch(parent,list){
  list.forEach((v,i)=>{ let el=parent.childNodes[i];
    const same=el && (v.text!==undefined ? el.nodeType===3 : el.localName===v.tag);
    if(!same){ const fresh=make(v); el?parent.replaceChild(fresh,el):parent.appendChild(fresh); el=fresh; }
    if(v.text!==undefined){ if(el.nodeValue!==v.text) el.nodeValue=v.text; return; }
    const prev=el._a||{}; el._a=v.attrs;
    for(const k in prev) if(!(k in v.attrs)) el.removeAttribute(k);
    for(const k in v.attrs) if(prev[k]!==v.attrs[k]){ el.setAttribute(k,v.attrs[k]); if(k==='src'){ el.style.visibility=''; el._tried=0; el.removeAttribute('data-ok'); } }
    el._h=v.ev; el._on=el._on||{};
    for(const e in v.ev){ const type=e==='change'&&el.localName==='input'&&el.type!=='checkbox'?'input':e;
      if(!el._on[type]){ el._on[type]=1; el.addEventListener(type,x=>el._h[e]&&el._h[e](x)); } }
    if(el.localName!=='textarea') patch(el,v.kids);
    if(v.value!==undefined && el.value!==String(v.value??'')) el.value=v.value??'';
    if(v.checked!==undefined) el.checked=!!v.checked;
  });
  while(parent.childNodes.length>list.length) parent.lastChild.remove();
}
function draw(){ queued=false; const vals=app.renderVals(), out=[]; tpl.content.childNodes.forEach(n=>build(n,vals,out)); patch(document.getElementById('root'),out); }
document.addEventListener('error',e=>{ const el=e.target; if(el.tagName!=='IMG') return;
  const alts=(el.getAttribute('data-alt')||'').split('|').filter(Boolean); const i=el._tried||0; if(i<alts.length){ el._tried=i+1; el.src=alts[i]; } else el.style.visibility='hidden'; },true);
document.addEventListener('load',e=>{ const el=e.target; if(el.tagName==='IMG'){ el.style.visibility=''; el.setAttribute('data-ok',''); } },true);


// TR|EN|RU|açıklama|ön ayar (m=minimal s=standart g=oyuncu a=dikkatli)
const G = [
['Gizlilik|Privacy|Приватность',['Reklam kimliğini kapat|Disable ad ID|Откл. рекламный ID|Uygulamaların seni reklam için tanımasını sağlayan kimliği kapatır. Reklam sayısı aynı kalır ama sana özel olmaz.~Disables your ad ID; ads stay but aren’t personal.~Отключает рекламный ID: реклама не персональная.|m','Telemetriyi azalt|Reduce telemetry|Меньше телеметрии|Microsoft’a gönderilen kullanım ve hata verilerini en aza indirir.~Minimises usage and error data sent to Microsoft.~Минимум данных об использовании для Microsoft.|m','Etkinlik geçmişi kapalı|No activity history|Без журнала действий|Açtığın dosya, site ve uygulamaların kaydını tutmayı durdurur.~Stops recording the files, sites and apps you open.~Не записывает открытые файлы, сайты и программы.|s','Konumu kapat|Disable location|Откл. геолокацию|Konum bilgisini kapatır. Harita, hava durumu ve cihaz bulma çalışmayabilir.~Turns off location; maps and weather may not work.~Отключает геолокацию; карты и погода могут не работать.|a','Başlat önerilerini gizle|Hide suggestions|Скрыть советы|Başlat menüsünde çıkan uygulama tavsiyelerini ve tanıtımları gizler.~Hides app suggestions in the Start menu.~Скрывает советы приложений в меню «Пуск».|m','Tüketici özelliklerini kapat|No consumer features|Без рекламных функций|Windows’un sen istemeden oyun ve uygulama yüklemesini engeller.~Stops Windows installing apps you didn’t ask for.~Windows не устанавливает приложения без спроса.|s','Store arama önerileri|No Store suggestions|Без советов Store|Aramada bilgisayarında olmayan Store uygulamalarının önerilmesini durdurur.~No Store app suggestions in search.~Без предложений из Store в поиске.|s','Windows AI kapalı|Disable Windows AI|Откл. ИИ Windows|Recall gibi yapay zekâ özelliklerini kapatır.~Turns off AI features such as Recall.~Отключает функции ИИ, например Recall.|a','Telemetri görevlerini kapat|No telemetry tasks|Откл. задачи телеметрии|Arka planda belirli saatlerde veri toplayan görevleri devre dışı bırakır.~Disables scheduled data collection tasks.~Отключает плановые задачи сбора данных.|s','İpucu ve reklamları kapat|No tips and ads|Без советов и рекламы|Kilit ekranı, bildirim ve Ayarlar’daki ipuçlarını ve reklamları gizler.~Hides tips and ads on lock screen and Settings.~Убирает советы и рекламу на экране блокировки и в параметрах.|m','Cihazımı bul kapalı|No Find My Device|Откл. поиск устройства|Kayıp cihazını haritada bulma özelliğini kapatır. Çalınırsa yerini göremezsin.~You can’t locate a lost or stolen device.~Потерянное устройство нельзя будет найти.|a','Ayar eşitlemeyi kapat|No settings sync|Без синхронизации|Tema ve tercihlerin diğer bilgisayarlarına aktarılmaz.~Preferences aren’t synced to your other PCs.~Настройки не переносятся на другие ПК.|a','Geri bildirim isteklerini kapat|No feedback prompts|Без запросов отзывов|Windows’un arada çıkan “bizi değerlendirin” sorularını durdurur.~Stops “rate us” prompts.~Отключает запросы отзывов.|s','Uygulama takibini kapat|No app tracking|Без слежки за запуском|Başlat menüsünün hangi uygulamayı ne sıklıkta açtığını izlemesini kapatır.~Stops tracking which apps you launch.~Не отслеживает запуск приложений.|s','Yazma verisi toplamayı kapat|No typing data|Без сбора ввода|Yazdıklarından ve el yazından kişisel sözlük oluşturulmasını durdurur.~No personal dictionary from your typing.~Не создаёт словарь из вашего ввода.|s','Pano eşitlemeyi kapat|No clipboard sync|Без синхр. буфера|Kopyaladığın metinler diğer cihazlarına ve buluta gönderilmez.~Copied text isn’t sent to other devices.~Буфер обмена не отправляется в облако.|s']],
['Performans|Performance|Скорость',['Saydamlığı kapat|No transparency|Без прозрачности|Pencerelerdeki yarı saydam görünümü kapatır. Zayıf ekran kartlarında biraz rahatlatır.~Turns off see-through window effects.~Отключает полупрозрачность окон.|s','Animasyonları kapat|No animations|Без анимации|Pencere açılıp kapanma efektlerini kapatır. Geçişler anında olur.~Windows open and close instantly.~Окна открываются мгновенно.|s','Arka plan uygulamaları|Limit background apps|Фоновые приложения|Uygulamaların kapalıyken çalışmasını kısıtlar. Bildirimler gecikebilir.~Limits apps running when closed; notifications may lag.~Ограничивает фоновые приложения; уведомления могут запаздывать.|a','Hazırda bekletmeyi kapat|No hibernation|Без гибернации|Hazırda bekletme dosyasını silerek disk alanı açar. Bu mod artık kullanılamaz.~Frees disk space; hibernation becomes unavailable.~Освобождает место; гибернация станет недоступна.|a','Servisleri elle başlat|Services to manual|Службы вручную|Bazı servisler açılışta değil, yalnızca ihtiyaç olunca başlar.~Some services start only when needed.~Часть служб запускается только при необходимости.|a','Görsel efektler: performans|Best performance visuals|Эффекты: скорость|Gölge ve efektleri azaltır. Görünüm sadeleşir.~Fewer shadows and effects, plainer look.~Меньше теней и эффектов.|g','Başlangıç programları|Startup apps|Автозагрузка|Bilgisayarla birlikte açılan programları gösterir; gereksizleri kapatabilirsin.~Shows startup programs so you can trim them.~Показывает автозагрузку, чтобы убрать лишнее.|','Bellek sıkıştırma kapalı|No memory compression|Без сжатия памяти|RAM sıkıştırmayı kapatır. RAM’in azsa bilgisayar yavaşlayabilir.~May slow the PC if you have little RAM.~При малом объёме ОЗУ ПК может замедлиться.|a','Hızlı başlatmayı kapat|No fast startup|Без быстрого запуска|Bilgisayar tamamen kapanır. Sürücü sorunlarını önleyebilir, açılış uzayabilir.~Full shutdown; boot may take longer.~Полное выключение; запуск может быть дольше.|','Uykuda ağı kapat|No standby network|Без сети во сне|Uykudayken internet bağlantısını keserek pil tüketimini azaltır.~Saves battery by disconnecting during sleep.~Экономит батарею, отключая сеть во сне.|a','Menü gecikmesini azalt|Faster menus|Быстрые меню|Alt menülerin açılmadan önceki bekleme süresini kısaltır.~Submenus open sooner.~Подменю открываются быстрее.|g','Güç kısıtlamasını kapat|No power throttling|Без троттлинга|Windows’un arka plan işlemlerini yavaşlatmasını engeller. Pil daha çabuk biter.~No background slowdown; battery drains faster.~Без замедления фона; батарея садится быстрее.|g','SysMain’i kapat|Disable SysMain|Откл. SysMain|Sık kullanılan programları önceden yükleyen servisi kapatır. Etkisi sisteme göre değişir.~Stops program preloading; effect varies.~Отключает предзагрузку программ; эффект разный.|a','Arama dizinini kapat|No search indexing|Без индексации|Dosya dizini oluşturmayı durdurur. Arka plan disk kullanımı azalır, arama yavaşlar.~Less disk activity, but slower file search.~Меньше нагрузки на диск, но поиск медленнее.|a','Edge arka planda çalışmasın|No Edge background|Edge без фона|Edge’i kapattığında arka planda çalışmaya devam etmesini engeller.~Edge won’t keep running after you close it.~Edge не работает после закрытия.|s']],
['Oyun|Gaming|Игры',['Oyun modunu aç|Enable Game Mode|Игровой режим|Oyun sırasında güncelleme gibi arka plan işlerini sınırlar.~Limits background work while gaming.~Ограничивает фоновые задачи во время игры.|g','Arka plan kaydı kapalı|No game recording|Без фоновой записи|Oyunlarını arka planda sürekli kaydetmeyi durdurur.~Stops constant recording of your games.~Отключает постоянную запись игр.|g','Fare ivmesini kapat|No mouse accel|Без ускорения мыши|Fareyi hızlı oynattığında imlecin fazladan hızlanmasını kapatır. Nişan almak tutarlı olur.~Pointer no longer speeds up with fast movement.~Курсор не ускоряется при резких движениях.|g','GPU zamanlaması|GPU scheduling|Планирование GPU|Ekran kartının kendi işlerini kendisinin sıralamasını açar. Destekleyen donanım gerekir.~GPU schedules its own work; needs support.~Видеокарта сама планирует задачи; нужна поддержка.|g','Yapışkan tuşları kapat|No sticky keys|Без залипания клавиш|Shift’e art arda basınca çıkan uyarı penceresini kapatır.~No pop-up when pressing Shift repeatedly.~Без окна при частом нажатии Shift.|g','Game Bar kapalı|Disable Game Bar|Откл. Game Bar|Win+G ile açılan oyun panelini kapatır.~Turns off the Win+G game panel.~Отключает игровую панель Win+G.|g','Pencereli oyun iyileştirme|Windowed game boost|Оконный режим игр|Pencere modundaki oyunlarda görüntü gecikmesini azaltabilir.~May lower delay in windowed games.~Может снизить задержку в оконных играх.|g','MPO kapalı|Disable MPO|Откл. MPO|Ekranda titreme veya siyah ekran yaşıyorsan yardımcı olabilir.~May help with flicker or black screens.~Может помочь при мерцании или чёрном экране.|a','Zamanlayıcı çözünürlüğü|Timer resolution|Разрешение таймера|Sistem zamanlayıcısını hızlandırır. Güç tüketimi artar, kazancı belirsizdir.~Higher power use, uncertain gain.~Больше расход энергии, польза не гарантирована.|a','USB güç tasarrufunu kapat|No USB suspend|Без сна USB|USB aygıtların güç tasarrufuna geçip kopmasını önler.~Stops USB devices dropping to save power.~USB-устройства не отключаются ради экономии.|g','Tam ekran iyileştirmesi kapalı|No fullscreen optim.|Без оптим. экрана|Tam ekran oyunlarda Windows iyileştirmesini kapatır. Yalnızca sorun varsa dene.~Try only if a full-screen game has issues.~Пробуйте только при проблемах в игре.|a']],
['Temizlik|Cleanup|Очистка',['Geçici dosyaları sil|Delete temp files|Удалить temp-файлы|Programların bıraktığı geçici dosyaları siler. Silinenler geri gelmez.~Deletes temporary files for good.~Безвозвратно удаляет временные файлы.|m','Disk temizleme|Disk cleanup|Очистка диска|Windows’un disk temizleme aracını çalıştırarak gereksiz dosyaları siler.~Runs Windows Disk Cleanup.~Запускает очистку диска Windows.|s','Geri dönüşümü boşalt|Empty recycle bin|Очистить корзину|Geri dönüşüm kutusundaki her şeyi kalıcı olarak siler.~Permanently empties the recycle bin.~Навсегда очищает корзину.|','Güncelleme artıkları|Update leftovers|Остатки обновлений|İndirilmiş eski güncelleme dosyalarını temizler.~Removes old downloaded updates.~Удаляет старые файлы обновлений.|s','DNS önbelleğini temizle|Flush DNS|Сброс DNS|Kayıtlı site adreslerini sıfırlar. Siteler açılmıyorsa yardımcı olur.~Resets cached addresses if sites won’t open.~Сбрасывает кэш адресов, если сайты не открываются.|s','Depolama Algısı|Storage Sense|Контроль памяти|Windows’un gereksiz dosyaları kendiliğinden silme özelliğini ayarlar.~Configures automatic file cleanup.~Настраивает автоочистку файлов.|','Ayrılmış depolamayı kapat|No reserved storage|Без резерва диска|Güncellemeler için ayrılan birkaç GB alanı geri alır.~Reclaims several GB kept for updates.~Возвращает несколько ГБ, занятых под обновления.|a','Bileşen deposu temizliği|Component cleanup|Очистка компонентов|Artık kullanılmayan eski sistem bileşenlerini siler.~Removes unused old system components.~Удаляет старые компоненты системы.|a','SSD TRIM çalıştır|Run SSD TRIM|TRIM для SSD|SSD’ye boş alanları bildirir ve performansını korur.~Tells the SSD which space is free.~Сообщает SSD о свободном месте.|s']],
['Ağ|Network|Сеть',['Cloudflare DNS|Cloudflare DNS|DNS Cloudflare|Site adreslerini çözen sunucuyu Cloudflare (1.1.1.1) yapar.~Uses Cloudflare DNS (1.1.1.1).~Использует DNS Cloudflare (1.1.1.1).|a','Google DNS|Google DNS|DNS Google|Site adreslerini çözen sunucuyu Google (8.8.8.8) yapar.~Uses Google DNS (8.8.8.8).~Использует DNS Google (8.8.8.8).|','IPv4 öncelikli|Prefer IPv4|Приоритет IPv4|IPv6 açık kalır ama bağlantıda önce IPv4 kullanılır.~IPv6 stays on but IPv4 goes first.~IPv6 включён, но IPv4 в приоритете.|a','Teredo’yu kapat|Disable Teredo|Откл. Teredo|Eski bir IPv6 tünelini kapatır. Bazı Xbox bağlantıları etkilenebilir.~Closes an old tunnel; may affect Xbox.~Отключает старый туннель; может влиять на Xbox.|a','Güncelleme paylaşımı kapalı|No P2P updates|Без P2P-обновлений|İndirdiğin güncellemelerin başka bilgisayarlara paylaşılmasını durdurur.~Doesn’t share updates with other PCs.~Не раздаёт обновления другим ПК.|s','Ağ kartı güç tasarrufu|No NIC power saving|Без энергосбер. сети|Ağ kartının güç tasarrufu için uykuya geçmesini önler.~Network card won’t sleep to save power.~Сетевая карта не засыпает.|a']],
['Görünüm|Appearance|Вид',['Dosya uzantıları|Show extensions|Расширения файлов|Dosya adlarının sonundaki .exe, .txt gibi uzantıları gösterir.~Shows endings such as .exe and .txt.~Показывает .exe, .txt и другие расширения.|m','Gizli dosyalar|Show hidden files|Скрытые файлы|Normalde saklanan dosya ve klasörleri görünür yapar.~Makes hidden files visible.~Показывает скрытые файлы.|s','Klasik sağ tık|Classic right-click|Старое меню|Sağ tıkta “Daha fazla seçenek” demeden tüm menüyü gösterir.~Full right-click menu at once.~Сразу полное контекстное меню.|s','Görev çubuğu solda|Taskbar left|Панель слева|Başlat ve uygulama simgelerini görev çubuğunun soluna alır.~Moves taskbar icons to the left.~Значки панели задач слева.|','Araçları kaldır|Remove widgets|Убрать виджеты|Görev çubuğundaki hava durumu ve haber panelini kaldırır.~Removes the weather and news panel.~Убирает панель погоды и новостей.|s','Siyah Windows teması|Windows dark mode|Тёмная тема Windows|Windows ve uyumlu uygulamaları koyu renge alır.~Dark colours for Windows and apps.~Тёмные цвета Windows и приложений.|','Sağ tıkla görevi sonlandır|End task on right-click|Завершить задачу|Donan programı görev çubuğundan sağ tıkla kapatmanı sağlar.~Close a frozen app from the taskbar.~Закрытие зависшей программы с панели задач.|s','Kilit ekranını kapat|No lock screen|Без экрана блокировки|Açılışta resimli kilit ekranını atlar.~Skips the picture lock screen.~Пропускает экран блокировки.|','Açılışta Num Lock|Num Lock on boot|Num Lock при старте|Bilgisayar açıldığında sayı tuşları etkin olur.~Number pad is on at startup.~Цифровая клавиатура включена при старте.|']],
['Sadeleştirme|Debloat|Лишнее',['OneDrive’ı kaldır|Remove OneDrive|Удалить OneDrive|OneDrive’ı kaldırır. Önce dosyalarının bilgisayarda olduğundan emin ol.~Check your files are on this PC first.~Сначала убедитесь, что файлы есть на ПК.|','Copilot’u kaldır|Remove Copilot|Удалить Copilot|Windows’un yapay zekâ yardımcısını kaldırır.~Removes the Windows AI assistant.~Удаляет ИИ-помощника Windows.|a','Bing aramasını kapat|No Bing search|Без Bing в поиске|Başlat’ta arama yaparken internet sonuçlarını göstermez.~No web results in Start search.~Без интернет-результатов в поиске.|m','Xbox uygulamaları|Remove Xbox apps|Удалить Xbox|Xbox uygulamalarını kaldırır. Game Pass kullanıyorsan seçme.~Skip if you use Game Pass.~Не выбирайте, если есть Game Pass.|a','Edge’i hafiflet|Debloat Edge|Упростить Edge|Edge’deki alışveriş, öneri ve tanıtım özelliklerini kapatır.~Turns off shopping and promo features.~Отключает покупки и рекламные функции.|a','Hazır uygulamaları kaldır|Remove bloatware|Удалить лишние приложения|Windows’la gelen ve seçtiğin hazır uygulamaları siler.~Removes preinstalled apps you pick.~Удаляет выбранные встроенные приложения.|a','Edge’i kaldır|Remove Edge|Удалить Edge|Edge tarayıcısını kaldırır. Bazı uygulamalar etkilenebilir.~Some apps may be affected.~Некоторые приложения могут пострадать.|','Brave’i hafiflet|Debloat Brave|Облегчить Brave|Brave’deki ödül, cüzdan gibi ek özellikleri kapatır.~Turns off rewards, wallet and extras.~Отключает награды, кошелёк и прочее.|','Edge yapay zekâsı kapalı|No Edge AI|Без ИИ в Edge|Edge’deki yapay zekâ düğmesi ve özelliklerini kapatır.~Turns off Edge AI features.~Отключает функции ИИ в Edge.|s','Paint ve Not Defteri AI|No Paint/Notepad AI|Без ИИ в Paint|Paint ve Not Defteri’ndeki yapay zekâ araçlarını kapatır.~Turns off AI tools in Paint and Notepad.~Отключает ИИ в Paint и Блокноте.|','Sürücü yazılımı kurulmasın|No companion apps|Без приложений устройств|Aygıt taktığında üreticinin ek programının kendiliğinden kurulmasını engeller.~No extra maker apps when you plug in devices.~Программы производителей не ставятся сами.|s']],
['Güvenlik|Security|Защита',['SmartScreen açık|Keep SmartScreen|SmartScreen вкл.|Zararlı dosya ve sitelere karşı uyaran korumayı açık tutar.~Keeps warnings for harmful files and sites.~Сохраняет защиту от вредных файлов и сайтов.|s','Otomatik oynatma kapalı|No AutoPlay|Без автозапуска|USB veya disk takıldığında içeriğin kendiliğinden çalışmasını engeller.~Drives don’t auto-run when connected.~Диски не запускаются автоматически.|s','Uzak Masaüstü kapalı|No Remote Desktop|Без удал. доступа|Başkasının bu bilgisayara uzaktan bağlanmasını kapatır.~Blocks remote connections to this PC.~Запрещает удалённое подключение.|a','Sistem dosyası onarımı|Repair system files|Восстановить файлы|Bozuk Windows dosyalarını SFC ve DISM ile tarayıp onarır. Uzun sürebilir.~Scans and repairs files; can take long.~Проверяет и чинит файлы; это долго.|']],
['Güncelleme|Updates|Обновления',['Özellik güncellemesi ertele|Delay features|Отложить версии|Yeni Windows sürümlerinin hemen kurulmasını erteler.~Delays new Windows versions.~Откладывает новые версии Windows.|a','Sürücü güncellemesi kapalı|No driver updates|Без драйверов|Windows Update sürücü yüklemez. Sürücüleri kendin güncellemelisin.~You must update drivers yourself.~Драйверы придётся обновлять самому.|a','Otomatik yeniden başlatma|No auto restart|Без авторестарта|Sen oturumdayken güncelleme için yeniden başlatmayı engeller.~No restart while you’re signed in.~Без перезагрузки во время работы.|s','Güncellemeleri duraklat|Pause updates|Пауза обновлений|Güncellemeleri geçici olarak durdurur. Güvenlik yamaları da gecikir.~Security patches are delayed too.~Патчи безопасности тоже задержатся.|']]
];
const U = {
tr:['Tümü','Ara','Önerilen Ön Ayarlar',['Minimal','Standart','Gelişmiş'],'Beyaz tema','Siyah tema','Uygula','Geri al',' ayar seçili'],
en:['All','Search','Recommended presets',['Minimal','Standard','Advanced'],'Light','Dark','Apply','Undo',' selected'],
ru:['Все','Поиск','Рекомендуемые наборы',['Минимум','Стандарт','Продвинутый'],'Светлая','Тёмная','Применить','Отменить',' выбрано']
};
// Rehber eklemek için: [başlık, metin]
const R = {
tr:[['Geri yükleme noktasına nasıl dönülür?','Win+R tuşlarına bas, rstrui yaz ve Enter’a bas. Listeden Lighter’ın oluşturduğu noktayı seçip adımları izle.'],['Ayarları güvenle uygulama','Geri yükleme noktasını açık bırak, birkaç ayarı birden uygulayıp bilgisayarı yeniden başlat ve her şeyin çalıştığını kontrol et.'],['Başlangıç programlarını azaltma','Ctrl+Shift+Esc ile Görev Yöneticisi’ni aç, Başlangıç uygulamaları bölümünden gerekmeyenleri devre dışı bırak.']],
en:[['How to roll back to a restore point','Press Win+R, type rstrui and press Enter. Pick the point Lighter created and follow the steps.'],['Applying settings safely','Keep the restore point on, apply a few settings at a time, restart and check that everything works.'],['Trimming startup apps','Open Task Manager with Ctrl+Shift+Esc and disable what you don’t need under Startup apps.']],
ru:[['Как вернуться к точке восстановления','Нажмите Win+R, введите rstrui и нажмите Enter. Выберите точку, созданную Lighter, и следуйте шагам.'],['Как безопасно применять настройки','Не отключайте точку восстановления, применяйте по несколько настроек, перезагружайтесь и проверяйте работу.'],['Как сократить автозагрузку','Откройте диспетчер задач (Ctrl+Shift+Esc) и отключите лишнее в разделе «Автозагрузка».']]
};
const APPS = [["Tarayıcılar|Browsers|Браузеры",[["Brave","Web tarayıcısı/Web browser/Веб-браузер"],["Edge","Web tarayıcısı/Web browser/Веб-браузер"],["Zen Browser","Web tarayıcısı/Web browser/Веб-браузер"],["Vivaldi","Web tarayıcısı/Web browser/Веб-браузер"],["Firefox","Web tarayıcısı/Web browser/Веб-браузер"],["Helium","Web tarayıcısı/Web browser/Веб-браузер"],["LibreWolf","Web tarayıcısı/Web browser/Веб-браузер"]]],["Oyun|Gaming|Игры",[["Steam","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Epic Games Launcher","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Battle.net","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["EA App","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Ubisoft Connect","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["CurseForge","Mod yöneticisi/Mod manager/Менеджер модов"],["Modrinth","Mod yöneticisi/Mod manager/Менеджер модов"]]],["Donanım Araçları|Hardware tools|Железо",[["HWiNFO","Donanım bilgisi ve sensörler/Hardware info and sensors/Сведения и датчики"],["HWMonitor","Sıcaklık ve voltaj izler/Temperatures and voltages/Температуры и напряжения"],["CPU-Z","İşlemci bilgisi/Processor details/Сведения о процессоре"],["GPU-Z","Ekran kartı bilgisi/Graphics card details/Сведения о видеокарте"],["CrystalDiskMark","Disk hız testi/Disk speed test/Тест скорости диска"],["CrystalDiskInfo","Disk sağlığı/Disk health/Здоровье диска"],["MSI Afterburner","Ekran kartı ayarı ve izleme/GPU tuning and monitoring/Разгон и мониторинг"],["NVIDIA App","NVIDIA sürücü ve ayarları/NVIDIA drivers and settings/Драйверы NVIDIA"],["AMD Software Adrenalin","AMD sürücü ve ayarları/AMD drivers and settings/Драйверы AMD"],["Ryzen Master","Ryzen işlemci ayarı/Ryzen tuning/Настройка Ryzen"],["Display Driver Uninstaller","Ekran sürücüsünü temiz kaldırır/Clean GPU driver removal/Чистое удаление драйвера"],["OpenRGB","RGB ışık kontrolü/RGB lighting control/Управление подсветкой"],["NVCleanstall","Sade NVIDIA sürücü kurulumu/Slim NVIDIA driver install/Лёгкая установка драйвера"],["Cinebench R23","İşlemci performans testi/CPU benchmark/Тест процессора"],["ZenTimings","Ryzen RAM zamanlamaları/Ryzen RAM timings/Тайминги памяти Ryzen"],["Process Lasso","İşlem önceliği yönetimi/Process priority manager/Приоритеты процессов"],["FurMark","GPU stres testi/GPU stress test/Стресс-тест GPU"],["3DMark Demo","Ücretsiz GPU grafik benchmarkı/Free GPU graphics benchmark/Бесплатный графический тест GPU"],["Prime95","İşlemci ve RAM kararlılık testi/CPU and RAM stability test/Тест стабильности CPU и памяти"],["AIDA64","Sistem bilgisi ve bellek testi/System info and memory test/Сведения и тест памяти"],["CapFrameX","Kare süresi ölçümü ve analizi/Frametime capture and analysis/Анализ времени кадра"],["NVIDIA G-SYNC Tweaks","G-SYNC ayar aracı/G-SYNC tweaking tool/Настройка G-SYNC"],["SCS Killer","Oyun gölgelendiricilerini önceden derler/Precompiles game shaders/Заранее компилирует шейдеры"],["UltraPlus Manager","Ultra+ oyun modlarını kurar/Installs Ultra+ game mods/Ставит моды Ultra+"],["NVIDIA Profile Inspector","Gizli sürücü profili ayarları/Hidden driver profile settings/Скрытые настройки драйвера"],["PureType","OLED ekranda yazı netliği/Sharper text on OLED/Чёткий текст на OLED"],["MacType","Yazı tipi görünümünü değiştirir/Changes font rendering/Меняет отрисовку шрифтов"]]],["Dosya|Files|Файлы",[["WizTree","Disk alanı analizi/Disk space analyser/Анализ места на диске"],["Everything","Anında dosya arama/Instant file search/Мгновенный поиск"],["Files","Modern dosya yöneticisi/Modern file manager/Современный проводник"],["Explorer++","Sekmeli dosya gezgini/Tabbed file explorer/Проводник с вкладками"],["Revo Uninstaller","Programı kalıntısız kaldırır/Removes leftovers too/Удаление без остатков"],["Bulk Crap Uninstaller","Toplu program kaldırma/Bulk uninstaller/Массовое удаление"],["Google Drive","Bulut depolama/Cloud storage/Облачное хранилище"],["Dropbox","Bulut depolama/Cloud storage/Облачное хранилище"],["qBittorrent","Torrent istemcisi/Torrent client/Торрент-клиент"],["WinRAR","Arşiv açma ve sıkıştırma/Archive tool/Архиватор"],["7-Zip","Arşiv açma ve sıkıştırma/Archive tool/Архиватор"],["Internet Download Manager","İndirme yöneticisi (ücretli)/Download manager (paid)/Менеджер загрузок (платный)"]]],["Multimedya|Multimedia|Мультимедиа",[["FxSound","Ses iyileştirici/Sound enhancer/Улучшение звука"],["Equalizer APO","Sistem ekolayzırı/System-wide equaliser/Системный эквалайзер"],["Peace Equalizer","Equalizer APO arayüzü/Interface for Equalizer APO/Интерфейс для APO"],["Voicemeeter","Sanal ses mikseri/Virtual audio mixer/Виртуальный микшер"],["Audacity","Ses düzenleyici/Audio editor/Редактор звука"],["AIMP","Müzik oynatıcı/Music player/Аудиоплеер"],["FFmpeg","Video ve ses dönüştürme aracı/Audio and video converter/Конвертер видео"],["mpv","Video oynatıcı/Video player/Видеоплеер"],["VLC","Video oynatıcı/Video player/Видеоплеер"],["ShareX","Ekran görüntüsü ve kayıt/Screenshots and recording/Скриншоты и запись"],["HDRShot","HDR ekran görüntüsü/HDR screenshots/HDR-скриншоты"],["GIMP","Resim düzenleyici/Image editor/Редактор изображений"],["OBS Studio","Yayın ve ekran kaydı/Streaming and recording/Стримы и запись"]]],["İletişim|Communication|Общение",[["WhatsApp Desktop","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Discord","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Telegram","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["TeamSpeak 3","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Zoom","Görüntülü toplantı/Video meetings/Видеовстречи"],["TeamViewer","Uzaktan bağlantı/Remote access/Удалённый доступ"],["AnyDesk","Uzaktan bağlantı/Remote access/Удалённый доступ"]]],["Geliştirici|Developer|Разработка",[["Blender","3B modelleme/3D modelling/3D-моделирование"],["Claude Desktop","Masaüstünde Claude/Claude on desktop/Claude на ПК"],["Claude Code","Terminalde kod yardımcısı/Coding agent in terminal/ИИ-помощник для кода"],["Codex","Terminalde kod yardımcısı/Coding agent in terminal/ИИ-помощник для кода"],["Git","Sürüm kontrolü/Version control/Контроль версий"],["Git Extensions","Git arayüzü/Git interface/Оболочка Git"],["GitHub Desktop","Git arayüzü/Git interface/Оболочка Git"],["FFmpeg","Video ve ses dönüştürme aracı/Audio and video converter/Конвертер видео"],["Notepad++","Kod ve metin editörü/Code and text editor/Редактор кода"],["VS Code","Kod ve metin editörü/Code and text editor/Редактор кода"],["Visual Studio 2022","Geliştirme ortamı/Full IDE/Среда разработки"],["Python","Programlama ortamı/Programming runtime/Среда выполнения"],["NodeJS","Programlama ortamı/Programming runtime/Среда выполнения"],["NodeJS LTS","Programlama ortamı/Programming runtime/Среда выполнения"],["Ollama","Yerel yapay zekâ modelleri/Local AI models/Локальные модели ИИ"],["LM Studio","Yerel yapay zekâ modelleri/Local AI models/Локальные модели ИИ"]]],["Microsoft Araçları|Microsoft tools|Инструменты Microsoft",[["PowerToys","Windows ek araçları/Extra Windows utilities/Утилиты Windows"],[".NET Desktop Runtime 10",".NET bileşeni/.NET component/Компонент .NET"],[".NET Desktop Runtime",".NET bileşeni/.NET component/Компонент .NET"],[".NET Runtime",".NET bileşeni/.NET component/Компонент .NET"],[".NET SDK",".NET bileşeni/.NET component/Компонент .NET"],[".NET Framework 3.5",".NET bileşeni/.NET component/Компонент .NET"],["ASP.NET Core Runtime",".NET bileşeni/.NET component/Компонент .NET"],["Visual C++ Redistributable","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Edge WebView2 Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Windows SDK","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Windows App SDK Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["DirectX End-User Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Autoruns","Açılışta çalışanları gösterir/Shows what runs at startup/Показывает автозагрузку"]]],["Ağ ve İnternet|Network|Сеть",[["Wireshark","Ağ trafiği analizi/Traffic analysis/Анализ трафика"],["NetLimiter","Uygulama hız sınırlama/Per-app bandwidth limits/Лимит скорости"],["Advanced IP Scanner","Ağdaki cihazları tarar/Scans network devices/Сканер сети"],["Angry IP Scanner","Ağdaki cihazları tarar/Scans network devices/Сканер сети"],["Cloudflare WARP","VPN ile bağlantı/VPN connection/VPN-подключение"],["Proton VPN","VPN ile bağlantı/VPN connection/VPN-подключение"]]],["Kişiselleştirme|Customisation|Персонализация",[["Windhawk","Windows modları/Windows mods/Моды для Windows"],["Twinkle Tray","Monitör parlaklığı/Monitor brightness/Яркость монитора"],["EarTrumpet","Uygulama bazlı ses/Per-app volume/Громкость по приложениям"],["AutoHotkey","Kısayol ve otomasyon/Hotkeys and automation/Горячие клавиши"],["StartAllBack","Başlat menüsü özelleştirme/Start menu customiser/Настройка меню «Пуск»"],["Start11","Başlat menüsü özelleştirme/Start menu customiser/Настройка меню «Пуск»"],["TranslucentTB","Saydam görev çubuğu/See-through taskbar/Прозрачная панель"],["Rainmeter","Masaüstü araçları/Desktop widgets/Виджеты стола"],["PowerToys","Windows ek araçları/Extra Windows utilities/Утилиты Windows"]]]];
const META = {"Prime95":["FTG","",""],"FurMark":["F","k",""],"3DMark Demo":["F","",""],"AIDA64":["P","p",""],"Brave":["FO","y","a"],"Edge":["F","y","a"],"Zen Browser":["FO","y","a"],"Vivaldi":["F","y","a"],"Firefox":["FO","y","a"],"Helium":["FO","y",""],"LibreWolf":["FO","y","a"],"Steam":["F","",""],"Epic Games Launcher":["F","",""],"Battle.net":["F","",""],"EA App":["F","",""],"Ubisoft Connect":["F","",""],"CurseForge":["F","",""],"Modrinth":["FO","",""],"HWiNFO":["MTG","k",""],"HWMonitor":["MT","k",""],"CPU-Z":["FT","",""],"GPU-Z":["FT","",""],"CrystalDiskMark":["FOT","y",""],"CrystalDiskInfo":["FOT","y",""],"MSI Afterburner":["FG","",""],"NVIDIA App":["F","",""],"AMD Software Adrenalin":["F","",""],"Ryzen Master":["FG","",""],"Display Driver Uninstaller":["FTG","",""],"OpenRGB":["FOT","y",""],"NVCleanstall":["FG","",""],"Cinebench R23":["F","",""],"ZenTimings":["FOTG","y",""],"Process Lasso":["MG","",""],"CapFrameX":["FOG","y",""],"SCS Killer":["FG","",""],"UltraPlus Manager":["F","",""],"NVIDIA Profile Inspector":["FOTG","y",""],"MacType":["FOG","y",""],"WizTree":["MT","k",""],"Everything":["FT","y","a"],"Files":["FO","y","a"],"Explorer++":["FOT","y",""],"Revo Uninstaller":["M","",""],"Bulk Crap Uninstaller":["FOT","y",""],"Google Drive":["M","",""],"Dropbox":["M","",""],"qBittorrent":["FO","y",""],"WinRAR":["PT","p","a"],"7-Zip":["FOT","y","a"],"Internet Download Manager":["P","p",""],"FxSound":["FO","y",""],"Equalizer APO":["FOG","y",""],"Peace Equalizer":["F","",""],"Voicemeeter":["FG","k",""],"Audacity":["FO","y",""],"AIMP":["FT","y",""],"FFmpeg":["FOTG","y",""],"mpv":["FOTG","y",""],"VLC":["FOT","y",""],"ShareX":["FOT","y",""],"GIMP":["FO","y",""],"OBS Studio":["FOT","y","a"],"WhatsApp Desktop":["F","",""],"Discord":["M","",""],"Telegram":["FO","y",""],"TeamSpeak 3":["M","",""],"Zoom":["M","",""],"TeamViewer":["M","k",""],"AnyDesk":["MT","k",""],"Blender":["FOT","y","a"],"Claude Desktop":["M","",""],"Claude Code":["G","",""],"Codex":["OG","",""],"Git":["FOTG","y","a"],"Git Extensions":["FO","y",""],"GitHub Desktop":["FO","y","a"],"Notepad++":["FOT","y","a"],"VS Code":["FT","y","a"],"Visual Studio 2022":["MG","k","a"],"Python":["FOG","y","a"],"NodeJS":["FOG","y","a"],"NodeJS LTS":["FOG","y","a"],"Ollama":["FOG","y","a"],"LM Studio":["FG","y",""],"PowerToys":["FO","y","a"],".NET Desktop Runtime 10":["FO","y","a"],".NET Desktop Runtime":["FO","y","a"],".NET Runtime":["FO","y","a"],".NET SDK":["FOG","y","a"],".NET Framework 3.5":["F","",""],"ASP.NET Core Runtime":["FO","y","a"],"Visual C++ Redistributable":["F","","a"],"Edge WebView2 Runtime":["F","","a"],"Windows SDK":["FG","","a"],"Windows App SDK Runtime":["F","","a"],"DirectX End-User Runtime":["F","",""],"Autoruns":["FTG","",""],"Wireshark":["FOG","y","a"],"NetLimiter":["PG","p",""],"Advanced IP Scanner":["F","",""],"Angry IP Scanner":["FOT","y",""],"Cloudflare WARP":["M","",""],"Proton VPN":["M","",""],"Windhawk":["FOG","y",""],"Twinkle Tray":["FO","y",""],"EarTrumpet":["FO","y",""],"AutoHotkey":["FOG","y",""],"StartAllBack":["P","p",""],"Start11":["P","p",""],"TranslucentTB":["FO","y",""],"Rainmeter":["FO","y",""]};
// Rehber videoları: sırayla her rehberin bağlantısını yaz
const VIDEOS = ['','',''];
// Videolar: [YouTube kimliği, başlık, kanal, özet]
const VID = [["Sb5excrfbHk","Monitörünün renklerini bozan ayar","",["Konu: Windows’taki “Uygulamalar için rengi otomatik yönet” özelliği monitörün renklerini fark etmeden bozabiliyor.","Kontrol et: Ayarlar → Sistem → Ekran bölümünden bu özelliğin açık olup olmadığına bak.","Renkler soluk ya da farklı görünüyorsa kapatıp açarak karşılaştır."]],["2ei1STveLYc","Her PC oyuncusunun duyması gereken 12 ipucu","techless",["Konu: PC’de oyun oynayanlara yönelik 12 ipucu.","Türkçe altyazı videoda mevcut.","12 ipucunun ayrıntılı dökümü henüz eklenmedi."]],["5mWMP96UdGU","G-Sync, FreeSync ve V-Sync: düşük gecikme için doğru ayar","",["Ne işe yarar: G-Sync / FreeSync monitörü ekran kartıyla eşitler ve görüntü yırtılmasını (tearing) önler. Yanlış ayarlanırsa gecikmeyi ciddi biçimde artırabilir.","Yapma: FPS’i monitörün tam yenileme hızına sabitleme (240 Hz’de 240 FPS). FPS eşitleme aralığında kalmaz ve yırtılma sürer.","Dikkat: G-Sync + V-Sync açıkken sınır koymazsan sistem düz V-Sync gibi davranır; videodaki ölçümde gecikme 25–26 ms civarında.","Yöntem 1: G-Sync ve V-Sync açık, oyunda NVIDIA Reflex “On + Boost”. Reflex FPS’i kendiliğinden sınırlar (240 Hz’de 224).","Yöntem 2: G-Sync ve V-Sync açık, FPS sınırı yenileme hızının 3 altı (240 Hz’de 237). Oyun içi sınırlayıcı tercih edilir; RTSS ya da NVIDIA sürücüsü de olur.","En düşük gecikme: sınırsız FPS + Reflex, eşitleme kapalı. Fark küçüktür ve yırtılma olur; ikisini de deneyip seç."]],["Lu6X6lhSU_U","CS2 FPS artırma rehberi","CS2 Kitchen",["Konu: CS2’de FPS artırma rehberi.","Kapsam: otomatik Windows kurulumundan Load Line Calibration (LLC) ayarına kadar uzanıyor.","Dikkat: LLC bir BIOS voltaj ayarıdır; Lighter voltaj ayarı önermez, bu bölümü kendi sorumluluğunda değerlendir."]],["bI0WaBPpGzc","Oyun için en hızlı USB portu","CS2 Kitchen",["Konu: Oyunda giriş gecikmesi en düşük USB portunu bulmak (8:35).","Bölümler: test yöntemi; işlemciye bağlı, yonga setine bağlı ve USB hub portlarının karşılaştırması; tüm portların tek tek testi.","Ayrıca MSI modu, kesme önceliği ve yoklama hızının (polling rate) gecikmeye etkisi ele alınıyor."]],["lRrVmrAfro4","CS2 için klavye ayarları rehberi","CS2 Kitchen",["Konu: CS2 için klavye ayarları.","Bölümler: subtick sisteminin girişleri nasıl işlediği, micro strafing ile counter strafing farkı, rapid trigger ve tuş algılama mesafesi, tepki süresi testi.","Sonunda 1000 Hz ile 8000 Hz karşılaştırması ve önerilen klavye ayarları var."]],["cbvdf8PPwJo","NVIDIA Denetim Masası ve G-Sync ayar rehberi","",["Bağlantı: mümkünse DisplayPort kullan; monitör menüsünden Adaptive Sync / FreeSync / VRR’yi aç.","Ekran: en yüksek çözünürlük ve yenileme hızı, RGB, çıkış aralığı “Tam”. G-Sync yalnızca tam ekran modunda açık.","Windows: Oyun Modu açık; grafik ayarlarında pencereli oyun iyileştirmesi açık.","3D ayarları: düşük gecikme modu Ultra, güç yönetimi “Maksimum performans”, gölgelendirici önbelleği “Sınırsız”, Vulkan/OpenGL sunum yöntemi DXGI.","FPS sınırı: yenileme hızının 3 altı (240 Hz’de 237, 120 Hz’de 117). Rekabetçi oyunlarda o oyuna özel V-Sync, FPS sınırı ve düşük gecikme modunu kapat.","Gelişmiş: RTSS’te Reflex sınırlayıcısı ya da Special K kullanımı ve düşük FPS telafisinin (LFC) çalışma mantığı anlatılıyor."]],["j08cAZGMhTM","NVIDIA App nasıl ayarlanmalı?","Hardware Unboxed",["Konu: NVIDIA App’in nasıl ayarlanması gerektiği.","Bölümler: en uygun ekran ayarları (02:10), en uygun grafik ayarları (07:27), NVIDIA katmanı (12:32) ve RTX HDR (15:30).","Aynı içeriğin yazılı hali TechSpot’ta da yayımlanmış."]],["r87cOPfXIyA","AMD Software (Adrenalin) için en iyi ayarlar","Hardware Unboxed",["Ekran: önce Windows’tan en yüksek yenileme hızını seç. AMD’de FreeSync / VRR’yi aç, GPU ölçeklemeyi kapalı bırak.","Renk: RGB 4:4:4 tam aralık; monitör desteklemiyorsa renk derinliğini 8 bite indir. Diğer renk ayarlarına dokunma.","FSR: RDNA3 ve RDNA4 kartlarda FSR yükseltme açık kalsın (FSR 3.1 → FSR 4). RDNA4’te kare üretimi yükseltmesini ayrıca aç. Durumu Alt+R katmanından kontrol et.","Kapalı tut: HYPR-RX, Radeon Super Resolution, Fluid Motion Frames, Enhanced Sync ve Radeon Boost.","Duruma göre: Anti-Lag oyun bazında; bulanık oyunlarda Image Sharpening 2; basit FPS sınırı için Chill’in iki değerini eşitle.","Araçlar: Ctrl+Shift+O performans göstergesi, Ctrl+Shift+E kayıt. Kayıtta kalite için AV1, kolay düzenleme için H.264."]],["mOSHbCGyJ9c","DLSS 4.5: yenilikler, K / M / L ön ayarları ve açma rehberi","",["Yenilik: ikinci nesil Transformer modeli ile daha temiz kenarlar ve daha kararlı görüntü. 6X’e kadar dinamik kare üretimi yalnızca RTX 50 serisinde.","Ön ayarlar: K en hafifi (kalite/dengeli), M performans modu için (yaklaşık %3–5 FPS maliyeti), L ultra performans için en ağırı. RTX 20/30’da M ve L daha çok yük bindirir; K mantıklı.","Açma: sürücüyü güncelle → NVIDIA App → Grafik → DLSS geçersiz kılma → “Önerilen” (ya da özel olarak M / L). Oyunda Performans veya Ultra Performans seç.","Kontrol: NVIDIA katmanında (Alt+Z) istatistiklere DLSS ön ayar göstergesini ekle.","Açılmıyorsa: sürücüyü DDU ile temiz kur ve oyunun ayar dosyasını sil (önce yedekle).","Test: RTX 5080 ile 4K’da fark en çok ince ayrıntılarda görülüyor; FPS farkı küçük, bazı sahnelerde gölgelenme sürüyor."]]];
const CLASH = [['Cloudflare DNS','Google DNS'],['IPv4 öncelikli','IPv6’yı tamamen kapat']];
const pick = (on,k) => { const nm = key => { const [g,i] = key.split('-'); return G[g][1][i].split('|')[0]; }; const n = {...on,[k]:!on[k]}; if(n[k]) CLASH.filter(c => c.includes(nm(k))).forEach(c => Object.keys(n).forEach(o => { if(o!==k && c.includes(nm(o))) n[o]=false; })); return n; };
const IRR = ['OneDrive’ı kaldır','Copilot’u kaldır','Xbox uygulamaları','Hazır uygulamaları kaldır','Araçları kaldır','Geçici dosyaları sil','Geri dönüşümü boşalt','Güncelleme artıkları','Sistem dosyası onarımı'];
const MIN = 'Reklam kimliğini kapat;Telemetriyi azalt;Başlat önerilerini gizle;Tüketici özelliklerini kapat;İpucu ve reklamları kapat;Bing aramasını kapat;Dosya uzantıları'.split(';');
const STD = [...MIN, ...'Etkinlik geçmişi kapalı;Geri bildirim isteklerini kapat;Uygulama takibini kapat;Yazma verisi toplamayı kapat;Telemetri görevlerini kapat;Güncelleme paylaşımı kapalı;Otomatik yeniden başlatma;Otomatik oynatma kapalı;SmartScreen açık;Disk temizleme;Güncelleme artıkları;SSD TRIM çalıştır;Sağ tıkla görevi sonlandır;Sürücü yazılımı kurulmasın;Edge arka planda çalışmasın;DNS önbelleğini temizle'.split(';')];
const SETS = [MIN, STD, [...STD, ...'Oyun modunu aç;Arka plan kaydı kapalı;Fare ivmesini kapat;Yapışkan tuşları kapat;GPU zamanlaması;Pencereli oyun iyileştirme;Servisleri elle başlat;Menü gecikmesini azalt;Windows AI kapalı;Edge yapay zekâsı kapalı;Paint ve Not Defteri AI;Copilot’u kaldır;Edge’i hafiflet;Klasik sağ tık;Gizli dosyalar;Araçları kaldır;IPv4 öncelikli;Saydamlığı kapat;Animasyonları kapat;Görsel efektler: performans;Arka plan uygulamaları;Hazırda bekletmeyi kapat;Hızlı başlatmayı kapat;Güç kısıtlamasını kapat;Uykuda ağı kapat;USB güç tasarrufunu kapat;Ağ kartı güç tasarrufu;Game Bar kapalı;Konumu kapat;Ayar eşitlemeyi kapat;Pano eşitlemeyi kapat;Depolama Algısı;Ayrılmış depolamayı kapat;Bileşen deposu temizliği;Cloudflare DNS;Teredo’yu kapat;Hazır uygulamaları kaldır;Brave’i hafiflet;Uzak Masaüstü kapalı'.split(';')]];
const TAG = {F:['Ücretsiz','Free','Бесплатно'],P:['Ücretli','Paid','Платно'],O:['Açık Kaynak','Open source','Открытый код'],M:['Freemium','Freemium','Freemium'],T:['Taşınabilir','Portable','Портативная'],G:['Gelişmiş Kullanıcı','Power user','Опытным']};
const XT = [['doğrulanmadı','Ticari kullanım','serbest','kişisel kullanım ücretsiz, ticari koşullu','ücretli lisans gerekir'],['not verified','Commercial use','allowed','free for personal use, conditions for business','paid licence required'],['не проверено','Коммерч. использование','разрешено','бесплатно лично, для бизнеса условия','нужна платная лицензия']];
// Taslaktaki örnek veri; PowerShell sürümünde bilgisayardan okunacak. Sütunlar: tr|en|ru
const SYS = [
['İşlemci|Processor|Процессор',[['Model','Örnek işlemci|Sample CPU|Пример'],['Çekirdek / iş parçacığı|Cores / threads|Ядра / потоки','8 / 16'],['Hız|Clock|Частота','4.2 GHz'],['Sıcaklık|Temperature|Температура','48 °C'],['Sanallaştırma|Virtualisation|Виртуализация','Açık|On|Вкл.']]],
['Ekran kartı|Graphics card|Видеокарта',[['Model','Örnek ekran kartı|Sample GPU|Пример'],['VRAM','8 GB'],['Sürücü|Driver|Драйвер','Güncelleme var|Update available|Есть обновление'],['Sıcaklık|Temperature|Температура','42 °C']]],
['Bellek|Memory|Память',[['Toplam|Total|Всего','16 GB'],['Tür ve hız|Type and speed|Тип и частота','DDR5 · 5600 MT/s'],['Dolu yuva|Slots used|Занято слотов','2 / 4'],['XMP / EXPO','Kapalı|Off|Выкл.']]],
['Anakart ve BIOS|Motherboard and BIOS|Плата и BIOS',[['Anakart|Motherboard|Плата','Örnek model|Sample model|Пример'],['BIOS','F5'],['BIOS tarihi|BIOS date|Дата BIOS','12.03.2026'],['Önyükleme|Boot mode|Загрузка','UEFI']]],
['Windows',[['Sürüm|Edition|Выпуск','Windows 11 Pro 25H2'],['Etkinleştirme|Activation|Активация','Etkin|Active|Активна'],['Açık kalma|Uptime|Время работы','3 h 20 min'],['Güç planı|Power plan|Электропитание','Dengeli|Balanced|Сбалансированный']]],
['Güvenlik|Security|Безопасность',[['Secure Boot','Açık|On|Вкл.'],['TPM','2.0'],['Defender','Açık|On|Вкл.'],['Güvenlik duvarı|Firewall|Брандмауэр','Açık|On|Вкл.']]],
['Diskler|Disks|Диски',[['SSD (C:) · 1 TB','İyi · 412 GB boş|Good · 412 GB free|Хорошо · 412 ГБ'],['HDD (D:) · 2 TB','Dikkat · 150 GB boş|Caution · 150 GB free|Внимание · 150 ГБ'],['TRIM','Açık|On|Вкл.']]],
['Ağ ve ekran|Network and display|Сеть и экран',[['Bağlantı|Connection|Подключение','Ethernet · 1 Gbps'],['DNS','Otomatik|Automatic|Авто'],['Ekran|Display|Экран','2560×1440 · 60 Hz'],['Desteklenen|Supported|Поддерживается','165 Hz']]],
['Başlangıç uygulamaları|Startup apps|Автозагрузка',[['Steam','Yüksek etki|High impact|Высокое влияние'],['Discord','Orta etki|Medium impact|Среднее влияние'],['OneDrive','Orta etki|Medium impact|Среднее влияние']]],
['Eksik runtime ve sürücü|Missing runtimes and drivers|Чего не хватает',[['Visual C++ Redistributable','Eksik|Missing|Нет'],['.NET Desktop Runtime 10','Eksik|Missing|Нет'],['Ses sürücüsü|Audio driver|Звуковой драйвер','Güncelleme var|Update available|Есть обновление']]]
];
const STATS = [['CPU kullanımı|CPU usage|Загрузка CPU','12%'],['RAM kullanımı|RAM usage|Загрузка RAM','46%'],['GPU kullanımı|GPU usage|Загрузка GPU','4%'],['C: doluluk|C: used|Занято на C:','59%']];
// ad, yayıncı, etki (3 yüksek), CPU %, RAM MB — örnek veri
const ST = [['OneDrive','Microsoft',2,1,140],['Steam','Valve',3,2,420],['NVIDIA App','NVIDIA',1,0,60],['Discord','Discord Inc.',3,1,380],['Epic Games Launcher','Epic Games',3,2,310],['Microsoft Teams','Microsoft',2,1,260],['Spotify','Spotify AB',2,1,210],['Windows Güvenliği','Microsoft',1,0,20]];
// İşlemciler: soket → [önek, model ekleri]
const CPUS = {
'LGA1151 (6.–7. / 6th–7th)':[['Celeron G','3900 3920 3930 3950'],['Pentium G','4400 4500 4520 4560 4600 4620'],['Core i3-','6098P 6100 6100T 6300 6300T 6320 7100 7100T 7300 7320 7350K'],['Core i5-','6400 6400T 6402P 6500 6500T 6600 6600K 6600T 7400 7400T 7500 7500T 7600 7600K 7600T'],['Core i7-','6700 6700K 6700T 7700 7700K 7700T']],
'LGA1151 (8.–9. / 8th–9th)':[['Celeron G','4900 4920 4930 4950'],['Pentium Gold G','5400 5420 5500 5600 5620'],['Core i3-','8100 8100T 8300 8350K 9100 9100F 9300 9320 9350K 9350KF'],['Core i5-','8400 8400T 8500 8500T 8600 8600K 9400 9400F 9400T 9500 9500F 9600 9600K 9600KF'],['Core i7-','8086K 8700 8700K 8700T 9700 9700F 9700K 9700KF 9700T'],['Core i9-','9900 9900K 9900KF 9900KS 9900T']],
'LGA1200':[['Celeron G','5900 5905 5920 5925'],['Pentium Gold G','6400 6405 6500 6600 6605'],['Core i3-','10100 10100F 10105 10105F 10300 10305 10320 10325'],['Core i5-','10400 10400F 10500 10600 10600K 10600KF 11400 11400F 11500 11600 11600K 11600KF'],['Core i7-','10700 10700F 10700K 10700KF 11700 11700F 11700K 11700KF'],['Core i9-','10850K 10900 10900F 10900K 10900KF 11900 11900F 11900K 11900KF']],
'LGA1700':[['Pentium Gold G','7400'],['Celeron G','6900'],['Intel ','300'],['Core i3-','12100 12100F 12300 13100 13100F 14100 14100F'],['Core i5-','12400 12400F 12500 12600 12600K 12600KF 13400 13400F 13500 13600 13600K 13600KF 14400 14400F 14500 14600 14600K 14600KF'],['Core i7-','12700 12700F 12700K 12700KF 13700 13700F 13700K 13700KF 14700 14700F 14700K 14700KF'],['Core i9-','12900 12900F 12900K 12900KF 12900KS 13900 13900F 13900K 13900KF 13900KS 14900 14900F 14900K 14900KF 14900KS']],
'LGA1851':[['Core Ultra 5 ','225 225F 235 245 245K 245KF 250K_Plus 250KF_Plus'],['Core Ultra 7 ','265 265F 265K 265KF 270K_Plus'],['Core Ultra 9 ','285 285K']],
'AM4':[['Athlon ','200GE 220GE 240GE 3000G'],['Ryzen 3 ','1200 1300X 2200G 3100 3200G 3300X 4100 4300G 5300G'],['Ryzen 5 ','1400 1500X 1600 1600X 1600_AF 2400G 2600 2600X 3400G 3500 3500X 3600 3600X 3600XT 4500 4600G 5500 5500GT 5500X3D 5600 5600G 5600GT 5600T 5600X 5600X3D 5600XT'],['Ryzen 7 ','1700 1700X 1800X 2700 2700X 3700X 3800X 3800XT 4700G 5700 5700G 5700X 5700X3D 5800X 5800X3D 5800XT'],['Ryzen 9 ','3900 3900X 3900XT 3950X 5900 5900X 5900XT 5950X']],
'AM5':[['Ryzen 3 ','8300G'],['Ryzen 5 ','7400F 7500F 7600 7600X 7600X3D 8400F 8500G 8600G 9500F 9600 9600X'],['Ryzen 7 ','7700 7700X 7800X3D 8700F 8700G 9700X 9800X3D 9850X3D'],['Ryzen 9 ','7900 7900X 7900X3D 7950X 7950X3D 9900X 9900X3D 9950X 9950X3D 9950X3D2']]
};
// Ekran kartları: model:referans güç (W)
const GPUS = Object.fromEntries(Object.entries({
NVIDIA:['GT ','1030:30','GTX ','1050:75,1050 Ti:75,1060 3GB:120,1060 6GB:120,1070:150,1070 Ti:180,1080:180,1080 Ti:250,1630:75,1650:75,1650 SUPER:100,1660:120,1660 SUPER:125,1660 Ti:120','RTX ','2060:160,2060 SUPER:175,2070:175,2070 SUPER:215,2080:215,2080 SUPER:250,2080 Ti:250,3050:130,3060:170,3060 Ti:200,3070:220,3070 Ti:290,3080:320,3080 Ti:350,3090:350,3090 Ti:450,4060:115,4060 Ti:160,4070:200,4070 SUPER:220,4070 Ti:285,4070 Ti SUPER:285,4080:320,4080 SUPER:320,4090:450,5050:130,5060:145,5060 Ti:180,5070:250,5070 Ti:300,5080:360,5090:575'],
AMD:['RX ','550:50,560:80,570:150,580:185,590:225,Vega 56:210,Vega 64:295,5500 XT:130,5600 XT:150,5700:180,5700 XT:225,6400:53,6500 XT:107,6600:132,6600 XT:160,6650 XT:180,6700:175,6700 XT:230,6750 XT:250,6800:250,6800 XT:300,6900 XT:300,6950 XT:335,7600:165,7600 XT:190,7700 XT:245,7800 XT:263,7900 GRE:260,7900 XT:315,7900 XTX:355,9060 XT:160,9070:220,9070 XT:304','Radeon ','VII:300'],
Intel:['Arc ','A310:75,A380:75,A580:185,A750:225,A770:225,B570:150,B580:190','UHD Graphics ','610:0,630:0,730:0,750:0,770:0','Iris Xe Graphics ','80EU:0,96EU:0','Arc Graphics ','7-core:0,8-core:0,130V:0,140V:0,140T:0']
}).map(([k,a]) => [k, a.flatMap((x,i) => i%2 ? x.split(',').map(y => { const [m,w] = y.split(':'); return [a[i-1]+m, +w]; }) : [])]));
// Cinebench R23 çoklu çekirdek için yaklaşık referanslar
const REF = {'i7-7700K':6300,'i7-8700K':9000,'i7-9700K':9500,'i5-10400F':8200,'i5-11400F':9800,'i5-12400F':12300,'i5-12600K':17500,'i5-13400F':16000,'i5-13600K':24000,'i5-14400F':16500,'i5-14600K':24500,'i7-12700K':22500,'i7-13700K':30500,'i7-14700K':35000,'i9-13900K':39000,'i9-14900K':40000,'5 245K':25500,'7 265K':36000,'9 285K':42000,'5 2600':7000,'5 3600':9200,'5 5600':10800,'5 5600X':11000,'7 5800X':15000,'7 5800X3D':14500,'9 5900X':21000,'5 7600X':15000,'7 7700X':19500,'7 7800X3D':18000,'9 7950X':37500,'7 9700X':20000,'7 9800X3D':23000,'9 9950X':42000};
// Her bileşen: araçlar, test adımları (tr|en|ru), istenen değerler
const BM = {
cpu:{n:'CPU',min:'≈ 15',tools:[['Cinebench R23','https://www.maxon.net/en/downloads'],['HWiNFO','https://www.hwinfo.com/download/']],
how:[
"Hazırlık: Açık işlerini kaydet, oyunları ve ağır arka plan uygulamalarını kapat. Dizüstü bilgisayarı adaptöre bağla.|Prepare: save your work and close games and heavy background apps. Plug in a laptop.|Подготовка: сохраните работу, закройте игры и тяжёлые фоновые приложения. Подключите ноутбук к адаптеру.",
"HWiNFO’yu Sensors-only modunda aç; CPU Package veya işlemcine uygun Tctl/Tdie sensörünün Minimum/Maximum değerlerini sıfırla.|Open HWiNFO in Sensors-only mode and reset the min/max values for CPU Package or the appropriate Tctl/Tdie sensor.|Откройте HWiNFO в режиме Sensors-only и сбросьте минимумы/максимумы нужного датчика CPU.",
"Cinebench R23’te File → Advanced benchmark seçeneğini aç. Karşılaştırma yapacaksan test süresini ve koşullarını her ölçümde aynı tut.|Enable File → Advanced benchmark in Cinebench R23. Keep test duration and conditions the same between comparisons.|Включите File → Advanced benchmark. Для сравнения сохраняйте одинаковые длительность и условия теста.",
"CPU Multi Core testini çalıştır, ardından Single Core testini ayrı çalıştır. Skorları kaydet.|Run CPU Multi Core, then run Single Core separately. Record both scores.|Запустите CPU Multi Core, затем отдельно Single Core. Запишите оба результата.",
"HWiNFO’dan en yüksek sıcaklığı, Effective Clock ve CPU Package Power değerlerini kaydet. Thermal Throttling göstergesinin Yes/No durumunu not et.|Record max temperature, Effective Clock and CPU Package Power in HWiNFO. Note whether Thermal Throttling is Yes or No.|Запишите максимальную температуру, Effective Clock, CPU Package Power и состояние Thermal Throttling.",
"Sıcaklık sınırını işlemci modelinin üretici teknik verisiyle karşılaştır. Tek bir sıcaklık değeri tek başına arıza veya düşük performans kanıtı değildir.|Compare temperature with the processor maker’s specification. One temperature value alone does not prove a fault or poor performance.|Сравните температуру со спецификацией производителя. Одно значение температуры само по себе не доказывает неисправность."
],
ask:[['multi','Multi Core skoru|Multi Core score|Балл Multi Core'],['single','Single Core skoru|Single Core score|Балл Single Core'],['temp','En yüksek CPU sıcaklığı °C|Peak CPU temperature °C|Максимальная температура CPU °C'],['throttle','HWiNFO Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO Thermal Throttling (Yes/No/Unknown)|HWiNFO Thermal Throttling (Да/Нет/Неизвестно)']]},
gpu:{n:'GPU',min:'≈ 15–25',tools:[['FurMark','https://geeks3d.com/furmark/','Ana test · yoğun yük ve termal davranış|Primary test · heavy load and thermal behaviour|Основной тест · высокая нагрузка и температура'],['3DMark Demo','https://store.steampowered.com/app/223850/3DMarkDemo/?l=turkish','İsteğe bağlı · grafik performans puanı|Optional · graphics performance score|Необязательно · оценка графической производительности'],['HWiNFO','https://www.hwinfo.com/download/','Sensör takibi|Sensor monitoring|Мониторинг датчиков']],
how:[
"Hazırlık: Açık işlerini kaydet, oyunları ve GPU kullanan ağır uygulamaları kapat. Test boyunca bilgisayarın başında kal; dizüstü bilgisayarı üreticinin adaptörüyle kullan.|Prepare: save your work, close games and GPU-heavy apps, and stay with the PC throughout. Use the laptop maker’s power adapter.|Подготовка: сохраните работу, закройте игры и ресурсоёмкие GPU-приложения. Оставайтесь рядом с ПК; ноутбук подключите к штатному адаптеру.",
"HWiNFO’yu Sensors-only modunda aç. GPU Temperature, Hot Spot, VRAM Temperature (varsa), GPU Clock, GPU Power ve Fan sensörlerinin minimum/maksimum değerlerini sıfırla.|Open HWiNFO in Sensors-only mode. Reset min/max values for GPU Temperature, Hot Spot, VRAM Temperature if available, GPU Clock, GPU Power and Fan.|Откройте HWiNFO в режиме Sensors-only. Сбросьте минимальные/максимальные значения температуры GPU, Hot Spot, VRAM (если доступно), частоты, мощности и вентилятора.",
"Ana yük/termal kontrolü olarak FurMark 2’yi aç. Varsayılan ayarlarla, ekran kartına uygun standart bir test seç; test modunu, çözünürlüğü ve süreyi not et. FurMark yoğun sentetik yük oluşturur ve oyun performans puanının yerine geçmez.|Use FurMark 2 as the primary load/thermal check. Choose a standard test suitable for the GPU at default settings; note its mode, resolution and duration. FurMark creates a heavy synthetic load and is not a gaming-performance score.|Используйте FurMark 2 как основной тест нагрузки и температуры. Выберите стандартный тест для GPU с настройками по умолчанию; запишите режим, разрешение и длительность. FurMark создаёт интенсивную синтетическую нагрузку и не является оценкой игровой производительности.",
"İsteğe bağlı grafik performansı ölçümü için Steam’deki ücretsiz 3DMark Demo’yu aç. Demo sürümünde erişilebilen GPU testlerinden uygun olanı seç; test adını, çözünürlüğü ve sonucu kaydet. Time Spy/Fire Strike gibi testlerde toplam puan yerine Graphics Score alanını gir.|For an optional graphics-performance measurement, use the free 3DMark Demo on Steam. Choose an available GPU test in the Demo; record the test name, resolution and result. For tests such as Time Spy/Fire Strike, enter Graphics Score rather than the overall score.|Для дополнительного измерения графической производительности используйте бесплатную демоверсию 3DMark в Steam. Выберите доступный GPU-тест и запишите его название, разрешение и результат. В тестах Time Spy/Fire Strike вводите Graphics Score, а не общий балл.",
"Görüntü bozulması, donma, sürücü sıfırlanması, olağandışı ses/koku veya üreticinin belirttiği sıcaklık/güç uyarısı görülürse testi hemen durdur. Testleri gözetimsiz bırakma ve gereksiz yere tekrarlama.|Stop immediately if you see artifacts, freezing, a driver reset, unusual noise/odour, or a maker-specified temperature/power warning. Do not leave tests unattended or repeat them unnecessarily.|Немедленно остановите тест при артефактах, зависании, сбросе драйвера, необычном шуме/запахе или предупреждении производителя по температуре/мощности. Не оставляйте тест без присмотра и не повторяйте его без необходимости.",
"HWiNFO’dan maksimum GPU/Hot Spot/VRAM sıcaklıklarını, GPU Clock, güç, fan hızını ve varsa Thermal/Power Limit durumunu kaydet. Tek bir sıcaklığı evrensel eşikle değerlendirme; kart modelinin üretici sınırlarını esas al.|Record max GPU/Hot Spot/VRAM temperatures, GPU Clock, power, fan speed and Thermal/Power Limit status if available. Do not judge one temperature against a universal threshold; use the exact card maker’s limits.|Запишите максимальные температуры GPU/Hot Spot/VRAM, частоту, мощность, скорость вентилятора и состояние Thermal/Power Limit, если доступно. Не используйте универсальный температурный порог; учитывайте ограничения производителя конкретной карты."
],
ask:[['fmMode','FurMark 2 test modu/preseti|FurMark 2 test mode/preset|Режим/пресет FurMark 2'],['mins','FurMark test süresi (dakika)|FurMark test duration (minutes)|Длительность FurMark (минуты)'],['fm','FurMark 2 puanı (benchmark modu kullandıysan)|FurMark 2 score (if benchmark mode was used)|Балл FurMark 2 (если использовался benchmark)'],['markTest','3DMark Demo test adı (Time Spy, Fire Strike vb.)|3DMark Demo test name (Time Spy, Fire Strike, etc.)|Название теста 3DMark Demo (Time Spy, Fire Strike и т. д.)'],['markScore','3DMark GPU Graphics Score / GPU puanı|3DMark GPU Graphics Score / GPU score|Graphics Score / балл GPU в 3DMark'],['temp','GPU sıcaklığı °C|GPU temperature °C|Температура GPU °C'],['hot','GPU Hot Spot °C|GPU hot spot °C|Hot Spot GPU °C'],['vram','VRAM sıcaklığı °C (varsa)|VRAM temperature °C (if available)|Температура VRAM °C (если доступно)'],['fan','Fan hızı % (varsa)|Fan speed % (if available)|Скорость вентилятора % (если доступно)'],['throttle','HWiNFO GPU Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO GPU Thermal Throttling (Yes/No/Unknown)|HWiNFO GPU Thermal Throttling (Да/Нет/Неизвестно)'],['artifacts','Görüntü hatası/donma/sürücü sıfırlanması (Evet/Hayır)|Artifacts/freeze/driver reset (Yes/No)|Артефакты/зависание/сброс драйвера (Да/Нет)']]},
ram:{n:'RAM',min:'10–60+',tools:[['AIDA64','https://www.aida64.com/downloads'],['HWiNFO','https://www.hwinfo.com/download/'],['Prime95','https://www.mersenne.org/download/']],
how:[
"Hazırlık: Açık işlerini kaydet. RAM kapasitesini, çalışan MT/s hızını ve BIOS’ta XMP/EXPO durumunu not et.|Prepare: save your work. Note RAM capacity, current MT/s and XMP/EXPO status in BIOS.|Подготовка: сохраните работу. Запишите объём RAM, текущую скорость MT/s и состояние XMP/EXPO.",
"Bant genişliği ve gecikme ölçümü için AIDA64 → Tools → Cache & Memory Benchmark bölümünü aç. Read, Write, Copy ve Latency sonuçlarını kaydet.|For bandwidth and latency, open AIDA64 → Tools → Cache & Memory Benchmark. Record Read, Write, Copy and Latency.|Для пропускной способности и задержки откройте AIDA64 → Tools → Cache & Memory Benchmark. Запишите Read, Write, Copy и Latency.",
"Kararlılık testi ayrı bir işlemdir. İstersen Prime95 Blend kullan; bu hız benchmarkı değildir ve CPU’yu da yükler.|Stability testing is separate. You may use Prime95 Blend; it is not a speed benchmark and also loads the CPU.|Проверка стабильности — отдельная задача. Можно использовать Prime95 Blend; это не тест скорости, он также нагружает CPU.",
"Prime95 sırasında hata, duran worker veya sistem kararsızlığı görülürse testi durdur ve sonucu kaydet. Hatasız bir oturum tek başına mutlak kararlılık garantisi değildir.|Stop and record the test if Prime95 reports errors, stopped workers or system instability. One error-free session is not an absolute stability guarantee.|Остановите и запишите результат, если Prime95 сообщает об ошибках, остановленных потоках или нестабильности. Один успешный сеанс не гарантирует абсолютную стабильность.",
"HWiNFO’dan CPU sıcaklığı ve varsa DIMM sıcaklığını kaydet. Sıcaklığı modül/işlemci üreticisinin sınırlarıyla karşılaştır.|Record CPU temperature and DIMM temperature if available. Compare them with the module/CPU maker’s specifications.|Запишите температуру CPU и DIMM, если доступно. Сравните со спецификациями производителя."
],
ask:[['speed','Çalışan RAM hızı MT/s|Current RAM speed MT/s|Текущая скорость RAM MT/s'],['rated','Kitin ilan edilen hızı MT/s|Rated kit speed MT/s|Заявленная скорость комплекта MT/s'],['read','AIDA64 Read MB/s|AIDA64 Read MB/s|AIDA64 Read МБ/с'],['write','AIDA64 Write MB/s|AIDA64 Write MB/s|AIDA64 Write МБ/с'],['copy','AIDA64 Copy MB/s|AIDA64 Copy MB/s|AIDA64 Copy МБ/с'],['latency','AIDA64 Latency ns|AIDA64 Latency ns|AIDA64 Latency нс'],['mins','Prime95 test süresi (dk)|Prime95 test time (min)|Время Prime95 (мин)'],['err','Raporlanan hata sayısı|Reported error count|Число ошибок'],['temp','CPU sıcaklığı °C|CPU temperature °C|Температура CPU °C'],['throttle','HWiNFO CPU Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO CPU Thermal Throttling (Yes/No/Unknown)|HWiNFO CPU Thermal Throttling (Да/Нет/Неизвестно)']]},
ssd:{n:'SSD',min:'≈ 5',tools:[['CrystalDiskMark','https://crystalmark.info/en/software/crystaldiskmark/'],['CrystalDiskInfo','https://crystalmark.info/en/software/crystaldiskinfo/']],
how:[
"Hazırlık: Büyük indirme/kopyalama işlemlerini durdur ve test edeceğin diski seç. Aynı disk üzerinde başka ağır iş çalıştırma.|Prepare: stop large downloads/copies, select the target drive and avoid other heavy I/O on it.|Подготовка: остановите большие загрузки/копирования, выберите диск и не выполняйте на нём другую тяжёлую работу.",
"CrystalDiskInfo’da SMART genel durumunu, sıcaklığı ve model bilgisini kontrol et. Sağlık yüzdesinin hangi SMART alanından geldiğini not et.|In CrystalDiskInfo, check SMART overall status, temperature and model. Note which SMART field the health percentage represents.|В CrystalDiskInfo проверьте общий SMART-статус, температуру и модель. Уточните, какое поле SMART означает процент здоровья.",
"CrystalDiskMark’ta doğru diski seç. Varsayılan test profilini ve test boyutunu not ederek tek bir standart tur çalıştır.|Select the correct drive in CrystalDiskMark. Run one standard pass and note the test profile and size.|Выберите правильный диск в CrystalDiskMark. Выполните один стандартный запуск и запишите профиль и размер теста.",
"SEQ1M okuma/yazma sonuçlarını kaydet. Katalog hızıyla kıyaslarken üreticinin kullandığı test koşullarının aynı olmayabileceğini unutma.|Record SEQ1M read/write. Remember the maker’s rated speed may use different test conditions.|Запишите SEQ1M чтение/запись. Условия теста производителя могут отличаться.",
"Testi art arda tekrarlama. Yazma yükü, sıcaklık, doluluk, SLC önbelleği ve güç yönetimi sonuçları etkileyebilir.|Do not repeat tests back-to-back. Write load, temperature, fill level, SLC cache and power management can affect results.|Не повторяйте тесты подряд. На результат влияют запись, температура, заполнение, SLC-кэш и управление питанием."
],
ask:[['status','SMART genel durum (İyi/Dikkat/Kötü/Bilinmiyor)|SMART overall status (Good/Caution/Bad/Unknown)|Общий статус SMART (Хорошо/Внимание/Плохо/Неизвестно)'],['health','Kalan sağlık/ömür % (araç açıkça veriyorsa)|Remaining health/life % (only if explicitly reported)|Оставшееся здоровье/ресурс % (если явно указано утилитой)'],['temp','Disk sıcaklığı °C|Drive temperature °C|Температура диска °C'],['read','SEQ1M okuma MB/s|SEQ1M read MB/s|SEQ1M чтение МБ/с'],['write','SEQ1M yazma MB/s|SEQ1M write MB/s|SEQ1M запись МБ/с']]}
};
// Rapor satırı: l (0 iyi, 1 dikkat, 2 sorun), h başlık, t açıklama, tips öneriler. Metinler tr|en|ru
function analyse(c, model, v, T) {
  const out = [];
  const P = x => T(...x.split('|'));
  const add = (l,h,t,...tips) => out.push({l, h:P(h), t:P(t), tips:tips.map(P)});
  // Accept Turkish/English decimal and thousands separators: 23.500 -> 23500, 83,5 -> 83.5.
  const num = k => {
    let raw = String(v[k] ?? '').trim().replace(/\s+/g,'').replace(/[^\d,.-]/g,'');
    if (!raw || !/[\d]/.test(raw)) return NaN;
    const comma = raw.lastIndexOf(','), dot = raw.lastIndexOf('.');
    if (comma >= 0 && dot >= 0) {
      const decimal = comma > dot ? ',' : '.';
      raw = raw.replace(/[.,]/g, (m, offset) => m === decimal && offset === (decimal === ',' ? comma : dot) ? '.' : '');
    } else if (comma >= 0) {
      raw = /^-?\d{1,3}(,\d{3})+$/.test(raw) ? raw.replace(/,/g,'') : raw.replace(',','.');
    } else if (dot >= 0) {
      raw = /^-?\d{1,3}(\.\d{3})+$/.test(raw) ? raw.replace(/\./g,'') : raw;
    }
    const n = Number(raw);
    return Number.isFinite(n) ? n : NaN;
  };
  const yes = k => /^(evet|yes|да|true|1)$/i.test(String(v[k] ?? '').trim());
  const no = k => /^(hayır|hayir|no|нет|false|0)$/i.test(String(v[k] ?? '').trim());
  const present = k => String(v[k] ?? '').trim() !== '';

  if (c==='cpu') {
    const temp=num('temp'), multi=num('multi'), single=num('single'), throttled=yes('throttle'), throttleKnown=yes('throttle')||no('throttle');
    const key=Object.keys(REF).find(k=>model.endsWith(k));
    if (multi>0 && key) {
      const pct=Math.round(multi/REF[key]*100), level=pct<80?2:pct<90?1:0;
      add(level,'Cinebench R23 Multi Core sonucu|Cinebench R23 Multi Core result|Результат Cinebench R23 Multi Core',
        `${multi} puan; kayıtlı yaklaşık referans ${REF[key]} puanın %${pct}’i. Bu referans kesin standart değildir; test süresi, soğutma, güç profili, BIOS ve arka plan yükü sonucu değiştirir.|${multi} points; ${pct}% of the stored rough reference ${REF[key]}. This is not a fixed standard; duration, cooling, power profile, BIOS and background load affect the result.|${multi} баллов; ${pct}% от ориентировочного значения ${REF[key]}. Это не строгий стандарт: на результат влияют длительность, охлаждение, питание, BIOS и фоновые процессы.`,
        ...(level?['Aynı Cinebench sürümü, test süresi ve benzer güç/soğutma koşullarıyla tekrar ölç; CPU Package Power ve Effective Clock değerlerini de karşılaştır.|Retest with the same Cinebench version, duration and comparable power/cooling; also compare CPU Package Power and Effective Clock.|Повторите тест с той же версией Cinebench, длительностью и сопоставимыми условиями; сравните CPU Package Power и Effective Clock.']:[]));
    } else if (multi>0) {
      add(1,'CPU referansı bulunamadı|No CPU reference available|Нет ориентира для CPU',`${multi} puan kaydedildi. Bu işlemci modeli için Lighter veritabanında doğrulanmış referans yok; yalnızca aynı model ve aynı test koşullarıyla karşılaştır.|${multi} points recorded. Lighter has no validated reference for this CPU; compare only with the same model and test conditions.|Записано ${multi} баллов. У Lighter нет проверенного ориентира для этой модели; сравнивайте только с той же моделью и условиями.`);
    }
    if (single>0) add(0,'Cinebench R23 Single Core sonucu|Cinebench R23 Single Core result|Результат Cinebench R23 Single Core',`${single} puan kaydedildi. Aynı işlemci modeli, test sürümü ve arka plan koşullarıyla karşılaştır.|${single} points recorded. Compare with the same CPU model, test version and background conditions.|Записано ${single} баллов. Сравнивайте с той же моделью CPU, версией теста и фоновыми условиями.`);
    if (temp>0) add(0,'CPU sıcaklığı kaydedildi|CPU temperature recorded|Температура CPU записана',`${temp} °C. Bu değer tek başına sorun veya yeterli soğutma kanıtı değildir. İşlemci modelinin üretici tarafından belirtilen sıcaklık sınırı, kullanılan sensör ve test sırasındaki davranışla birlikte değerlendirilmelidir.|${temp} °C. This value alone does not prove a fault or adequate cooling. Interpret it with the CPU maker’s temperature limit, sensor type and behaviour during the test.|${temp} °C. Само по себе это значение не доказывает неисправность или достаточность охлаждения. Учитывайте предел производителя, тип датчика и поведение во время теста.`);
    if (throttled) add(2,'CPU Thermal Throttling bildirildi|CPU thermal throttling reported|Сообщён Thermal Throttling CPU','HWiNFO test sırasında termal sınırlama bildirdi. Bu, işlemcinin ilgili koşullarda sıcaklık/limit yönetimine girdiğini gösterir; nedenini tek başına belirlemez.|HWiNFO reported thermal throttling during the test. This shows the CPU reached a thermal/limit-management condition, but does not identify the cause by itself.|HWiNFO сообщил о термальном ограничении во время теста. Это указывает на срабатывание ограничения, но само по себе не определяет причину.','Soğutucu montajını, fan/pompa çalışmasını, hava akışını ve işlemci üreticisinin sıcaklık/güç sınırlarını incele.|Check cooler mounting, fan/pump operation, airflow and the CPU maker’s thermal/power limits.|Проверьте установку кулера, вентиляторы/помпу, воздушный поток и пределы производителя.');
    else if (throttleKnown) add(0,'CPU Thermal Throttling bildirilmedi|No CPU thermal throttling reported|Thermal Throttling CPU не обнаружен','Girilen HWiNFO verisine göre test sırasında Thermal Throttling bildirilmedi.|Based on the HWiNFO value entered, no thermal throttling was reported during the test.|По введённым данным HWiNFO термальное ограничение во время теста не отмечено.');
    else if (present('throttle')) add(1,'CPU sınırlama durumu belirsiz|CPU limit status unknown|Состояние ограничений CPU неизвестно','Thermal Throttling alanı Evet/Hayır olarak girilmedi. HWiNFO sensöründen tekrar kontrol et.|Thermal Throttling was not entered as Yes/No. Check the HWiNFO sensor again.|Поле Thermal Throttling не заполнено ответом Да/Нет. Проверьте датчик HWiNFO.');
    if (/i[3579]-1[34]\d{3}/i.test(model)) add(1,'Intel 13./14. nesil BIOS kontrolü|Intel 13th/14th Gen BIOS check|Проверка BIOS Intel 13/14-го поколения','Bu işlemci ailesinde anakart üreticisinin güncel BIOS sürümünü ve Intel varsayılan güç profillerini kontrol etmek faydalı olabilir.|For this CPU family, check the motherboard maker’s current BIOS and Intel default power settings.|Для этого семейства CPU полезно проверить актуальный BIOS платы и настройки питания Intel по умолчанию.','BIOS güncellemesini yalnızca tam anakart modeli ve üretici yönergeleri doğrulandıktan sonra değerlendir.|Consider a BIOS update only after verifying the exact motherboard model and maker instructions.|Рассматривайте обновление BIOS только после проверки точной модели платы и инструкций производителя.');
  }

  if (c==='gpu') {
    const furmark=num('fm'), furmarkMode=String(v.fmMode??'').trim(), mins=num('mins'), markScore=num('markScore'), markTest=String(v.markTest??'').trim(), temp=num('temp'), hot=num('hot'), vram=num('vram'), fan=num('fan'), throttled=yes('throttle'), throttleKnown=yes('throttle')||no('throttle');
    if (present('fmMode')) add(0,'FurMark 2 test bilgisi|FurMark 2 test details|Параметры теста FurMark 2',`Test modu/preseti: ${furmarkMode}. Sonuçları aynı GPU modeli, FurMark sürümü, çözünürlük ve test moduyla karşılaştır.|Test mode/preset: ${furmarkMode}. Compare only with the same GPU model, FurMark version, resolution and test mode.|Режим/пресет: ${furmarkMode}. Сравнивайте только с той же моделью GPU, версией FurMark, разрешением и режимом теста.`);
    if (mins>0) add(0,'FurMark test süresi|FurMark test duration|Длительность теста FurMark',`${mins} dakika kaydedildi. Bu süre tek başına kararlılık garantisi değildir; test sonucu sensörler ve olası hatalarla birlikte değerlendirilmelidir.|${mins} minutes recorded. Duration alone does not prove stability; interpret it with sensor data and any reported errors.|Записано ${mins} минут. Одна длительность не гарантирует стабильность; оценивайте её вместе с датчиками и зарегистрированными ошибками.`);
    if (furmark>0) add(0,'FurMark 2 benchmark sonucu|FurMark 2 benchmark result|Результат benchmark FurMark 2',`${furmark} puan kaydedildi. Yalnızca aynı GPU modeli, FurMark sürümü, test modu, çözünürlük ve ayarlarla karşılaştır. Bu puan farklı modlardaki stres testleriyle kıyaslanamaz.|${furmark} points recorded. Compare only with the same GPU model, FurMark version, test mode, resolution and settings. Scores from different stress-test modes are not comparable.|Записано ${furmark} баллов. Сравнивайте только с той же моделью GPU, версией FurMark, режимом, разрешением и настройками. Баллы разных режимов стресс-теста несопоставимы.`);
    if (markTest) add(0,'3DMark Demo test bilgisi|3DMark Demo test details|Данные теста 3DMark Demo',`Seçilen test: ${markTest}. Sonuçları yalnızca aynı 3DMark testi, sürümü, çözünürlük ve ayarlarla karşılaştır.|Selected test: ${markTest}. Compare only with the same 3DMark test, version, resolution and settings.|Выбранный тест: ${markTest}. Сравнивайте только с тем же тестом 3DMark, версией, разрешением и настройками.`);
    if (markScore>0) add(0,'3DMark Demo GPU performans sonucu|3DMark Demo GPU performance result|Результат GPU в 3DMark Demo',`${markScore} puan kaydedildi. Time Spy veya Fire Strike gibi testlerde GPU Graphics Score alanını kullan; toplam 3DMark puanını GPU puanıyla karıştırma. Sonuçları aynı test, GPU modeli, sürücü ve ayarlarla karşılaştır.|${markScore} points recorded. For tests such as Time Spy or Fire Strike, use the GPU Graphics Score; do not confuse the overall 3DMark score with the GPU score. Compare using the same test, GPU model, driver and settings.|Записано ${markScore} баллов. В тестах Time Spy или Fire Strike используйте GPU Graphics Score; не путайте общий балл 3DMark с оценкой GPU. Сравнивайте при том же тесте, модели GPU, драйвере и настройках.`);
    if (temp>0) add(0,'GPU sıcaklığı kaydedildi|GPU temperature recorded|Температура GPU записана',`${temp} °C. Core sıcaklığı kart modeline ve sensöre göre yorumlanmalıdır; tek bir evrensel eşik kullanılamaz.|${temp} °C. Interpret core temperature using the exact card model and sensor; there is no universal threshold.|${temp} °C. Температуру ядра нужно оценивать по конкретной модели и датчику; универсального порога нет.`);
    if (hot>0) add(0,'GPU Hot Spot kaydedildi|GPU hot spot recorded|Hot Spot GPU записан',`${hot} °C. Core–Hot Spot farkını kart üreticisinin teknik bilgileri, kart modeli ve yük koşullarıyla birlikte değerlendir.|${hot} °C. Interpret the core-to-hot-spot delta with the card maker’s specifications, exact model and load conditions.|${hot} °C. Оценивайте разницу Core–Hot Spot с учётом спецификации производителя, модели и нагрузки.`);
    if (vram>0) add(0,'VRAM sıcaklığı kaydedildi|VRAM temperature recorded|Температура VRAM записана',`${vram} °C. Sınırlar bellek türüne ve ekran kartı modeline göre değişir; üretici verisi olmadan otomatik sorun kararı verilmez.|${vram} °C. Limits vary by memory type and GPU model; do not automatically classify it as a problem without maker data.|${vram} °C. Пределы зависят от типа памяти и модели GPU; без данных производителя нельзя автоматически считать это проблемой.`);
    if (fan>=0 && present('fan')) add(0,'GPU fan bilgisi kaydedildi|GPU fan data recorded|Данные вентилятора GPU записаны',`Fan hızı %${fan}. Bu değer fan eğrisi, sıcaklık ve kartın soğutma tasarımıyla birlikte yorumlanmalıdır.|Fan speed ${fan}%. Interpret it with the fan curve, temperature and cooler design.|Скорость вентилятора ${fan}%. Оценивайте вместе с кривой, температурой и конструкцией охлаждения.`);
    if (throttled) add(2,'GPU Thermal Throttling bildirildi|GPU thermal throttling reported|Сообщён Thermal Throttling GPU','HWiNFO test sırasında termal sınırlama bildirdi. Sensörün adını ve limit nedenini incele.|HWiNFO reported thermal throttling during the test. Review the sensor name and limit reason.|HWiNFO сообщил о термальном ограничении. Проверьте имя датчика и причину лимита.','Fanların çalışmasını, kartın hava akışını ve üreticinin sıcaklık sınırlarını kontrol et. Güç limitini gelişigüzel düşürme.|Check fan operation, card airflow and maker temperature limits. Do not arbitrarily lower the power limit.|Проверьте вентиляторы, обдув карты и температурные пределы производителя. Не снижайте лимит мощности произвольно.');
    else if (throttleKnown) add(0,'GPU Thermal Throttling bildirilmedi|No GPU thermal throttling reported|Thermal Throttling GPU не обнаружен','Girilen HWiNFO verisine göre test sırasında termal sınırlama bildirilmedi.|Based on the HWiNFO value entered, no thermal throttling was reported during the test.|По введённым данным HWiNFO термальное ограничение во время теста не отмечено.');
    if (yes('artifacts')) add(2,'Görüntü hatası veya sürücü sıfırlanması bildirildi|Artifacts or driver reset reported|Сообщены артефакты или сброс драйвера','Test sırasında görüntü bozulması, donma veya sürücü sıfırlanması yaşandı. Bu tek başına GPU arızasını kanıtlamaz; ayar, sürücü, güç ve sıcaklık koşulları birlikte incelenmeli.|Artifacts, a freeze or a driver reset occurred. This alone does not prove GPU failure; settings, driver, power and temperature should be reviewed together.|Во время теста были артефакты, зависание или сброс драйвера. Это само по себе не доказывает отказ GPU; проверьте настройки, драйвер, питание и температуру.','Testi durdur; fabrika varsayılanı ayarlarda ve üretici sürücüsüyle yeniden değerlendir. Tekrarlarsa üretici tanılamasına/servise başvur.|Stop the test; reassess at stock settings with the maker’s driver. If it repeats, use vendor diagnostics or service.|Остановите тест; проверьте на заводских настройках с драйвером производителя. При повторении обратитесь к диагностике производителя/в сервис.');
    else if (present('artifacts')) add(0,'Görüntü hatası bildirilmedi|No artifacts reported|Артефакты не отмечены','Girilen bilgiye göre test sırasında görüntü hatası, donma veya sürücü sıfırlanması yaşanmadı.|Based on the entered information, no artifact, freeze or driver reset occurred during the test.|По введённым данным артефактов, зависания или сброса драйвера во время теста не было.');
  }

  if (c==='ram') {
    const speed=num('speed'), rated=num('rated'), errors=num('err'), mins=num('mins'), temp=num('temp');
    const read=num('read'), write=num('write'), copy=num('copy'), latency=num('latency');
    if (errors>0) add(2,'Bellek testinde hata bildirildi|Memory test error reported|Сообщена ошибка теста памяти',`${errors} hata girildi. Bu, test koşullarında bellek alt sisteminin hatasız çalışmadığını gösterir; tek başına arızalı modülü belirlemez.|${errors} errors were entered. Memory was not error-free under these conditions; this alone does not identify a faulty module.|Указано ошибок: ${errors}. Память не прошла тест без ошибок; это не определяет неисправный модуль.`, 'Önce varsayılan bellek ayarlarında tekrar test et; ardından modülleri, BIOS uyumluluğunu ve bellek kontrolcüsünü incele.|Retest at default memory settings first, then review modules, BIOS compatibility and the memory controller.|Сначала повторите тест на настройках памяти по умолчанию, затем проверьте модули, совместимость BIOS и контроллер памяти.');
    else if (mins>0) add(0,'Bellek kararlılık testi süresi|Memory stability-test duration|Длительность теста стабильности памяти',`${mins} dakika kaydedildi. Hata bildirilmemesi olumlu bir bulgudur ancak kısa/tek oturum tüm kullanım koşullarında kararlılığı garanti etmez.|${mins} minutes recorded. No reported errors is positive, but one session does not guarantee stability in every workload.|Записано ${mins} минут. Отсутствие ошибок — хороший признак, но один сеанс не гарантирует стабильность во всех нагрузках.`);
    const vals=[['Read',read,'MB/s'],['Write',write,'MB/s'],['Copy',copy,'MB/s'],['Latency',latency,'ns']].filter(x=>Number.isFinite(x[1])&&x[1]>0);
    if (vals.length) add(0,'RAM bant genişliği ve gecikme|RAM bandwidth and latency|Пропускная способность и задержка RAM',vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Sonuçları aynı platform, bellek hızı, zamanlama ve AIDA64 sürümüyle karşılaştır.|'+vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Compare on the same platform, memory speed, timings and AIDA64 version.|'+vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Сравнивайте на той же платформе, частоте, таймингах и версии AIDA64.');
    if (speed>0 && rated>0) {
      const pct=Math.round(speed/rated*100);
      add(pct<90?1:0,'RAM çalışma hızı|RAM operating speed|Рабочая скорость RAM',`${speed} MT/s girildi; kitin ilan edilen hızı ${rated} MT/s (%${pct}). İlan edilen profil hızı her CPU/anakart kombinasyonunda garanti değildir.|${speed} MT/s entered; the kit’s rated profile is ${rated} MT/s (${pct}%). The rated profile is not guaranteed on every CPU/motherboard combination.|Указано ${speed} MT/s; заявленный профиль комплекта — ${rated} MT/s (${pct}%). Он не гарантируется для каждой комбинации CPU и платы.`,...(pct<90?['BIOS’ta XMP/EXPO durumunu, anakart QVL listesini ve işlemci bellek denetleyicisi desteğini kontrol et. Profili açmadan önce kararlılığı değerlendir.|Check XMP/EXPO, the motherboard QVL and CPU memory-controller support. Consider stability before enabling a profile.|Проверьте XMP/EXPO, список QVL платы и поддержку контроллера памяти CPU. Перед включением профиля оцените стабильность.']:[]));
    }
    if (temp>0) add(0,'CPU sıcaklığı RAM testi sırasında kaydedildi|CPU temperature recorded during RAM test|Температура CPU во время теста RAM',`${temp} °C. Bu CPU sensör değeridir; RAM modül sıcaklığıyla karıştırma. DIMM sensörü varsa ayrıca kaydet.|${temp} °C. This is a CPU sensor value, not RAM-module temperature. Record DIMM temperature separately if available.|${temp} °C. Это датчик CPU, а не модулей RAM. При наличии отдельно запишите температуру DIMM.`);
  }

  if (c==='ssd') {
    const status=String(v.status??'').trim().toLocaleLowerCase('tr').normalize('NFD').replace(/[\u0300-\u036f]/g,''), health=num('health'), temp=num('temp'), read=num('read'), write=num('write');
    if (/(kotu|kritik|bad|poor|unhealthy)/i.test(status)) add(2,'SMART sağlık uyarısı|SMART health warning|Предупреждение SMART','Disk aracı kötü/kritik durum bildiriyor. Önemli dosyaları hemen yedekle ve disk üreticisinin tanılama aracını kullan.|The drive utility reports a bad/critical state. Back up important files and use the drive maker’s diagnostic utility.|Утилита сообщает о плохом/критическом состоянии. Создайте резервную копию и запустите диагностику производителя.');
    else if (/(dikkat|uyari|caution|warning)/i.test(status)) add(1,'SMART dikkat uyarısı|SMART caution warning|Предупреждение SMART','Disk aracı dikkat/uyarı durumu bildiriyor. Hangi SMART özniteliğinin uyarı verdiğini ve üretici açıklamasını incele.|The drive utility reports a caution state. Review the SMART attribute and vendor explanation that triggered it.|Утилита сообщает предупреждение. Проверьте атрибут SMART и пояснение производителя.','Önemli verilerini yedekle.|Back up important data.|Сделайте резервную копию важных данных.');
    else if (/(iyi|good|healthy|ok)/i.test(status)) add(0,'SMART durumu iyi olarak raporlandı|SMART status reported as good|SMART сообщает о хорошем состоянии','Bu, aracın mevcut sağlık değerlendirmesidir; düzenli yedeklemenin yerini tutmaz.|This is the utility’s current health assessment; it does not replace regular backups.|Это текущая оценка утилиты; она не заменяет резервное копирование.');
    if (health>=0 && present('health')) add(0,'Kalan sağlık/ömür değeri kaydedildi|Remaining health/life value recorded|Записан остаточный ресурс',`%${health} girildi. Yalnızca CrystalDiskInfo veya üretici aracı açıkça kalan sağlık/ömür yüzdesi gösteriyorsa bu alanı kullan. NVMe “Percentage Used” kalan ömür yüzdesiyle aynı değildir.|${health}% entered. Use this only when the tool explicitly reports remaining health/life. NVMe “Percentage Used” is not the same as remaining life.|Введено ${health}%. Используйте это поле только для явно указанного остаточного ресурса. NVMe “Percentage Used” — не то же самое, что оставшийся ресурс.`);
    if (temp>0) add(0,'Disk sıcaklığı kaydedildi|Drive temperature recorded|Температура накопителя записана',`${temp} °C. Sıcaklık sınırları sürücü modeline ve sensöre göre değişir; üretici teknik verisiyle karşılaştır.|${temp} °C. Temperature limits vary by drive model and sensor; compare with maker specifications.|${temp} °C. Температурные пределы зависят от модели и датчика; сравните со спецификацией производителя.`);
    const nm=(v.name||'SSD').trim();
    for (const [got,rated,label] of [[read,num('rread'),'Okuma'],[write,num('rwrite'),'Yazma']]) {
      if (!(got>0)) continue;
      if (!(rated>0)) add(0,`${label} hızı kaydedildi|${label} speed recorded|Записана скорость ${label.toLowerCase()}`,`${got} MB/s. Katalog hızı girilmedi; karşılaştırma yapılmadı.|${got} MB/s. No rated speed was entered, so no comparison was made.|${got} МБ/с. Паспортная скорость не введена; сравнение не выполнено.`);
      else {
        const pct=Math.round(got/rated*100);
        add(pct<65?1:0,'Katalog hızına göre yaklaşık karşılaştırma|Approximate comparison with rated speed|Приблизительное сравнение с паспортной скоростью',`${nm}: ${got} MB/s; girilen katalog değeri ${rated} MB/s (%${pct}). Bu oran arıza teşhisi değildir; test profili, kuyruk derinliği, doluluk, sıcaklık, önbellek ve güç yönetimi sonucu etkiler.|${nm}: ${got} MB/s; entered rated value ${rated} MB/s (${pct}%). This ratio is not a fault diagnosis; profile, queue depth, fill level, temperature, cache and power management affect results.|${nm}: ${got} МБ/с; указано ${rated} МБ/с (${pct}%). Это не диагностика неисправности: влияют профиль, очередь, заполнение, температура, кэш и питание.`,...(pct<65?['Aynı test profili ve disk koşullarında tekrar ölç; üreticinin katalog hızının hangi koşullarda alındığını doğrula.|Retest with the same profile and drive conditions; verify the conditions used for the maker’s rated speed.|Повторите тест с тем же профилем и условиями; проверьте условия измерения паспортной скорости.']:[]));
      }
    }
  }
  if (!out.length) add(1,'Veri girilmedi|No data entered|Нет данных','Analiz için önceki adımda en az bir değer gir.|Enter at least one value in the previous step.|Введите хотя бы одно значение.');
  return out.sort((a,b)=>b.l-a.l);
}
class Component extends DCLogic {
state = { lang:'tr', dark:true, cat:-1, n:0, q:'', ap:{}, tag:'', modal:-1, page:'opt', g:-1, open:true, rp:true, menu:'', on:{} };
renderVals() {
const V = this.base(), s = this.state, q = s.q.trim(); if (!q) return {...V, searching:false};
const li = ['tr','en','ru'].indexOf(s.lang), low = x => String(x).toLocaleLowerCase(s.lang), has = (...a) => low(a.join(' ')).includes(low(q));
const go = o => () => this.setState({q:'', ...o, n:s.n+1});
const found = [
...V.groups.flatMap(g => g.items.map(r => ({t:r.t, where:V.optName+' · '+g.name, box:true, on:r.on, toggle:r.toggle, open:go({page:'opt'})}))),
...V.appGroups.flatMap(g => g.items.map(r => ({t:r.t, where:V.aName+' · '+g.name, box:true, on:r.on, toggle:r.toggle, open:go({page:'apps'})}))),
...V.guides.map((r,i) => ({...r, i})).filter(r => has(r.t,r.d)).map(r => ({t:r.t, where:V.gName, open:go({page:'guide', g:r.i})})),
...V.stApps.filter(a => has(a.name,a.pub)).map(a => ({t:a.name, where:V.stT, open:go({page:'start'})})),
...V.sys.flatMap(c => c.rows.filter(r => !c.manage && has(c.name,r.k,r.v)).map(r => ({t:r.k+': '+r.v, where:V.sName+' · '+c.name, open:go({page:'sys', scan:2})})))
];
return {...V, searching:true, isOpt:false, isApps:false, isGuide:false, isSys:false, isStart:false, isBench:false, found, none:!found.length,
foundT:found.length+[' sonuç',' results',' результатов'][li], noneT:['Sonuç bulunamadı.','Nothing found.','Ничего не найдено.'][li], openT:['Git','Open','Открыть'][li]};
}
base() {
const s = this.state, u = U[s.lang], li = ['tr','en','ru'].indexOf(s.lang), X = XT[li];
const sel = a => a ? {bg:'var(--ac)', fg:'var(--on)'} : {bg:'transparent', fg:'var(--fg)'};
const go = o => this.setState({q:'', ...o, n:s.n+1});
const groups = G.map(([name,list],gi) => ({gi, name:name.split('|')[li], items:list.map((x,i) => { const p = x.split('|'), k = gi+'-'+i; return {t:p[li], perm:IRR.includes(p[0]), permT:['Geri alınamaz','Can’t be undone','Нельзя отменить'][li], d:p[3].split('~')[li], color:p[4]==='a'?'var(--warn)':'var(--fg)', on:!!s.on[k], toggle:() => this.setState({on:pick(s.on,k)})}; }).filter(r => r.t.toLocaleLowerCase(s.lang).includes(s.q.toLocaleLowerCase(s.lang)))})).filter(g => (s.cat<0 || g.gi===s.cat) && g.items.length);
const all = G.flatMap(([,list],gi) => list.map((x,i) => { const p = x.split('|'); return {k:gi+'-'+i, tr:p[0], t:p[li], risk:p[4]==='a'||IRR.includes(p[0]), flag:p[4]}; }));
const inP = (x,i) => SETS[i].includes(x.tr);
const M = s.modal<0 ? null : {add:all.filter(x => inP(x,s.modal) && !s.on[x.k]), del:all.filter(x => !inP(x,s.modal) && s.on[x.k]), risk:all.filter(x => inP(x,s.modal) && x.risk)};
const W = [['Eklenecekler','Kaldırılacak seçimler','Dikkat: aşağıdaki işlemler sorun çıkarabilir','Silinen dosyalar ve kaldırılan uygulamalar geri yükleme noktasıyla geri gelmeyebilir.','Onaylıyorum','Vazgeç','Değişiklik yok','Seçimi temizle'],
['Will be added','Will be deselected','Caution: these can cause problems','Deleted files and removed apps may not come back with a restore point.','I approve','Cancel','No changes','Clear selection'],
['Будет добавлено','Будет снято','Внимание: возможны проблемы','Удалённые файлы и приложения могут не восстановиться из точки восстановления.','Подтверждаю','Отмена','Нет изменений','Сбросить']][li];
const svg = b => 'data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 30 20">'+b+'</svg>');
const F = { tr:svg('<path fill="#e30a17" d="M0 0h30v20H0z"/><circle cx="11" cy="10" r="5" fill="#fff"/><circle cx="12.3" cy="10" r="4" fill="#e30a17"/><path fill="#fff" d="M15 10l5-1.6-3 4.1V7.5l3 4.1z"/>'),
en:svg('<path fill="#012169" d="M0 0h30v20H0z"/><path stroke="#fff" stroke-width="4" d="M0 0l30 20M30 0L0 20"/><path stroke="#c8102e" stroke-width="1.6" d="M0 0l30 20M30 0L0 20"/><path stroke="#fff" stroke-width="7" d="M15 0v20M0 10h30"/><path stroke="#c8102e" stroke-width="4" d="M15 0v20M0 10h30"/>'),
ru:svg('<path fill="#fff" d="M0 0h30v7H0z"/><path fill="#0039a6" d="M0 7h30v6H0z"/><path fill="#d52b1e" d="M0 13h30v7H0z"/>') };
const moon = svg('<path fill="#4cc2ff" d="M17 2a8 8 0 1 0 6 13 7 7 0 0 1-6-13z"/>'), sun = svg('<g stroke="#e8a400" stroke-width="2"><circle cx="15" cy="10" r="4" fill="#e8a400"/><path d="M15 1v3M15 16v3M6 10h3M21 10h3M9 4l2 2M19 14l2 2M21 4l-2 2M11 14l-2 2"/></g>');
const tog = m => () => this.setState({menu:s.menu===m?'':m});
const sa = s.sa||{};
const stRows = [...ST].sort((a,b) => b[2]-a[2] || b[4]-a[4]).map(([name,pub,imp,cpu,ram]) => { const a = sa[name]||{}; const set = v => () => this.setState({sa:{...sa,[name]:{...a,...v}}});
return {name, pub, l:name[0], impact:[['Düşük','Low','Низкое'],['Orta','Medium','Среднее'],['Yüksek','High','Высокое']][imp-1][li], ic:['var(--mut)','var(--hd)','var(--warn)'][imp-1], cpu:a.stop?'0%':cpu+'%', ram:a.stop?'0 MB':ram+' MB',
status:a.stop?['Durduruldu','Stopped','Остановлено'][li]:a.eco?['Güç tasarrufunda','Efficiency mode','Экономия энергии'][li]:['Çalışıyor','Running','Работает'][li],
stopT:a.stop?['Başlat','Start','Запустить'][li]:['Durdur','Stop','Остановить'][li], stop:set({stop:!a.stop, eco:false}),
ecoT:a.eco?['Tasarrufu kapat','Turn saving off','Выкл. экономию'][li]:['Güç tasarrufu','Power saving','Экономия'][li], eco:set({eco:!a.eco}), canEco:!a.stop && name!=='Windows Güvenliği', canStop:name!=='Windows Güvenliği'}; });
return { theme:s.dark?'dark':'light', langIcon:F[s.lang], themeIcon:s.dark?moon:sun, langToggle:tog('lang'), themeToggle:tog('theme'), langOpen:s.menu==='lang', themeOpen:s.menu==='theme',
themes:[true,false].map(d => ({name:d?u[5]:u[4], icon:d?moon:sun, ...sel(d===s.dark), pick:() => this.setState({dark:d, menu:''})})),
isOpt:s.page==='opt', isGuide:s.page==='guide', goOpt:() => go({page:'opt'}), goGuide:() => go({page:'guide'}),
optBg:sel(s.page==='opt').bg, optFg:sel(s.page==='opt').fg, gBg:sel(s.page==='guide').bg, gFg:sel(s.page==='guide').fg, gName:['Rehberler','Guides','Руководства'][li],
videos:VID.map(([id,title,ch],i) => ({name:title||'Video '+(i+1)+' · başlık bekleniyor', ch:ch||'YouTube', hue:'hsl('+(200+i*17)+' 55% 30%)', bd:s.vid===i?'var(--ac)':'var(--line)', pick:() => this.setState({vid:s.vid===i?null:i})})),
vOpen:s.vid!=null, vName:s.vid!=null ? VID[s.vid][1]||'Video '+(s.vid+1) : '', vUrl:s.vid!=null ? 'https://www.youtube.com/watch?v='+VID[s.vid][0] : '',
vSum:s.vid!=null ? (VID[s.vid][3].length ? VID[s.vid][3] : ['Bu videonun özeti henüz eklenmedi.']) : [],
written:['Yazılı rehberler','Written guides','Текстовые гайды'][li],
vT:['Videoyu izle','Watch video','Смотреть видео'][li], vNo:['Video bağlantısı eklenecek','Video link to be added','Видео будет добавлено'][li],
guides:R[s.lang].map(([t,d],i) => ({t, d, video:VIDEOS[i]||'', noVideo:!VIDEOS[i], open:s.g===i, toggle:() => this.setState({g:s.g===i?-1:i})})),
isApps:s.page==='apps', goApps:() => go({page:'apps'}), aBg:sel(s.page==='apps').bg, aFg:sel(s.page==='apps').fg, aName:['Uygulamalar','Apps','Приложения'][li],
appGroups:APPS.map(([n,list],gi) => ({name:n.split('|')[li], items:list.filter(x => x[0].toLowerCase().includes(s.q.toLowerCase()) && (!s.tag || (META[x[0]]||[''])[0].includes(s.tag))).map(([t,d]) => { const [tg='',c='',ar=''] = META[t]||[];
const T = [...tg].map(k => TAG[k][li]).join(' · ') || X[0];
return {t, os:tg.includes('O'), bd:s.ap[t]?'var(--ac)':'var(--line)', bg:s.ap[t]?'rgba(0,120,212,.28)':'var(--card)', l:t.replace('.','')[0], hue:'hsl('+(gi*37+200)%360+' 60% 42%)', tags:T, d:d.split('/')[li], lic:X[1]+': '+(c?X[{y:2,k:3,p:4}[c]]:X[0]), arch:ar==='a'?'x64 · ARM64':'ARM64: '+X[0], on:!!s.ap[t], toggle:() => this.setState({ap:{...s.ap,[t]:!s.ap[t]}})}; })})).filter(g => g.items.length).map(g => { const shut = !!(s.fold||{})[g.name]; return {...g, shown:shut?[]:g.items, sign:shut?'+':'−', fold:() => this.setState({fold:{...(s.fold||{}),[g.name]:!shut}})}; }),
chips:['',...Object.keys(TAG)].map(k => ({name:k?TAG[k][li]:u[0], ...sel(s.tag===k), pick:() => go({tag:k})})),
updateT:['Güncelle','Update','Обновить'][li]+' ('+Object.values(s.ap).filter(Boolean).length+')', update:() => this.setState({upd:true}), umsg:s.upd?['Taslakta güncelleme yapılmaz; PowerShell sürümünde seçilenler güncellenecek.','No real update in this draft; the PowerShell version will update the selection.','В макете обновления нет; это сделает версия PowerShell.'][li]:'',
appClear:() => this.setState({ap:{}}), install:['İndir','Install','Установить'][li]+' ('+Object.values(s.ap).filter(Boolean).length+')',
isSys:s.page==='sys', goSys:() => go({page:'sys'}), sBg:sel(s.page==='sys'||s.page==='start').bg, sFg:sel(s.page==='sys'||s.page==='start').fg, sName:['Sistem','System','Система'][li],
sysT:['Sistem Analizi','System analysis','Анализ системы'][li], sysSub:['Donanım ve Windows bilgileri bu bilgisayardan taranır. Bazı sensörler için ek araç gerekebilir.','Hardware and Windows information is read from this PC. Some sensors may require an additional tool.','Сведения о железе и Windows считываются с этого ПК. Для некоторых датчиков может понадобиться дополнительная программа.'][li],
scanT:['Analizi başlat','Run analysis','Начать анализ'][li], wait:['Bilgisayar inceleniyor…','Checking your PC…','Проверяем компьютер…'][li], scanning:s.scan===1, done:s.scan===2,
scan:() => { if (s.scan===1) return; this.setState({scan:1}); setTimeout(() => this.setState({scan:2}), 1600); },
recT:['Sisteminiz için Standart ön ayarını öneriyoruz','We recommend the Standard preset for your system','Для вашей системы советуем набор «Стандарт»'][li],
recD:['Günlük kullanım için dengeli; uygulamadan önce değişiklikleri görüp onaylarsınız.','Balanced for daily use; you review and approve the changes first.','Подходит для повседневной работы; изменения сначала нужно подтвердить.'][li],
useT:['Ön ayarı uygula','Apply preset','Применить набор'][li], useRec:() => this.setState({modal:1, menu:''}),
stats:STATS.map(([k,v]) => ({k:k.split('|')[li], v})),
stApps:stRows, isStart:s.page==='start', back:() => go({page:'sys'}), backT:['Geri','Back','Назад'][li], stT:['Başlangıç uygulamaları','Startup apps','Автозагрузка'][li],
stSum:stRows.length+['  uygulama · etkisi büyükten küçüğe','  apps · highest impact first','  приложений · по убыванию влияния'][li],
stH:[['Uygulama','App','Приложение'],['Etki','Impact','Влияние'],['CPU'],['RAM'],['Durum','Status','Состояние']].map(h => h[li]||h[0]),
sys:SYS.map(([n,rows]) => n.startsWith('Başlangıç') ? {name:n.split('|')[li], manage:() => go({page:'start'}), manageT:['Yönet','Manage','Управлять'][li], rows:stRows.slice(0,4).map(a => ({k:a.name, v:a.impact+' · '+a.status}))} : ({name:n.split('|')[li], rows:rows.map(([k,v]) => ({k:k.split('|')[li]||k, v:v.split('|')[li]||v}))})),
...(() => {
const T = (...a) => a[li], b = s.bm||{c:'cpu', step:0, v:{}, fx:'bench-fade-b'}, set = o => this.setState({bm:{...b, msg:'', ...o}}), stageSet = o => set({...o, fx:b.fx==='bench-fade-a'?'bench-fade-b':'bench-fade-a'}), B = BM[b.c];
const pickd = (b.sel||{})[b.c]||{}, src = b.c==='gpu'?GPUS:CPUS, sock = pickd.sock||Object.keys(src)[0], models = b.c==='gpu' ? src[sock].map(g => g[0]) : src[sock].flatMap(([p,l]) => l.split(' ').map(x => p+x.replace('_',' ')));
const vals = b.v[b.c]||{}, L = ['İyi|Good|Хорошо','Dikkat|Caution|Внимание','Sorun|Problem|Проблема'];
return { isBench:s.page==='bench', goBench:() => go({page:'bench'}), bBg:sel(s.page==='bench').bg, bFg:sel(s.page==='bench').fg, bName:'Benchmark',
parts:Object.keys(BM).map(k => ({name:BM[k].n, ...sel(k===b.c), ...(k===b.c?{}:{bg:'var(--card)'}), on:k===b.c, time:BM[k].min+T(' dk',' min',' мин'), icon:{cpu:'M6 6h12v12H6zM10 10h4v4h-4zM9 2v4M15 2v4M9 18v4M15 18v4M2 9h4M2 15h4M18 9h4M18 15h4',gpu:'M2 4v17M2 7h19v10H2M15 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6M6 10h4M6 14h4M6 17v3h8v-3',ram:'M3 7h18v9H3zM7 10v3M11 10v3M15 10v3M6 16v3M10 16v3M14 16v3M18 16v3',ssd:'M5 3h14v18H5zM8 7h8v6H8zM8 17h.01M12 17h4'}[k], pick:() => { if (k===b.c) return; stageSet({c:k, step:0, open:''}); }})),
steps:[T('1 · Hazırlık','1 · Setup','1 · Подготовка'),T('2 · Test','2 · Test','2 · Тест'),T('3 · Sonuçlar','3 · Results','3 · Результаты'),T('4 · Analiz','4 · Analysis','4 · Анализ')].map((name,i) => ({name:name.slice(4), n:i<b.step?'✓':i+1, c:i<=b.step?'var(--ac)':'var(--line)', bg:i<=b.step?'var(--ac)':'var(--solid)', fg:i<=b.step?'var(--on)':'var(--mut)'})),
s0:b.step===0, s1:b.step===1, s2:b.step===2, s3:b.step===3, benchFx:b.fx==='bench-fade-b'?'bench-fade-b':'bench-fade-a', showPrev:b.step>0, isCpu:b.c==='cpu'||b.c==='gpu', isSsd:b.c==='ssd', isRam:b.c==='ram',
introEyebrow:b.c==='cpu'?T('İŞLEMCİ TESTİ','CPU TEST','ТЕСТ CPU'):b.c==='gpu'?T('EKRAN KARTI TESTİ','GPU TEST','ТЕСТ GPU'):b.c==='ram'?T('BELLEK TESTİ','MEMORY TEST','ТЕСТ ПАМЯТИ'):T('DEPOLAMA TESTİ','STORAGE TEST','ТЕСТ НАКОПИТЕЛЯ'),
introDesc:b.c==='cpu'?T('Soket ve tam işlemci modelini seçin. Lighter, Cinebench R23 sonuçlarını aynı işlemci modeline ait referanslarla değerlendirsin.','Choose the socket and exact processor model. Lighter will compare Cinebench R23 results with references for that processor.','Выберите сокет и точную модель процессора. Lighter сравнит Cinebench R23 с результатами для этой модели.'):b.c==='gpu'?T('Üretici ve ekran kartı modelini seçin. FurMark sıcaklık ve kararlılık kontrolü için; 3DMark Demo ise isteğe bağlı grafik performansı ölçümü içindir.','Choose the vendor and GPU model. FurMark checks thermals and stability; 3DMark Demo is an optional graphics-performance test.','Выберите производителя и модель GPU. FurMark проверяет температуру и стабильность, а 3DMark Demo — дополнительный тест графической производительности.'):b.c==='ram'?T('Test öncesinde çalışan bellek hızınızı ve XMP/EXPO durumunu not edin. Hız ölçümü ile kararlılık testinin farklı amaçları olduğunu unutmayın.','Before testing, note the current memory speed and XMP/EXPO status. Performance and stability tests serve different purposes.','Перед тестом запишите текущую скорость памяти и состояние XMP/EXPO. Тест скорости и проверка стабильности решают разные задачи.'):T('Disk modelini ve üreticinin belirttiği sıralı okuma/yazma hızlarını girin. Sonuçlar, aynı test profili ve benzer koşullarla değerlendirilir.','Enter the drive model and the manufacturer’s rated sequential read/write speeds. Results should be compared under the same profile and similar conditions.','Введите модель накопителя и заявленные производителем скорости последовательного чтения/записи. Сравнивайте результаты при одинаковом профиле и похожих условиях.'),
ramPerfTitle:T('Performans ölçümü · AIDA64','Performance · AIDA64','Производительность · AIDA64'),ramPerfDesc:T('Read, Write, Copy ve Latency değerlerini kaydedin. Bunlar bellek bant genişliği ve gecikmesini gösterir.','Record Read, Write, Copy and Latency. These describe memory bandwidth and latency.','Запишите Read, Write, Copy и Latency. Они показывают пропускную способность и задержку памяти.'),ramStabilityTitle:T('Kararlılık kontrolü · Prime95','Stability check · Prime95','Стабильность · Prime95'),ramStabilityDesc:T('Blend testi hız benchmarkı değildir; CPU’yu da yükler. Hata sayısını ve test süresini ayrı kaydedin.','Blend is not a speed benchmark and also loads the CPU. Record errors and duration separately.','Blend — не тест скорости и также нагружает CPU. Записывайте ошибки и длительность отдельно.'),
 socks:Object.keys(b.c==='gpu'?GPUS:CPUS), sock, models, model:pickd.model||'', choose:b.c==='gpu'?T('Ekran kartı modelinizi seçin','Choose your graphics card model','Выберите модель видеокарты'):T('İşlemci modelinizi seçin','Choose your processor model','Выберите модель процессора'),
spec:[['name',T('SSD modeli','SSD model','Модель SSD')],['rread',T('Katalog sıralı okuma hızı (MB/s)','Rated sequential read (MB/s)','Паспортное последовательное чтение (МБ/с)')],['rwrite',T('Katalog sıralı yazma hızı (MB/s)','Rated sequential write (MB/s)','Паспортная последовательная запись (МБ/с)')]].map(([k,name]) => ({name, v:vals[k]||'', set:e => set({v:{...b.v,[b.c]:{...vals,[k]:e.target.value}}})})),
specHeading:T('Sürücü bilgileri','Drive details','Сведения о накопителе'), specT:T('Modeli ve üreticinin teknik sayfasında belirtilen sıralı okuma/yazma hızlarını girin. Bu değerler karşılaştırma içindir; farklı test profilleri birebir karşılaştırılamaz.','Enter the model and the sequential read/write speeds listed by the manufacturer. These are comparison references; different test profiles are not directly comparable.','Введите модель и заявленные производителем скорости последовательного чтения/записи. Это ориентиры; разные профили тестирования напрямую несопоставимы.'),
sockT:b.c==='gpu'?T('Ekran kartı üreticisi','Graphics card vendor','Производитель видеокарты'):T('İşlemci soketi / ailesi','Processor socket / family','Сокет / семейство процессора'), modelT:b.c==='gpu'?T('Ekran kartı modeli','Graphics card model','Модель видеокарты'):T('İşlemci modeli','Processor model','Модель процессора'), sockHelp:b.c==='gpu'?T('Önce ekran kartınızın üreticisini seçin.','First choose your graphics card vendor.','Сначала выберите производителя видеокарты.'):T('İşlemcinizin kullandığı soket veya platformu seçin.','Choose the socket or platform used by your processor.','Выберите сокет или платформу процессора.'), modelHelp:b.c==='gpu'?T('Tam model seçimi, test sonuçlarının doğru ekran kartıyla karşılaştırılmasını sağlar.','Selecting the exact model keeps benchmark comparisons relevant.','Точная модель позволяет корректно сравнивать результаты теста.'):T('Tam model seçimi, Cinebench referanslarının doğru işlemciyle eşleşmesini sağlar.','Selecting the exact model matches the correct Cinebench references.','Точная модель позволяет подобрать правильные результаты Cinebench.'),
sockOpen:b.open==='sock', modelOpen:b.open==='model', sockArrow:b.open==='sock'?'▴':'▾', modelArrow:b.open==='model'?'▴':'▾', modelLabel:pickd.model||(b.c==='gpu'?T('Ekran kartı modelinizi seçin','Choose your graphics card model','Выберите модель видеокарты'):T('İşlemci modelinizi seçin','Choose your processor model','Выберите модель процессора')),
sockToggle:() => set({open:b.open==='sock'?'':'sock'}), modelToggle:() => set({open:b.open==='model'?'':'model'}),
sockList:Object.keys(src).map(k => ({name:k, ...sel(k===sock), pick:() => set({open:'', sel:{...b.sel,[b.c]:{sock:k, model:''}}})})),
modelList:models.map(m => ({name:m, ...sel(m===pickd.model), pick:() => set({open:'', sel:{...b.sel,[b.c]:{sock, model:m}}})})),
setSock:e => set({sel:{...b.sel,[b.c]:{sock:e.target.value, model:''}}}), setModel:e => set({sel:{...b.sel,[b.c]:{sock, model:e.target.value}}}), siteT:T('Resmi site','Official site','Официальный сайт'),
tools:B.tools.map(([name,url,role]) => ({name, role:role?role.split('|')[li]:'', ini:name[0], url, icon:'/logo/'+encodeURIComponent(name), alt:DOM[name]?['https://www.google.com/s2/favicons?sz=64&domain='+DOM[name],'https://icons.duckduckgo.com/ip3/'+DOM[name]+'.ico','https://'+DOM[name]+'/favicon.ico'].join('|'):'', label:T('Uygulamalara ekle','Add to apps','Добавить в приложения'), get:() => { this.setState({ap:{...s.ap,[name]:true}}); set({msg:T(name+' Uygulamalar listesinde işaretlendi.',name+' is ticked in the Apps list.',name+' отмечено в списке приложений.')}); }})),
timeT:T('Tahmini süre: '+B.min+' dakika','Estimated time: '+B.min+' minutes','Примерно '+B.min+' минут'), how:B.how.map((h,i) => ({n:i+1, t:h.split('|')[li]})),
ask:B.ask.map(([k,n]) => ({name:n.split('|')[li], v:vals[k]||'', set:e => set({v:{...b.v,[b.c]:{...vals,[k]:e.target.value}}})})),
who:pickd.model || (b.c==='ssd' && vals.name) || B.n, res:b.step===3 ? analyse(b.c, pickd.model||'', vals, T).map(r => ({...r, i:['✓','!','✕'][r.l], c:['#16a34a','#e8890c','#e5484d'][r.l], tag:L[r.l].split('|')[li]})) : [],
sum:(() => { if (b.step!==3) return []; const a = analyse(b.c, pickd.model||'', vals, T); return [[0,'✓','#16a34a'],[1,'!','#e8890c'],[2,'✕','#e5484d']].map(([l,i,c]) => ({i, c, n:a.filter(r => r.l===l).length, name:L[l].split('|')[li]})); })(),
bmsg:b.msg||'', prevT:T('Geri','Back','Назад'), nextT:b.step===3 ? T('Yeni test','New test','Новый тест') : b.step===2 ? T('Analiz et','Analyse','Анализировать') : T('Sonraki adım','Next step','Далее'),
prev:() => stageSet({step:Math.max(0,b.step-1)}),
next:() => { if (b.step===0 && (b.c==='cpu'||b.c==='gpu') && !pickd.model) return set({msg:T('Önce modelini seç.','Choose your model first.','Сначала выберите модель.')});
if (b.step===0 && b.c==='ssd' && !vals.rread) return set({msg:T('Katalog okuma hızını gir.','Enter the rated read speed.','Введите паспортную скорость чтения.')});
if (b.step===3) return stageSet({step:0, v:{...b.v,[b.c]:{}}}); stageSet({step:b.step+1, open:''}); } };
})(),
navW:s.open?'158px':'52px', navOp:s.open?1:0, navToggle:() => this.setState({open:!s.open}), navLabel:['Menüyü aç veya kapat','Toggle menu','Меню'][li], optName:['Optimizasyon','Optimization','Оптимизация'][li],
langs:['tr','en','ru'].map(k => ({name:{tr:'Türkçe',en:'English',ru:'Русский'}[k], icon:F[k], ...sel(k===s.lang), pick:() => go({lang:k, menu:''})})),
presets:u[3].map((name,i) => ({name, warn:i===3?' ⚠':'', pick:() => this.setState({modal:i, menu:''})})),
modal:!!M, mT:M?u[3][s.modal]:'', addT:W[0]+(M?' ('+M.add.length+')':''), delT:W[1]+(M?' ('+M.del.length+')':''), adds:M&&M.add.length?M.add:[{t:W[6]}], dels:M&&M.del.length?M.del:[{t:W[6]}],
warn:!!M&&M.risk.length>0, warnT:W[2], warnList:M?M.risk.map(x => x.t).join(', '):'', warnD:'', ok:W[4], no:W[5], clearT:W[7],
close:() => this.setState({modal:-1}),
 clear:() => this.setState({on:{}}),
confirm:() => { const on = {}; all.forEach(x => { if (inP(x,s.modal)) on[x.k] = true; }); this.setState({on, modal:-1}); },
rp:s.rp, rpToggle:() => this.setState({rp:!s.rp}),
rpT:['Geri yükleme noktası oluştur','Create a restore point','Создать точку восстановления'][li],
rpD:['Olası bir olumsuz durumda tekrar eskiye dönebilmeniz için açık bırakmanızı öneriyoruz.','We recommend leaving this on so you can roll back if something goes wrong.','Рекомендуем не отключать, чтобы можно было всё вернуть, если что-то пойдёт не так.'][li],
groups, q:s.q, type:e => this.setState({q:e.target.value}), search:u[1], rec:u[2], apply:u[6], undo:u[7], count:Object.values(s.on).filter(Boolean).length+u[8], anim:'f'+(s.n%2)+' .3s ease' };
}
}

const TOKEN=location.hash.slice(1);
const api=async(cmd,body)=>{ const r=await fetch('/api/'+cmd,{method:'POST',headers:{'X-Token':TOKEN},body:JSON.stringify(body||{})}); if(!r.ok) throw new Error(await r.text()); return r.json(); };
const DOM={'Brave':'brave.com','Edge':'microsoft.com','Zen Browser':'zen-browser.app','Vivaldi':'vivaldi.com','Firefox':'mozilla.org','Helium':'helium.computer','LibreWolf':'librewolf.net','Steam':'store.steampowered.com','Epic Games Launcher':'epicgames.com','Battle.net':'battle.net','EA App':'ea.com','Ubisoft Connect':'ubisoft.com','CurseForge':'curseforge.com','Modrinth':'modrinth.com','HWiNFO':'hwinfo.com','HWMonitor':'cpuid.com','CPU-Z':'cpuid.com','GPU-Z':'techpowerup.com','CrystalDiskMark':'crystalmark.info','CrystalDiskInfo':'crystalmark.info','MSI Afterburner':'msi.com','NVIDIA App':'nvidia.com','AMD Software Adrenalin':'amd.com','Ryzen Master':'amd.com','Cinebench R23':'maxon.net','FurMark':'geeks3d.com','3DMark Demo':'3dmark.com','Prime95':'mersenne.org','AIDA64':'aida64.com','CapFrameX':'capframex.com','Everything':'voidtools.com','WizTree':'diskanalyzer.com','Google Drive':'drive.google.com','Dropbox':'dropbox.com','qBittorrent':'qbittorrent.org','WinRAR':'win-rar.com','7-Zip':'7-zip.org','VLC':'videolan.org','GIMP':'gimp.org','OBS Studio':'obsproject.com','ShareX':'getsharex.com','Audacity':'audacityteam.org','AIMP':'aimp.ru','Discord':'discord.com','Telegram':'telegram.org','WhatsApp Desktop':'whatsapp.com','Zoom':'zoom.us','TeamViewer':'teamviewer.com','AnyDesk':'anydesk.com','TeamSpeak 3':'teamspeak.com','Blender':'blender.org','Claude Desktop':'claude.ai','Claude Code':'claude.ai','Codex':'openai.com','Git':'git-scm.com','GitHub Desktop':'github.com','VS Code':'code.visualstudio.com','Python':'python.org','NodeJS':'nodejs.org','NodeJS LTS':'nodejs.org','Ollama':'ollama.com','LM Studio':'lmstudio.ai','Wireshark':'wireshark.org','Proton VPN':'protonvpn.com','Windhawk':'windhawk.net','AutoHotkey':'autohotkey.com','Rainmeter':'rainmeter.net','Start11':'stardock.com'};
Object.assign(DOM,{"Files": "files.community", "Explorer++": "explorerplusplus.com", "Revo Uninstaller": "revouninstaller.com", "Bulk Crap Uninstaller": "bcuninstaller.com", "Internet Download Manager": "internetdownloadmanager.com", "FxSound": "fxsound.com", "Equalizer APO": "sourceforge.net", "Peace Equalizer": "sourceforge.net", "Voicemeeter": "vb-audio.com", "FFmpeg": "ffmpeg.org", "mpv": "mpv.io", "Git Extensions": "gitextensions.github.io", "Notepad++": "notepad-plus-plus.org", "Visual Studio 2022": "visualstudio.microsoft.com", "Display Driver Uninstaller": "wagnardsoft.com", "OpenRGB": "openrgb.org", "NVCleanstall": "techpowerup.com", "ZenTimings": "zentimings.com", "Process Lasso": "bitsum.com", "SCS Killer": "github.com", "NVIDIA Profile Inspector": "github.com", "MacType": "mactype.net", "Advanced IP Scanner": "advanced-ip-scanner.com", "Angry IP Scanner": "angryip.org", "Cloudflare WARP": "cloudflare.com", "NetLimiter": "netlimiter.com", "Twinkle Tray": "twinkletray.com", "EarTrumpet": "eartrumpet.app", "StartAllBack": "startallback.com", "TranslucentTB": "github.com", "PowerToys": "microsoft.com", ".NET Desktop Runtime 10": "microsoft.com", ".NET Desktop Runtime": "microsoft.com", ".NET Runtime": "microsoft.com", ".NET SDK": "microsoft.com", ".NET Framework 3.5": "microsoft.com", "ASP.NET Core Runtime": "microsoft.com", "Visual C++ Redistributable": "microsoft.com", "Edge WebView2 Runtime": "microsoft.com", "Windows SDK": "microsoft.com", "Windows App SDK Runtime": "microsoft.com", "DirectX End-User Runtime": "microsoft.com", "Autoruns": "microsoft.com"});
let prefs={}; try{ prefs=JSON.parse(localStorage.getItem('lighter')||'{}'); }catch(e){}
class App extends Component {
  constructor(){ super(); this.state={...this.state,...prefs,startup:[],dlg:null}; }
  say(title,text,ok){ this.setState({dlg:{title,text,ok}}); }
  async run(cmd,body){ this.say('Lighter',this.T('Çalışıyor, lütfen bekle…','Working, please wait…','Выполняется, подождите…'));
    try{ const r=await api(cmd,body); this.say('Lighter',r.message); return r; }catch(e){ this.say(this.T('Hata','Error','Ошибка'),String(e.message||e)); } }
  T(...a){ return a[['tr','en','ru'].indexOf(this.state.lang)]; }
  async loadSystem(){
    const d=await api('system'); SYS.length=0;
    d.cards.forEach(c=>SYS.push([c.title,c.rows])); SYS.push(['Başlangıç uygulamaları|Startup apps|Автозагрузка',[]]);
    STATS.length=0; d.stats.forEach(x=>STATS.push(x)); this.setState({startup:d.startup,scan:2});
  }
  renderVals(){
    const v=super.renderVals(), s=this.state, T=(...a)=>this.T(...a);
    try{ localStorage.setItem('lighter',JSON.stringify({lang:s.lang,dark:s.dark,open:s.open})); }catch(e){}
    const chosen=()=>{ const out=[]; G.forEach(([,list],gi)=>list.forEach((x,i)=>{ if(s.on[gi+'-'+i]) out.push(x.split('|')[0]); })); return out; };
    const ask=(cmd,text,body)=>()=>this.say('Lighter',text,()=>this.run(cmd,body));
    const tweaks=(cmd,word)=>()=>{
      const names=chosen();
      if(!names.length) return;
      const irreversible=cmd==='apply'?names.filter(name=>IRR.includes(name)):[];
      const warning=irreversible.length
        ? T('\n\n⚠ DİKKAT: Bu seçimde geri alınamayan işlemler var. Geri yükleme noktası silinen dosyaları veya kaldırılan uygulamaları geri getirmez. Uygulama paketlerini kaldırmak diğer kullanıcı profillerini ve yeni kullanıcı kurulumunu da etkileyebilir:\n','\n\n⚠ WARNING: This selection contains irreversible actions. A restore point does not recover deleted files or removed apps. Removing app packages can also affect other and future user profiles:\n','\n\n⚠ ВНИМАНИЕ: в выборе есть необратимые действия. Точка восстановления не вернёт файлы или приложения. Удаление пакетов может повлиять на другие и новые профили пользователей:\n')+irreversible.join('\n')
        : '';
      ask(cmd,names.length+' '+word+'\n\n'+names.join('\n')+warning,{names,restore:s.rp})();
    };
    v.doApply=tweaks('apply',T('ayar uygulanacak:','settings will be applied:','настроек будет применено:'));
    v.doUndo=tweaks('undo',T('ayar geri alınacak:','settings will be undone:','настроек будет отменено:'));
    const apps=Object.keys(s.ap).filter(k=>s.ap[k]);
    const pkg=verb=>()=>{ if(apps.length) ask('apps',apps.join('\n'),{names:apps,verb})(); };
    v.doInstall=pkg('install'); v.update=pkg('upgrade'); v.umsg='';
    v.appGroups.forEach(g=>g.shown.forEach(r=>{ const h=DOM[r.t]; r.icon='/logo/'+encodeURIComponent(r.t); r.alt=h?['https://www.google.com/s2/favicons?sz=64&domain='+h,'https://icons.duckduckgo.com/ip3/'+h+'.ico','https://'+h+'/favicon.ico'].join('|'):''; }));
    v.videos.forEach((x,i)=>x.img='https://i.ytimg.com/vi/'+VID[i][0]+'/mqdefault.jpg');
    v.videos.forEach((x,i)=>{ const y=(s.ch||{})[VID[i][0]]||{}; x.ch=y.author||VID[i][2]||''; x.name=VID[i][1]||y.title||'Video '+(i+1); });
    const CATS=[T('Tümü','All','Все'),T('Ekran','Display','Экран'),T('Ekran kartı','Graphics','Видеокарта'),T('Oyun','Gaming','Игры'),T('Donanım','Hardware','Железо')];
    const OF=CAT, gc=s.gcat||0;
    v.gchips=CATS.map((name,i)=>({name, bg:i===gc?'var(--ac)':'transparent', fg:i===gc?'var(--on)':'var(--fg)', pick:()=>this.setState({gcat:i})}));
    v.vids=v.videos.map((x,i)=>({...x, cat:CATS[OF[i]], k:OF[i]})).filter(x=>!gc||x.k===gc);
    v.gSub=v.vids.length+' video';
    v.wg=v.guides.map((g,i)=>({...g, n:i+1, sign:g.open?'−':'+', bd:g.open?'var(--ac)':'var(--line)'}));
    const cur=s.vid!=null?v.videos[s.vid]:null, inf=(cur&&INFO[VID[s.vid][0]])||['Bu videonun açıklaması henüz hazırlanmadı. Aşağıdaki bağlantıdan izleyebilirsin.',[],''];
    if(cur){ v.vName=cur.name; } v.vIntro=inf[0]; v.vParts=inf[1].map((p,i)=>({n:i+1,h:p[0],t:p[1]})); v.vHas=inf[1].length>0; v.vNote=inf[2]; v.vHasNote=!!inf[2];
    v.idle=s.scan!==1&&s.scan!==2; v.againT=T('Yeniden analiz et','Analyse again','Повторить анализ');
    v.heroT=T('Bilgisayarının donanımını, disk sağlığını ve eksiklerini tek seferde incele. Analiz hiçbir şeyi değiştirmez.','Check your hardware, disk health and missing items in one go. The analysis changes nothing.','Проверьте железо, здоровье дисков и чего не хватает. Анализ ничего не меняет.');
    v.tiles=[[T('Donanım','Hardware','Железо'),T('İşlemci, ekran kartı, RAM, anakart','CPU, GPU, RAM, motherboard','CPU, GPU, RAM, плата')],[T('Diskler','Disks','Диски'),T('Sağlık durumu ve boş alan','Health and free space','Здоровье и место')],[T('Başlangıç','Startup','Автозагрузка'),T('Açılışta çalışan uygulamalar','Apps that start with Windows','Программы автозапуска')],[T('Runtime ve sürücüler','Runtimes and drivers','Среды и драйверы'),T('Kurulu bileşen sürümleri ve eksik sürücüler','Installed component versions and missing drivers','Версии компонентов и отсутствующие драйверы')]].map(([h,t],i)=>({h,t,d:(i*0.3)+'s'}));
    const IC=['M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4','M3 7h18v10H3zM8 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM15 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM6 17v3','M3 8h18v8H3zM7 16v3M12 16v3M17 16v3M7 11v2M12 11v2M17 11v2','M4 4h16v16H4zM8 8h5v5H8zM16 8v8M8 16h5','M3 5l8-1v7H3zM13 4l8-1v8h-8zM3 13h8v7l-8-1zM13 13h8v8l-8-1z','M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6z','M4 5h16v6H4zM4 13h16v6H4zM8 8h1M8 16h1','M3 12h18M12 3c5 5 5 13 0 18-5-5-5-13 0-18zM12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z','M12 3l10 17H2zM12 10v4M12 17h.01','M13 2L4 14h7l-1 8 9-12h-7z'];
    const GOOD='#22c55e', WARN='#e8890c';
    const fmt=(k,x,i)=>{ let t=String(x), bg='var(--fg)';
      if(t==='On'||t==='True'){ t=T('Açık','On','Вкл.'); bg=GOOD; } else if(t==='Off'||t==='False'){ t=T('Kapalı','Off','Выкл.'); bg=WARN; }
      else if(/^Healthy/.test(t)){ t=t.replace('Healthy',T('Sağlıklı','Healthy','Исправен')); bg=GOOD; } else if(/^(Warning|Unhealthy)/.test(t)){ bg=WARN; }
      else if(i===8){ bg=/Kurulu görünmüyor|Not detected|Не обнаружен/.test(t)||/Sürücü sorunu|Driver problem|Проблема драйвера/.test(k)?WARN:/görünmüyor|Nothing|Всё|Runtime.*(sürüm|version|версии)/i.test(t+' '+k)?GOOD:WARN; }
      return {k,v:t,fg:bg}; };
    v.sys.forEach((c,i)=>{ c.ic=IC[i]||IC[0]; c.rows=c.manage?v.stApps.slice(0,4).map(a=>({k:a.name,v:a.impact+' · '+a.status,bg:'transparent'})):c.rows.map(r=>fmt(r.k,r.v,i)); });
    v.rings=v.stats.map(t=>({...t, g:parseInt(t.v,10)>85?'#e5484d':'#00498c 0,#2b9bf0'}));
    const first=i=>v.sys[i]&&v.sys[i].rows[0]?v.sys[i].rows[0]:null;
    v.specs=[first(0)&&first(0).v, first(1)&&first(1).k, first(2)&&first(2).v+' RAM', first(4)&&first(4).v].filter(Boolean);
    const disk=v.stats[2]?parseInt(v.stats[2].v,10):0; v.full=disk>85; v.fullT=T('C: diskinin %'+disk+'’i dolu. Bakım bölümünden yer açabilirsin.','Drive C: is '+disk+'% full. You can free space in Care.','Диск C: заполнен на '+disk+'%. Освободите место в разделе обслуживания.');
    v.vImg=s.vid!=null?'https://i.ytimg.com/vi/'+VID[s.vid][0]+'/hqdefault.jpg':''; v.vCh=s.vid!=null?v.videos[s.vid].ch:''; v.vClose=()=>this.setState({vid:null}); v.vShut=T('Kapat','Close','Закрыть');
    v.scan=()=>{ this.setState({scan:1}); this.loadSystem().catch(e=>{ this.setState({scan:0}); this.say('Lighter',String(e.message)); }); };
    const act=(item,action)=>async()=>{
      const body={name:item.name,id:item.id,location:item.location,action};
      if(action==='startup-disable'||action==='startup-enable'){
        const msg=action==='startup-disable'
          ? T(item.name+' başlangıçta otomatik açılmayacak. Devam edilsin mi?',item.name+' will no longer start automatically. Continue?',item.name+' больше не будет запускаться автоматически. Продолжить?')
          : T(item.name+' başlangıçta yeniden etkinleştirilecek. Devam edilsin mi?',item.name+' will be enabled at startup. Continue?',item.name+' снова будет запускаться автоматически. Продолжить?');
        this.say('Lighter',msg,()=>{ (async()=>{ const r=await this.run('process',body); if(r) await this.loadSystem(); })(); });
        return;
      }
      const r=await this.run('process',body); if(r) this.loadSystem();
    };
    v.stApps=s.startup.map(a=>{ const lv=a.impact; return {name:a.name.replace(/_[0-9A-F]{16,}$/i,'').replace(/^MicrosoftEdgeAutoLaunch$/,'Microsoft Edge'),pub:a.publisher||'',l:a.name[0],
      impact:T('Açılış: ','Boot: ','Запуск: ')+(lv<0?T('ölçülmedi','not measured','нет данных'):[T('düşük','low','низкое'),T('orta','medium','среднее'),T('yüksek','high','высокое')][lv]), ic:lv<0?'var(--mut)':['var(--mut)','var(--hd)','var(--warn)'][lv],
      cpu:'-', ram:a.ram+' MB', status:a.running?T('Çalışıyor','Running','Работает'):T('Kapalı','Not running','Не запущено'),
      canStop:a.running, canEco:a.running, canToggleStartup:a.managed===true,
      startupT:a.enabled?T('Başlangıçtan çıkar','Disable startup','Отключить запуск'):T('Başlangıca ekle','Enable startup','Включить запуск'),
      stopT:T('İşlemi durdur','Stop process','Остановить процесс'), ecoT:T('EcoQoS uygula','Apply EcoQoS','Включить EcoQoS'),
      stop:act(a,'stop'), eco:act(a,'eco'), startup:act(a,a.enabled?'startup-disable':'startup-enable')}; });
    v.sys.forEach(c=>{ if(c.manage) c.rows=v.stApps.slice(0,4).map(a=>({k:a.name,v:a.impact+' · '+a.status})); });
    v.others=v.sys.filter(c=>!c.manage); v.stTop=v.stApps.slice(0,6); v.stGo=()=>this.setState({page:'start',n:s.n+1}); v.stGoT=T('Yönet','Manage','Управлять');
    const measured=s.startup.filter(a=>a.impact>=0), hi=measured.filter(a=>a.impact===2).length;
    v.stHint=measured.length
      ? s.startup.length+T(' başlangıç öğesi · ',' startup entries · ',' элементов автозагрузки · ')+hi+T(' yüksek etkili (',' high impact (',' с высоким влиянием (')+measured.length+T(' ölçüldü)',' rated)',' оценено)')
      : s.startup.length+T(' başlangıç öğesi · Windows etki bilgisi ölçülmedi',' startup entries · Windows impact rating unavailable',' элементов автозагрузки · оценка влияния Windows недоступна');
    v.specLine=(v.specs||[]).join('  ·  ');
    const d=s.dlg; v.dlg=!!d; v.dT=d&&d.title; v.dX=d&&d.text; v.dAsk=!!(d&&d.ok);
    v.dNo=d&&d.ok?T('Vazgeç','Cancel','Отмена'):T('Kapat','Close','Закрыть'); v.dYes=T('Onaylıyorum','I approve','Подтверждаю');
    v.dClose=()=>this.setState({dlg:null}); v.dRun=()=>{ const f=d.ok; this.setState({dlg:null}); f(); };
    return v;
  }
}
VID.push(['G6NajL0Np1U','Bozuk ya da soluk NVAPI HDR nasıl düzeltilir?','',[]],['UeDyXWxlO7I','RHI: DLSS, RenoDX HDR ve OptiScaler tek uygulamada','',[]],['Q62GdKl4T3Q','CS2 gecikme ayarları testi: G-Sync, V-Sync, Reflex','',[]],['R34OIW8pf_g','Eski RTX kartlarda DLSS 5','',[]],['RwhXRchczPg','','',[]]);
// [kısaca, [[alt başlık, açıklama]], uyarı notu]
const INFO={
Sb5excrfbHk:['Windows’un renk yönetimi özelliği, monitörünün renklerini sen fark etmeden değiştirebiliyor.',[['Sorun ne?','“Uygulamalar için rengi otomatik yönet” açıkken renkler beklediğinden farklı görünebilir.'],['Nerede?','Ayarlar → Sistem → Ekran bölümündeki renk ayarlarına bak.'],['Nasıl anlarsın?','Özelliği kapatıp açarak tanıdık bir görselde renkleri karşılaştır.']],'Renk hassas iş yapıyorsan değiştirmeden önce mevcut ayarını not al.'],
'2ei1STveLYc':['PC’de oyun oynayan herkese yönelik 12 ipucu.',[['İçerik','On iki maddenin ayrıntılı dökümü henüz eklenmedi; videoyu izleyerek görebilirsin.'],['Dil','Türkçe altyazı mevcut.']],''],
'5mWMP96UdGU':['Görüntü yırtılmasını önlerken gecikmeyi düşük tutmanın doğru yolu.',[['Sık yapılan hata','FPS’i tam yenileme hızına sabitlemek. 240 Hz’de 240 FPS sınırı eşitlemeyi devre dışı bırakır.'],['Gizli tuzak','G-Sync + V-Sync açık ve sınır yoksa düz V-Sync gibi davranır; videodaki ölçümde 25–26 ms.'],['Yöntem 1','G-Sync + V-Sync + Reflex “On + Boost”. 240 Hz’de FPS 224’te tutulur.'],['Yöntem 2','G-Sync + V-Sync + yenileme hızının 3 altında FPS sınırı (240 Hz’de 237).'],['En düşük gecikme','Sınırsız FPS + Reflex; fark küçüktür ve yırtılma görülür.']],'İki yöntemi de dene ve hangisinin sana daha iyi geldiğine bak.'],
Lu6X6lhSU_U:['CS2’de daha yüksek FPS için baştan sona bir rehber.',[['Kapsam','Otomatik Windows kurulumundan BIOS tarafındaki ayarlara kadar uzanıyor.'],['Son bölüm','Load Line Calibration (LLC) ayarı da ele alınıyor.']],'LLC bir voltaj ayarıdır. Lighter voltaj değişikliği önermez; bu kısmı kendi sorumluluğunda değerlendir.'],
bI0WaBPpGzc:['Fare ve klavyeyi hangi USB portuna takmanın gecikmeyi en aza indirdiği test ediliyor.',[['Test yöntemi','Portların gecikmesinin nasıl ölçüldüğü anlatılıyor.'],['Karşılaştırma','İşlemciye bağlı portlar, yonga setine bağlı portlar ve USB hub.'],['Ek konular','MSI modu, kesme önceliği ve yoklama hızının (polling rate) etkisi.']],'Kendi anakartında hangi portun işlemciye bağlı olduğunu kılavuzundan kontrol et.'],
lRrVmrAfro4:['CS2’de tuş girişlerinin nasıl işlendiği ve klavyenin nasıl ayarlanacağı.',[['Temel','Subtick sistemi girişleri nasıl işliyor?'],['Hareket','Micro strafing ile counter strafing farkı.'],['Manyetik klavyeler','Rapid trigger ve tuş algılama mesafesi, tepki süresi testi.'],['Yoklama hızı','1000 Hz ile 8000 Hz karşılaştırması ve önerilen ayarlar.']],''],
cbvdf8PPwJo:['NVIDIA kartlarda G-Sync ve Denetim Masası ayarları, adım adım (Fransızca anlatım).',[['Bağlantı','Mümkünse DisplayPort; monitör menüsünde Adaptive Sync / VRR açık.'],['Ekran','En yüksek çözünürlük ve yenileme hızı, RGB, “Tam” aralık. G-Sync yalnızca tam ekran modunda.'],['3D ayarları','Düşük gecikme: Ultra. Güç: maksimum performans. Gölgelendirici önbelleği: sınırsız.'],['FPS sınırı','Yenileme hızının 3 altı (120 Hz’de 117).'],['Rekabetçi oyunlar','O oyuna özel V-Sync, FPS sınırı ve düşük gecikme modunu kapat.']],'Sürücü güncellemeleri bazı ayarları sıfırlayabilir; güncellemeden sonra kontrol et.'],
j08cAZGMhTM:['NVIDIA App içindeki ekran, grafik ve katman ayarlarının nasıl yapılacağı.',[['Ekran ayarları','Videoda 02:10’da başlıyor.'],['Grafik ayarları','07:27’de genel ve oyun bazlı ayarlar.'],['NVIDIA katmanı','12:32’de oyun içi menü.'],['RTX HDR','15:30’da anlatılıyor.']],'Aynı içeriğin yazılı hali TechSpot’ta da var.'],
r87cOPfXIyA:['AMD ekran kartı sahipleri için Adrenalin yazılımında açılacak ve kapatılacak ayarlar.',[['Ekran','Windows’tan en yüksek yenileme hızını seç; FreeSync / VRR’yi aç.'],['Renk','RGB 4:4:4 tam aralık; gerekirse 8 bite in.'],['FSR','Desteklenen kartlarda FSR sürücü yükseltmesini açık bırak; Alt+R ile doğrula.'],['Kapalı tut','HYPR-RX, Super Resolution, Fluid Motion Frames, Enhanced Sync, Boost.'],['Duruma göre','Anti-Lag oyun bazında; Image Sharpening 2; FPS sınırı için Chill.']],'Anti-Lag sonrası takılma olursa kapat.'],
mOSHbCGyJ9c:['DLSS 4.5 ile gelen yenilikler, ön ayarların farkı ve nasıl açılacağı.',[['Yenilik','İkinci nesil Transformer modeli; 6X dinamik kare üretimi yalnızca RTX 50’de.'],['K / M / L','K hafif, M performans modu için, L ultra performans için en ağırı.'],['Açma','Sürücüyü güncelle → NVIDIA App → Grafik → DLSS geçersiz kılma → Önerilen.'],['Kontrol','Alt+Z katmanındaki istatistiklerden aktif ön ayarı gör.']],'RTX 20 ve 30 serisinde M ve L daha çok performans götürür.'],
G6NajL0Np1U:['NVAPI HDR bozuk ya da soluk göründüğünde nasıl düzeltileceğini anlatan rehber.',[['Araçlar','Video açıklamasında ReShade ve uyumlu oyunlara RenoDX kuran RHI aracı paylaşılıyor.'],['Ne zaman?','Oyunda HDR renkleri yıkanmış ya da yanlış görünüyorsa.']],'ReShade gibi araçlar çevrim içi oyunlarda hile koruması sorunu çıkarabilir.'],
UeDyXWxlO7I:['RHI, oyunlara görüntü modlarını tek uygulamadan kurup güncellemeyi sağlayan bir araç.',[['Tek tıkla kurulum','Modları ayrı ayrı indirmek yerine aynı uygulamadan kurup güncelliyorsun.'],['RenoDX HDR','Uyumlu oyunlarda HDR görüntüsünü iyileştiren mod.'],['DLSS ve OptiScaler','Ölçekleme teknolojilerini oyunlarda değiştirmeye ya da eklemeye yarıyor.'],['Kare üretimi','Videoda tüm RTX kartlar için kare üretiminden söz ediliyor; Display Commander’ın kareleri daha akıcı sıraladığı anlatılıyor.'],['İndirme','Video açıklamasında RHI’nin GitHub sayfasının bağlantısı var.']],'Oyun dosyalarını değiştiren araçları çevrim içi oyunlarda kullanma; önce oyun dosyalarının yedeğini al.'],
R34OIW8pf_g:['Eski nesil RTX ekran kartlarında DLSS 5 konusunu ele alan video.',[['Resmi durum','NVIDIA önceliği RTX 50’ye verdi, RTX 40 desteğini sonradan açıkladı. RTX 30 ve 20 için resmi plan duyurulmadı (genel bilgi).'],['Eski kartlar','Bu kartlarda DLSS 5 topluluk modlarıyla deneysel olarak çalıştırılıyor (genel bilgi).'],['Performans','Desteklenmeyen kartlarda FPS çok ciddi düşebilir; önce tek bir oyunda dene (genel bilgi).']],'Modları çevrim içi oyunlarda kullanma; hile koruması hesabını engelleyebilir.'],
Q62GdKl4T3Q:['CS2’de gecikmeyi etkileyen eşitleme ve düşük gecikme ayarlarının testi.',[['Test edilenler','G-Sync, V-Sync, NVIDIA Reflex ve Low Latency modu.'],['Amaç','Hangi birleşimin daha düşük gecikme verdiğini görmek.']],'Sonuçlar monitör ve sisteme göre değişebilir.']};
const CAT=[1,3,1,3,4,4,2,2,2,2,1,2,3,0,0];
// Bakım: [kimlik, tr|en|ru ad, tr|en|ru ne yapılacağı, tür] tür: clean = siler, check = yalnızca inceler, repair = onarır
const CARE=[
['temp','Geçici dosyalar|Temporary files|Временные файлы','Windows ve uygulamaların geçici dosyalarının bulunduğu alanlar temizlenir. Yalnızca 1 günden eski dosyalar alınır; kullanımda olanlar atlanır. Belgeler, Masaüstü ve İndirilenler klasörlerine dokunulmaz.|Cleans temporary files created by Windows and apps. Only files older than 1 day are removed; files in use are skipped. Documents, Desktop and Downloads are not touched.|Очищаются временные файлы Windows и приложений старше одного дня; используемые файлы пропускаются. Документы, рабочий стол и загрузки не затрагиваются.','clean'],
['dns','DNS önbelleği|DNS cache|Кэш DNS','DNS önbelleği temizlenir. Dosya silinmez.|Flushes the DNS cache. No files are deleted.|Очищает кэш DNS.','clean'],
['bin','Geri dönüşüm kutusu|Recycle bin|Корзина','Kutudaki her şey KALICI olarak silinir.|Everything in the bin is deleted permanently.|Всё в корзине удаляется навсегда.','clean'],
['wu','Windows Update önbelleği|Windows Update cache|Кэш обновлений','İndirilmiş güncelleme dosyaları silinir; Windows gerekirse yeniden indirir.|Deletes downloaded update files; Windows downloads them again if needed.|Удаляет скачанные обновления.','clean'],
['sfc','SFC taraması|SFC scan|Проверка SFC','Sistem dosyaları kontrol edilir ve bozuk olanlar onarılır (sfc /scannow).|Checks and repairs system files (sfc /scannow).|Проверяет и чинит системные файлы.','repair'],
['dism','DISM onarımı|DISM repair|Восстановление DISM','Windows bileşen deposu kontrol edilip onarılır. İnternet gerekebilir.|Repairs the Windows component store; may need internet.|Чинит хранилище компонентов.','repair'],
['disk','Disk kontrolü|Disk check|Проверка диска','C: diski hata için taranır, hiçbir şey değiştirilmez.|Scans drive C: for errors without changing anything.|Проверяет диск C: без изменений.','check'],
['store','Bileşen deposu analizi|Component store analysis|Анализ компонентов','Deponun boyutu ve temizlik gerekip gerekmediği gösterilir.|Shows the store size and whether cleanup is recommended.|Показывает размер хранилища.','check']];
class CareApp extends App {
  async scanCare(){ this.setState({careBusy:true}); try{ const d=await api('scan'); this.setState({care:d,careBusy:false}); }catch(e){ this.setState({careBusy:false}); this.say('Lighter',String(e.message)); } }
  async runCare(ids){ await this.run('maint',{ids}); this.scanCare(); }
  renderVals(){
    const v=super.renderVals(), s=this.state, T=(...a)=>this.T(...a), li=['tr','en','ru'].indexOf(s.lang), L=x=>x.split('|')[li];
    const d=s.care||{}, sel=s.csel||{}, size=b=>b==null?'—':b>=1073741824?(b/1073741824).toFixed(1)+' GB':b>=1048576?(b/1048576).toFixed(1)+' MB':Math.round(b/1024)+' KB';
    const preview=ids=>()=>{
      if(!ids.length) return this.say('Lighter',T('Önce işlem seç.','Select something first.','Сначала выберите.'));
      const details=CARE.filter(c=>ids.includes(c[0])).map(c=>'• '+L(c[1])+(d[c[0]]!=null?' ('+size(d[c[0]])+')':'')+'\n'+L(c[2])).join('\n\n');
      const warnings=[];
      if(ids.includes('temp')) warnings.push(T('Windows ve uygulamaların geçici dosyaları arasından yalnızca 1 günden eski olanlar kaldırılır. Bu dosyalar Geri Dönüşüm Kutusu’na taşınmaz. Belgeler, Masaüstü ve İndirilenler klasörlerine dokunulmaz.','Only temporary files older than one day are removed. They are not moved to the Recycle Bin. Documents, Desktop and Downloads are not touched.','Удаляются только временные файлы старше одного дня. Они не перемещаются в корзину. Документы, рабочий стол и загрузки не затрагиваются.'));
      if(ids.includes('bin')) warnings.push(T('Geri Dönüşüm Kutusu boşaltılır. İçindeki dosyalar kalıcı olarak silinir.','The Recycle Bin is emptied. Its contents are permanently deleted.','Корзина очищается; её содержимое удаляется безвозвратно.'));
      if(ids.includes('wu')) warnings.push(T('İndirilmiş Windows Update dosyaları silinir. Windows ihtiyaç duyarsa bunları yeniden indirir.','Downloaded Windows Update files are removed. Windows can download them again if needed.','Загруженные файлы Windows Update удаляются; при необходимости Windows скачает их снова.'));
      const warning=warnings.length?'\n\n⚠ '+warnings.join('\n'):'';
      this.say(T('Şunlar yapılacak','This will happen','Будет выполнено'), details+warning, ()=>this.runCare(ids));
    };
    v.isCare=s.page==='care'&&!v.searching; v.cName=T('Bakım','Care','Обслуживание');
    v.cBg=s.page==='care'?'var(--ac)':'transparent'; v.cFg=s.page==='care'?'var(--on)':'var(--fg)';
    v.goCare=()=>{ this.setState({page:'care',q:'',n:s.n+1}); this.scanCare(); };
    const total=['temp','bin','wu'].reduce((a,k)=>a+(d[k]||0),0);
    v.cTitle=T('Windows Bakım Merkezi','Windows Care Center','Центр обслуживания');
    v.cSub=T('Her işlemden önce hangi alanın temizleneceğini ve nelerin etkileneceğini görebilirsin. Geçici dosyalar ve indirilen Windows Update paketleri temizlenir. Geri Dönüşüm Kutusu’nu boşaltmak içindekileri kalıcı olarak kaldırır.','Before each cleanup, you can see which area is affected. Temporary files and downloaded Windows Update packages are removed. Emptying the Recycle Bin permanently removes its contents.','Перед очисткой можно увидеть, какие данные будут затронуты. Временные файлы и загруженные пакеты Windows Update удаляются. Очистка корзины удаляет её содержимое навсегда.');
    v.cStats=[[T('Temizlenebilir','Cleanable','Можно очистить'),s.care?size(total):'—'],[T('Toplam temizlenen','Total cleaned','Всего очищено'),size(d.cleaned||0)],[T('C: boş alan','C: free','Свободно на C:'),size(d.free)],[T('Durum','Status','Статус'),s.careBusy?T('Taranıyor…','Scanning…','Сканирование…'):T('Hazır','Ready','Готово')]].map(([k,x])=>({k,v:x}));
    v.cUsed=d.total?Math.round(100-100*d.free/d.total)+'%':'0%';
    const card=c=>({name:L(c[1]), desc:L(c[2]), size:d[c[0]]!=null?size(d[c[0]]):'', badge:c[0]==='bin'?T('Kalıcı silme','Permanent delete','Удаление навсегда'):c[0]==='temp'?T('Geçici dosya temizliği','Temporary file cleanup','Очистка временных файлов'):c[0]==='wu'?T('Yeniden indirilebilir','Can be redownloaded','Можно скачать снова'):'', on:!!sel[c[0]], bd:['temp','bin','wu'].includes(c[0])?'var(--warn)':sel[c[0]]?'var(--ac)':'var(--line)', toggle:()=>this.setState({csel:{...sel,[c[0]]:!sel[c[0]]}}), run:preview([c[0]])});
    v.cClean=CARE.filter(c=>c[3]==='clean').map(card); v.cTools=CARE.filter(c=>c[3]!=='clean').map(card);
    v.cCleanT=T('Temizlik','Cleanup','Очистка'); v.cToolT=T('Kontrol ve onarım','Check and repair','Проверка и ремонт');
    v.cScanT=T('Yeniden tara','Scan again','Сканировать'); v.cScan=()=>this.scanCare();
    v.cGoT=T('Seçilenleri temizle','Clean selected','Очистить выбранное'); v.cGo=preview(CARE.filter(c=>c[3]==='clean'&&sel[c[0]]).map(c=>c[0]));
    v.cRunT=T('İncele ve çalıştır','Review and run','Запустить');
    return v;
  }
}
// Ek ayarlar: [grup sırası, 'tr|en|ru|açıklama tr~en~ru|işaret', Gelişmiş ön ayarında mı]
[[0,'Pano geçmişini kapat|No clipboard history|Без журнала буфера|Win+V pano geçmişi tutulmaz.~Turns off Win+V clipboard history.~Отключает журнал буфера Win+V.|',0],
[0,'Tarayıcı ve Office telemetrisi|Browser and Office telemetry|Телеметрия браузеров и Office|Chrome, Firefox ve Office’in kullanım verisi göndermesini politika ile kapatır.~Turns off usage data in Chrome, Firefox and Office by policy.~Отключает телеметрию Chrome, Firefox и Office.|',1],
[1,'Klasör türü algılamayı kapat|No folder type detection|Без определения типа папок|Büyük klasörler Dosya Gezgini’nde daha hızlı açılabilir.~Large folders may open faster in Explorer.~Большие папки могут открываться быстрее.|',1],
[1,'svchost bölmesini kapat|No svchost splitting|Без разделения svchost|Servisler daha az işlemde toplanır. İşlem sayısı azalır ama bir servis çökerse diğerlerini etkileyebilir.~Groups services into fewer processes; one crash may affect others.~Меньше процессов, но сбой затронет соседние службы.|a',0],
[2,'Filtre ve geçiş tuşlarını kapat|No filter and toggle keys|Без фильтрации клавиш|Oyunda tuşa uzun basınca çıkan erişilebilirlik uyarıları engellenir.~Stops accessibility prompts from long key presses.~Без подсказок при долгом нажатии.|',1],
[4,'IPv6’yı tamamen kapat|Disable IPv6 fully|Полностью откл. IPv6|Bazı ağ, VPN ve Xbox özellikleri çalışmayabilir. Sorun yoksa kapatma.~May break some network, VPN and Xbox features.~Может нарушить сеть, VPN и Xbox.|a',0],
[5,'Galeriyi gizle, Bu Bilgisayar ile aç|Hide Gallery, open This PC|Скрыть Галерею|Dosya Gezgini “Bu Bilgisayar” ile açılır, Galeri gizlenir.~Explorer opens This PC and hides Gallery.~Проводник открывает «Этот компьютер».|',0],
[5,'Bildirim merkezini kapat|Disable notification center|Откл. центр уведомлений|Bildirimler ve takvim açılır penceresi kapanır. Önemli uyarıları kaçırabilirsin.~No notifications or calendar flyout; you may miss alerts.~Без уведомлений и календаря.|a',0],
[5,'Saati UTC olarak yorumla|Read clock as UTC|Часы в UTC|Yalnızca Linux ile çift önyükleme yapıyorsan gerekir.~Only needed when dual booting with Linux.~Нужно только при двойной загрузке с Linux.|a',0],
[5,'Uzun dosya yollarını aç|Enable long paths|Длинные пути|260 karakter yol sınırını destekleyen programlarda kaldırır.~Removes the 260 character limit for supporting apps.~Снимает лимит 260 символов.|',1],
[6,'OneDrive eşitlemesini kapat|Turn off OneDrive sync|Откл. синхронизацию OneDrive|OneDrive kaldırılmaz ama dosya eşitlemez.~OneDrive stays installed but stops syncing.~OneDrive остаётся, но не синхронизирует.|a',0],
[7,'BIOS yazılım enjeksiyonunu engelle|Disable WPBT|Отключить WPBT|Anakart üreticisinin Windows’a kendiliğinden program yüklemesini engeller (WPBT).~Stops firmware from installing software into Windows (WPBT).~Запрещает прошивке ставить программы.|',1],
[7,'Kayıt defteri yedeğini aç|Enable registry backup|Резервная копия реестра|Windows kayıt defterini düzenli olarak yedekler.~Windows backs up the registry periodically.~Периодическая копия реестра.|',1]
].forEach(([g,x,adv])=>{ G[g][1].push(x); if(adv) SETS[2].push(x.split('|')[0]); });
U.tr[3][2]='Kapsamlı'; U.en[3][2]='Advanced'; U.ru[3][2]='Продвинутый';
app=new CareApp(); draw();
(async()=>{ let ch={}; try{ ch=JSON.parse(localStorage.getItem('lighter-ch')||'{}'); }catch(e){}
  app.setState({ch});
  try{ Object.assign(ch, await api('channels',{ids:VID.map(x=>x[0]).filter(id=>!ch[id])})); }catch(e){}
  app.setState({ch:{...ch}});
  await Promise.all(VID.map(async x=>{ if(ch[x[0]]&&ch[x[0]].author) return;
    try{ const d=await (await fetch('https://noembed.com/embed?url=https://www.youtube.com/watch?v='+x[0])).json(); if(d.author_name){ ch[x[0]]={author:d.author_name,title:d.title}; app.setState({ch:{...ch}}); } }catch(e){} }));
  try{ localStorage.setItem('lighter-ch',JSON.stringify(ch)); }catch(e){}
})();
const lighterHeartbeat=setInterval(()=>api('ping').catch(()=>{}),15000);
addEventListener('pagehide',()=>{ clearInterval(lighterHeartbeat); fetch('/api/bye',{method:'POST',headers:{'X-Token':TOKEN},body:'{}',keepalive:true}).catch(()=>{}); });
addEventListener('keydown',e=>{ if(e.key==='Escape') app.setState({vid:null,dlg:null}); });

</script></body></html>
'@
$logoDir = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'logolar' }
$token = [guid]::NewGuid().ToString('N'); $hostName = '127.0.0.1:47831'
$web = New-Object Net.HttpListener; $web.Prefixes.Add("http://$hostName/")
try { $web.Start() } catch { Write-Warning "Lighter zaten açık olabilir: $_"; Start-Sleep 5; return }
$url = "http://$hostName/#$token"
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (Test-Path $edge) {
  # Kısayol explorer ile açılır; böylece tarayıcı yönetici haklarıyla çalışmaz
  $lnk = Join-Path $dir 'ac.lnk'; $s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
  $s.TargetPath = $edge; $s.Arguments = "--app=$url --window-size=1120,760"; $s.Save()
  Start-Process explorer.exe "`"$lnk`""; Start-Sleep 4; Remove-Item $lnk -ErrorAction SilentlyContinue
} else { Write-Host "Tarayıcıda aç: $url" }
Write-Host 'Lighter çalışıyor. Bu pencereyi kapatırsan program durur.'
$pending = $web.GetContextAsync()
$lastHeartbeat = Get-Date
$closing = $false
while ($true) {
  if (-not $pending.Wait(5000)) {
    if ($closing -or ((Get-Date) - $lastHeartbeat).TotalSeconds -gt 90) { break }
    continue
  }
  $ctxt = $pending.Result; $rq = $ctxt.Request; $rs = $ctxt.Response; $status = 200; $type = 'application/json'
  try {
    if ($rq.UserHostName -ne $hostName) { $status = 403; $out = 'yasak' }
    elseif ($rq.HttpMethod -eq 'GET' -and $rq.Url.AbsolutePath -eq '/') { $out = $html; $type = 'text/html' }
    elseif ($rq.HttpMethod -eq 'GET' -and $rq.Url.AbsolutePath.StartsWith('/logo/')) {
      # logolar klasöründeki dosyalar; yalnızca klasörde listelenen ada eşleşen sunulur
      $want = [uri]::UnescapeDataString($rq.Url.AbsolutePath.Substring(6))
      $file = if ($logoDir -and (Test-Path $logoDir)) { Get-ChildItem $logoDir -File | Where-Object { $_.BaseName -eq $want -and $_.Extension -in '.png', '.jpg', '.jpeg', '.ico', '.svg', '.webp' } | Select-Object -First 1 }
      if ($file) {
        $img = [IO.File]::ReadAllBytes($file.FullName)
        $rs.ContentType = @{ '.png' = 'image/png'; '.jpg' = 'image/jpeg'; '.jpeg' = 'image/jpeg'; '.ico' = 'image/x-icon'; '.svg' = 'image/svg+xml'; '.webp' = 'image/webp' }[$file.Extension.ToLower()]
        $rs.OutputStream.Write($img, 0, $img.Length)
      } else { $rs.StatusCode = 404 }
      $rs.Close(); $pending = $web.GetContextAsync(); continue
    }
    elseif ($rq.HttpMethod -ne 'POST' -or $rq.Headers['X-Token'] -cne $token) { $status = 403; $out = 'yasak' }
    else {
      $req = (New-Object IO.StreamReader($rq.InputStream, [Text.Encoding]::UTF8)).ReadToEnd() | ConvertFrom-Json
      $res = switch ($rq.Url.AbsolutePath) {
        '/api/ping' { $lastHeartbeat = Get-Date; @{} }
        '/api/bye' { $closing = $true; @{} }
        '/api/scan' { Get-Care }
        '/api/maint' { @{ message = Invoke-Care $req.ids } }
        '/api/channels' { Get-Channels $req.ids }
        '/api/system' { Get-System }
        '/api/apply' { @{ message = Invoke-Tweaks $req $false } }
        '/api/undo' { @{ message = Invoke-Tweaks $req $true } }
        '/api/apps' { @{ message = Invoke-Apps $req } }
        '/api/process' { @{ message = Invoke-Process $req } }
        default { throw 'bilinmeyen istek' }
      }
      $out = $res | ConvertTo-Json -Depth 8 -Compress
    }
  } catch { $status = 500; $out = $_.Exception.Message; Log "HATA $_" }
  try { $bytes = [Text.Encoding]::UTF8.GetBytes([string]$out); $rs.StatusCode = $status; $rs.ContentType = "$type; charset=utf-8"; $rs.OutputStream.Write($bytes, 0, $bytes.Length); $rs.Close() } catch { }
  if ($closing) { break }
  $pending = $web.GetContextAsync()
}
try { $web.Stop() } catch { }
try { $web.Close() } catch { }
[Environment]::Exit(0)
) {
    $hive = $Matches[1]
    $kind = if ($loc -match 'WOW6432Node') { 'Run32' } else { 'Run' }
    return "$($hive):\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\$kind"
  }
  if ($loc -match '^(HKCU|HKLM)\\.*Startup') {
    $hive = $Matches[1]
    return "$($hive):\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder"
  }
  return $null
}
function Get-StartupEnabled($approvalPath, $name) {
  if (-not $approvalPath) { return $true }
  $key = Get-Item -LiteralPath $approvalPath -ErrorAction SilentlyContinue
  if ($key -and ($key.GetValueNames() -contains $name)) {
    $bytes = $key.GetValue($name)
    if ($bytes -is [byte[]] -and $bytes.Length -gt 0) { return (($bytes[0] % 2) -eq 0) }
  }
  return $true
}
function Get-Startup {
  $procs = Get-Process
  $boot = Get-BootImpact
  $items = @()
  $runLocations = @(
    @{ path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; location = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKCU:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; location = 'HKCU\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; location = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' },
    @{ path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; location = 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' }
  )
  foreach ($source in $runLocations) {
    $key = Get-Item -LiteralPath $source.path -ErrorAction SilentlyContinue
    if (-not $key) { continue }
    foreach ($valueName in $key.GetValueNames()) {
      $command = [string]$key.GetValue($valueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
      $exePath = ''
      if ($command -match '^\s*"([^"]+\.exe)"') { $exePath = $Matches[1] }
      elseif ($command -match '^\s*(.+?\.exe)(?:\s|$)') { $exePath = $Matches[1].Trim('"') }
      $exe = if ($exePath) { [IO.Path]::GetFileNameWithoutExtension($exePath) } else { '' }
      $running = if ($exe) { @(Get-Process -Name $exe -ErrorAction SilentlyContinue) } else { @() }
      $publisher = if ($running.Count) { [string]$running[0].Company } elseif ($exePath -and (Test-Path -LiteralPath $exePath)) {
        try { [string](Get-Item -LiteralPath $exePath).VersionInfo.CompanyName } catch { '' }
      } else { '' }
      $approvalPath = Get-StartupApprovalPath $source.location
      $items += [pscustomobject]@{
        id = "$($source.location)|$valueName"
        name = $valueName
        location = $source.location
        command = $command
        exe = $exe
        publisher = $publisher
        running = [bool]$running
        ram = [int](($running | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
        impact = $(if ($exe -and $boot.ContainsKey($exe)) { $boot[$exe] } else { -1 })
        managed = [bool]$approvalPath
        enabled = Get-StartupEnabled $approvalPath $valueName
        approvalPath = $approvalPath
      }
    }
  }
  foreach ($entry in @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue)) {
    $name = [string]$entry.Name
    $location = [string]$entry.Location
    $command = [string]$entry.Command
    if (@($items | Where-Object { $_.name -eq $name -and $_.command -eq $command }).Count -gt 0) { continue }
    $exePath = ''
    if ($command -match '^\s*"([^"]+\.exe)"') { $exePath = $Matches[1] }
    elseif ($command -match '^\s*(.+?\.exe)(?:\s|$)') { $exePath = $Matches[1].Trim('"') }
    $exe = if ($exePath) { [IO.Path]::GetFileNameWithoutExtension($exePath) } else { '' }
    $running = if ($exe) { @(Get-Process -Name $exe -ErrorAction SilentlyContinue) } else { @() }
    $approvalPath = Get-StartupApprovalPath $location
    $items += [pscustomobject]@{
      id = "$location|$name"
      name = $name
      location = $location
      command = $command
      exe = $exe
      publisher = "$(($running | Select-Object -First 1).Company)"
      running = [bool]$running
      ram = [int](($running | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
      impact = $(if ($exe -and $boot.ContainsKey($exe)) { $boot[$exe] } else { -1 })
      managed = [bool]$approvalPath
      enabled = Get-StartupEnabled $approvalPath $name
      approvalPath = $approvalPath
    }
  }
  $items | Sort-Object { $_.ram } -Descending
}
function Card($title, $rows) { @{ title = $title; rows = @($rows | ForEach-Object { , @($_.k, $_.v) }) } }
function Row($k, $v) { @{ k = $k; v = "$v" } }
function Get-System {
  $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem; $cpu = @(Get-CimInstance Win32_Processor)[0]
  $mb = Get-CimInstance Win32_BaseBoard; $bios = Get-CimInstance Win32_BIOS; $gpus = @(Get-CimInstance Win32_VideoController); $mem = @(Get-CimInstance Win32_PhysicalMemory)
  $vol = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  $disks = foreach ($d in Get-PhysicalDisk) { Row $d.FriendlyName "$($d.HealthStatus) · $([int]($d.Size / 1GB)) GB" }
  $free = foreach ($d in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3') { Row "$($d.DeviceID) boş|$($d.DeviceID) free|$($d.DeviceID) свободно" "$([int]($d.FreeSpace / 1GB)) GB" }
  $net = foreach ($n in Get-NetAdapter -Physical | Where-Object Status -eq 'Up') { Row $n.Name $n.LinkSpeed }
  $sb = try { if (Confirm-SecureBootUEFI) { 'On' } else { 'Off' } } catch { '-' }
  $tpm = try { (Get-Tpm).TpmPresent } catch { '-' }
  $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode -ne 0)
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
      (Card 'Runtime ve sürücü durumu|Runtime and driver status|Состояние сред и драйверов' $missing))
    stats = @(@(
      (Row 'CPU kullanımı|CPU usage|Загрузка CPU' "$($cpu.LoadPercentage)%"),
      (Row 'RAM kullanımı|RAM usage|Загрузка RAM' "$([int](100 - 100 * $os.FreePhysicalMemory / $os.TotalVisibleMemorySize))%"),
      (Row 'C: doluluk|C: used|Занято на C:' "$([int](100 - 100 * $vol.FreeSpace / $vol.Size))%")) | ForEach-Object { , @($_.k, $_.v) })
    startup = @(Get-Startup) }
}
Add-Type -Namespace Lighter -Name Qos -MemberDefinition '[StructLayout(LayoutKind.Sequential)] public struct State { public uint Version, ControlMask, StateMask; } [DllImport("kernel32.dll", SetLastError=true)] public static extern bool SetProcessInformation(IntPtr h, int cls, ref State s, int size);'
function Set-EcoQos($proc) {
  # EcoQoS is a power-throttling hint, not a process-priority setting.
  $q = New-Object Lighter.Qos+State
  $q.Version = 1; $q.ControlMask = 1; $q.StateMask = 1
  if (-not [Lighter.Qos]::SetProcessInformation($proc.Handle, 4, [ref]$q, 12)) {
    $code = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
    throw "EcoQoS uygulanamadı (Windows hata kodu: $code)"
  }
}
function Invoke-Process($req) {
  $item = Get-Startup | Where-Object {
    if ($req.id) { $_.id -eq $req.id }
    else { $_.name -eq $req.name -and (-not $req.location -or $_.location -eq $req.location) }
  } | Select-Object -First 1
  if (-not $item) { throw 'Başlangıç girdisi listede bulunamadı. Listeyi yenileyip tekrar dene.' }

  if ($req.action -in @('startup-disable', 'startup-enable')) {
    if ('explorer', 'SecurityHealthSystray' -contains $item.exe) {
      throw 'Bu kritik Windows bileşeninin başlangıç durumu Lighter üzerinden değiştirilemez.'
    }
    if (-not $item.managed -or -not $item.approvalPath) {
      throw 'Bu başlangıç girdisi Windows tarafından listeleniyor ancak Lighter üzerinden yönetilemiyor.'
    }
    if ($req.action -eq 'startup-disable' -and -not $item.enabled) { return "$($item.name) başlangıçta zaten devre dışı." }
    if ($req.action -eq 'startup-enable' -and $item.enabled) { return "$($item.name) başlangıçta zaten etkin." }
    if (-not (Test-Path -LiteralPath $item.approvalPath)) {
      New-Item -Path $item.approvalPath -Force | Out-Null
    }
    $approvalKey = Get-Item -LiteralPath $item.approvalPath -ErrorAction Stop
    $oldBytes = $null
    if ($approvalKey.GetValueNames() -contains $item.name) { $oldBytes = $approvalKey.GetValue($item.name) }
    $bytes = New-Object byte[] 12
    if ($req.action -eq 'startup-disable') {
      # StartupApproved: tek değer devre dışı, kalan 8 bayt devre dışı bırakılma zamanıdır.
      $bytes[0] = [byte]3
      $fileTime = [BitConverter]::GetBytes([DateTime]::UtcNow.ToFileTimeUtc())
      [Array]::Copy($fileTime, 0, $bytes, 4, 8)
    } else {
      # 02 = etkin. Etkin durumda kalan baytlar sıfırlanır.
      $bytes[0] = [byte]2
    }
    New-ItemProperty -LiteralPath $item.approvalPath -Name $item.name -Value $bytes -PropertyType Binary -Force | Out-Null
    $stateText = if ($req.action -eq 'startup-disable') { 'devre dışı bırakıldı' } else { 'yeniden etkinleştirildi' }
    Log "Başlangıç kaydı $stateText : $($item.name) [$($item.location)]"
    return "$($item.name) başlangıç kaydı $stateText. Değişiklik bir sonraki oturum açılışında geçerli olur."
  }

  if ('explorer', 'SecurityHealthSystray' -contains $item.exe) { throw 'Bu sistem bileşeni durdurulamaz' }
  if (-not $item.exe) { throw 'Bu kayıt için çalışan işlem eşleştirilemedi.' }
  if ($req.action -eq 'stop') {
    $running = @(Get-Process -Name $item.exe -ErrorAction SilentlyContinue)
    if (-not $running) { return "$($item.name) şu anda çalışmıyor." }
    $running | Stop-Process -ErrorAction Stop
    return "$($item.name) işlemi durduruldu. Bu işlem başlangıç kaydını devre dışı bırakmaz."
  }
  $running = @(Get-Process -Name $item.exe -ErrorAction SilentlyContinue)
  if (-not $running) { throw 'Uygulama şu anda çalışmıyor; EcoQoS yalnızca çalışan işlem için uygulanabilir.' }
  $running | ForEach-Object { Set-EcoQos $_ }
  "$($item.name) işlemlerine EcoQoS güç tasarrufu ipucu uygulandı. Uygulama yeniden başlatıldığında tekrar uygulanması gerekir."
}

# Video kanal adları YouTube oEmbed bilgisinden okunur
function Get-Channels($ids) {
  $map = @{}
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  foreach ($id in $ids) {
    if ($id -notmatch '^[A-Za-z0-9_-]{11}$') { continue }
    try { $r = Invoke-WebRequest "https://www.youtube.com/oembed?format=json&url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3D$id" -TimeoutSec 4 -UseBasicParsing; $map[$id] = ([Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) | ConvertFrom-Json) | ForEach-Object { @{ author = $_.author_name; title = $_.title } } } catch { Log "Kanal adı alınamadı $id $_" }
  }
  $map
}

# Bakım merkezi: yalnızca Temp, güncelleme önbelleği ve geri dönüşüm kutusu; kişisel klasörlere dokunulmaz
function Get-TempFiles {
  $limit = (Get-Date).AddDays(-1)
  $roots = @($env:TEMP, (Join-Path $env:windir 'Temp')) | Where-Object { $_ } | Select-Object -Unique
  foreach ($p in $roots) {
    if (Test-Path -LiteralPath $p) {
      Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt $limit }
    }
  }
}
function Clear-TempFiles {
  [long]$freed = 0
  $removed = 0
  $skipped = 0
  foreach ($file in @(Get-TempFiles)) {
    try {
      $length = [long]$file.Length
      Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
      $freed += $length
      $removed++
    } catch {
      $skipped++
    }
  }
  [pscustomobject]@{ Freed = $freed; Removed = $removed; Skipped = $skipped }
}
function Get-Sum($items) { [long](($items | Measure-Object Length -Sum).Sum) }
function Get-WuFiles { Get-ChildItem "$env:windir\SoftwareDistribution\Download" -Recurse -File -Force -ErrorAction SilentlyContinue }
function Get-BinSize { $sum = 0; try { foreach ($i in (New-Object -ComObject Shell.Application).NameSpace(10).Items()) { $sum += $i.ExtendedProperty('Size') } } catch { }; [long]$sum }
function Get-Cleaned { $f = Join-Path $dir 'temizlenen.txt'; if (Test-Path $f) { [long](Get-Content $f) } else { [long]0 } }
function Get-Care {
  $vol = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  @{ temp = Get-Sum (Get-TempFiles); wu = Get-Sum (Get-WuFiles); bin = Get-BinSize; free = [long]$vol.FreeSpace; total = [long]$vol.Size; cleaned = Get-Cleaned }
}
function Invoke-Care($ids) {
  $done = @(); $freed = [long]0
  $long = @{ sfc = 'sfc /scannow'; dism = 'DISM /Online /Cleanup-Image /RestoreHealth'; disk = "Repair-Volume -DriveLetter $("$env:SystemDrive"[0]) -Scan"; store = 'DISM /Online /Cleanup-Image /AnalyzeComponentStore' }
  $run = @()
  foreach ($id in $ids) {
    try {
      if ($id -eq 'temp') { $result = Clear-TempFiles; $freed += [long]$result.Freed; $done += "Geçici dosyalar temizlendi: $($result.Removed) dosya. Atlanan: $($result.Skipped) dosya." }
      elseif ($id -eq 'dns') { Clear-DnsClientCache; $done += 'DNS önbelleği temizlendi.' }
      elseif ($id -eq 'bin') { $len = Get-BinSize; Clear-RecycleBin -Force -ErrorAction SilentlyContinue; $freed += $len - (Get-BinSize); $done += 'Geri dönüşüm kutusu boşaltıldı.' }
      elseif ($id -eq 'wu') {
        $before = Get-Sum (Get-WuFiles)
        Clear-WindowsUpdateCache
        $freed += [math]::Max([long]0, ($before - (Get-Sum (Get-WuFiles))))
        $done += 'Güncelleme önbelleği temizlendi; Windows Update servisinin önceki çalışma durumu korundu.'
      }
      elseif ($long.ContainsKey($id)) { $run += $long[$id]; $done += "$id ayrı pencerede çalışıyor." }
    } catch { $done += "$id yapılamadı: $($_.Exception.Message)"; Log "HATA bakım $id $_" }
  }
  if ($run) { Start-Process powershell.exe -ArgumentList "-NoExit -NoProfile -Command $($run -join '; ')" }
  if ($freed -gt 0) { Set-Content (Join-Path $dir 'temizlenen.txt') ((Get-Cleaned) + $freed) }
  Log "Bakım: $($ids -join ',')"
  ($done -join "`n") + "`n`nBoşaltılan alan: $([math]::Round($freed / 1MB, 1)) MB"
}

$html = @'
<!doctype html>
<html lang="tr"><head><meta charset="utf-8"><title>Lighter 1.1.0-dev.1</title>
<link href="https://fonts.googleapis.com/css2?family=Figtree:wght@400;600;800&display=swap" rel="stylesheet">
<style>
body{margin:0}
.dark{--bg:linear-gradient(to bottom,#000 0%,#02050a 50%,#081830 100%);--fg:#f4f4f5;--mut:#b4b4bc;--card:rgba(255,255,255,.07);--line:rgba(255,255,255,.12);--ac:#0078d4;--hd:#4cc2ff;--warn:#ff9d9d;--on:#fff;--solid:#0b1424}
.light{--bg:linear-gradient(to bottom,#fff 0%,#eef3fa 45%,#c3d6f0 100%);--fg:#18181b;--mut:#4b4b53;--card:rgba(255,255,255,.75);--line:rgba(0,0,0,.12);--ac:#0067c0;--hd:#005a9e;--warn:#b3261e;--on:#fff;--solid:#fff}
button{font:inherit;cursor:pointer;border:0;border-radius:99px;color:var(--fg);background:transparent;transition:background .25s,color .25s}
button:hover{background:var(--card)}
input[type=checkbox]{width:14px;height:14px;margin:0;accent-color:var(--ac);flex:none}
@keyframes f0{from{opacity:0;transform:translateY(8px)}}
@keyframes f1{from{opacity:0;transform:translateY(8px)}}
@media (prefers-reduced-motion:reduce){*{animation:none!important;transition:none!important}}
.i{position:relative;display:flex;align-items:center;gap:7px;height:22px;font-size:12.5px;white-space:nowrap;cursor:pointer}
.tip{position:absolute;left:0;top:23px;width:240px;white-space:normal;padding:10px 12px;border-radius:14px;background:var(--solid);color:var(--fg);border:1px solid var(--ac);box-shadow:0 10px 28px rgba(0,0,0,.45);transform:translateY(-6px);font-size:12px;line-height:1.35;opacity:0;pointer-events:none;transition:opacity .2s,transform .2s;z-index:5}
.i:hover .tip,.i:has(:focus-visible) .tip{opacity:1;transform:none;transition-delay:.25s}
section:nth-child(4n):not(.ag section) .tip{left:auto;right:0}
.app{height:40px;padding:0 4px;border-radius:12px;transition:background .2s}
.app:hover{background:var(--card)}
.app .tip{top:41px}
section:nth-child(4n):not(.ag section) .tip{left:auto;right:0}
.card{height:44px;gap:9px;padding:0 10px;border:1px solid;border-radius:12px;transition:background .2s,border-color .2s,transform .2s}
.card:hover{transform:translateY(-1px);border-color:var(--ac)!important}
.card:focus-within{outline:2px solid var(--hd)}
.card .tip{top:47px;left:0;right:auto}
.card:nth-of-type(4n) .tip{left:auto;right:0}
.i:hover,.i:focus-within{z-index:30}
@keyframes load{from{width:0}to{width:100%}}
html,body{width:100%;height:100%;overflow:hidden}
*{scrollbar-width:thin;scrollbar-color:rgba(128,140,170,.4) transparent}
</style>
<link rel="icon" type="image/svg+xml" href="data:image/svg+xml,%3Csvg%20xmlns%3D%22http%3A//www.w3.org/2000/svg%22%20viewBox%3D%220%200%2024%2024%22%20fill%3D%22none%22%20stroke%3D%22%234cc2ff%22%20stroke-width%3D%222.2%22%20stroke-linecap%3D%22round%22%3E%3Cpath%20d%3D%22M20%204C11%203%206%209%206%2017c8%200%2014-4%2014-13zM3%2021L15%209M9%2015h6%22/%3E%3C/svg%3E"><style>span:has(>img[data-ok]){background:transparent!important;color:transparent!important}.vid{transition:transform .22s ease,box-shadow .22s ease}.vid:hover,.vid:focus-visible{transform:scale(1.06);box-shadow:0 14px 34px rgba(0,0,0,.55);border-color:var(--ac)!important;position:relative;z-index:5}@media (prefers-reduced-motion:reduce){.vid{transition:none}}</style><style>.chip{padding:6px 16px;border:1px solid var(--line)}.vid .play{position:absolute;left:50%;top:50%;width:46px;height:46px;margin:-23px 0 0 -23px;border-radius:50%;background:rgba(0,120,212,.92);color:#fff;font-size:18px;display:flex;align-items:center;justify-content:center;opacity:0;transform:scale(.7);transition:.22s}.vid:hover .play,.vid:focus-visible .play{opacity:1;transform:none}</style><style>.orb{position:relative;width:120px;height:120px;display:flex;align-items:center;justify-content:center}.orb span{width:96px;height:96px;border-radius:50%;background:linear-gradient(145deg,#2b9bf0,#004a86);display:flex;align-items:center;justify-content:center;box-shadow:0 12px 34px rgba(0,120,212,.45);animation:float 3.5s ease-in-out infinite}.orb i{position:absolute;inset:10px;border-radius:50%;border:2px solid #2b9bf0;opacity:0;animation:ring 3s ease-out infinite}.orb i+i{animation-delay:1.5s}.orb.busy i{animation-duration:1.4s}.orb.busy i+i{animation-delay:.7s}@keyframes ring{0%{transform:scale(.85);opacity:.8}100%{transform:scale(1.45);opacity:0}}@keyframes float{50%{transform:translateY(-5px)}}button.go{height:48px;padding:0 40px;font-size:16px;font-weight:700;background:var(--ac);color:#fff;box-shadow:0 8px 24px rgba(0,120,212,.45);transition:transform .2s}button.go:hover{background:var(--ac);transform:scale(1.05)}.tile{padding:12px 14px;border-radius:16px;background:var(--card);border:1px solid var(--line);text-align:left;animation:f0 .5s ease backwards}.slide{width:40%;height:100%;border-radius:9px;background:var(--ac);animation:slide 1.3s ease-in-out infinite}@keyframes slide{0%{transform:translateX(-100%)}100%{transform:translateX(250%)}}.pulse{padding:5px 12px;border-radius:99px;border:1px solid var(--line);font-size:12px;animation:pulse 2.4s ease-in-out infinite}@keyframes pulse{0%,60%,100%{background:transparent;color:var(--mut)}30%{background:var(--ac);color:#fff}}</style><style>.hero{display:flex;align-items:center;gap:16px;flex-wrap:wrap;padding:18px 20px;border-radius:22px;background:linear-gradient(120deg,#0078d4,#00386b);color:#fff}.box{padding:14px 16px;border-radius:20px;background:var(--card);border:1px solid var(--line)}.lift{transition:transform .2s,border-color .2s}.lift:hover{transform:translateY(-3px);border-color:var(--ac)}</style><style>[style*="background:var(--ac)"],button.go,.slide,.vid .play,.orb span{background-image:linear-gradient(120deg,#0078d4,#00386b)!important}</style></head><body><div id="root"></div>
<template id="tpl">
<div class="{{theme}}" style="position:relative;width:100%;height:100vh;overflow:hidden;box-sizing:border-box;display:flex;gap:10px;padding:10px;background:var(--bg);color:var(--fg);font-family:Figtree,'Segoe UI',sans-serif;font-size:13px">
<nav style="width:{{navW}};flex:none;box-sizing:border-box;overflow:hidden;border-radius:20px;background:var(--card);padding:12px 8px;display:flex;flex-direction:column;gap:8px;transition:width .35s cubic-bezier(.4,0,.2,1)">
<div style="display:flex;align-items:center;gap:6px;height:30px;padding:0 8px;font-size:22px;font-weight:800;white-space:nowrap"><svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="var(--hd)" stroke-width="1.8" stroke-linecap="round" aria-hidden="true" style="vertical-align:-2px;flex:none"><path d="M20 4C11 3 6 9 6 17c8 0 14-4 14-13zM3 21L15 9M9 15h6"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">Lighter</span></div>
<button aria-label="{{navLabel}}" onClick="{{navToggle}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 6h16M4 12h16M4 18h16"/></svg></button>
<button onClick="{{goSys}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{sBg}};color:{{sFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M3 4h18v12H3zM8 20h8M12 16v4"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{sName}}</span></button><button onClick="{{goOpt}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{optBg}};color:{{optFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M13 2L4 14h7l-1 8 9-12h-7z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{optName}}</span></button><button onClick="{{goCare}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{cBg}};color:{{cFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="flex:none"><path d="M14 6a4 4 0 0 0-5 5l-6 6 4 4 6-6a4 4 0 0 0 5-5l-3 3-3-1-1-3z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{cName}}</span></button>
<button onClick="{{goApps}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{aBg}};color:{{aFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{aName}}</span></button><button onClick="{{goBench}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{bBg}};color:{{bFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 18a8 8 0 1 1 16 0M12 18l4-5"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{bName}}</span></button><button onClick="{{goGuide}}" style="display:flex;align-items:center;gap:9px;height:36px;padding:0 9px;white-space:nowrap;overflow:hidden;background:{{gBg}};color:{{gFg}}"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="flex:none"><path d="M4 5h6l2 2 2-2h6v14h-6l-2 2-2-2H4zM12 7v14"/></svg><span style="opacity:{{navOp}};transition:opacity .25s">{{gName}}</span></button>
</nav>
<main style="flex:1;min-width:0;min-height:0;display:flex;flex-direction:column;gap:8px">
<div style="display:flex;gap:8px">
<input aria-label="{{search}}" placeholder="{{search}}" value="{{q}}" onChange="{{type}}" style="flex:1;height:30px;border-radius:99px;border:1px solid var(--line);background:var(--card);color:var(--fg);padding:0 14px;font:inherit">
<div style="position:relative"><button aria-label="Dil" onClick="{{langToggle}}" style="height:30px;display:flex;align-items:center;gap:6px;padding:0 10px;background:var(--card)"><img src="{{langIcon}}" alt="" width="20" height="14" style="border-radius:4px">▾</button><template data-if="{{langOpen}}"><div style="position:absolute;right:0;top:34px;z-index:9;background:var(--solid);border:1px solid var(--line);border-radius:14px;padding:4px;min-width:130px;display:flex;flex-direction:column"><template data-for="{{langs}}" data-as="o"><button onClick="{{o.pick}}" style="display:flex;align-items:center;gap:8px;padding:7px 10px;background:{{o.bg}};color:{{o.fg}}"><img src="{{o.icon}}" alt="" width="20" height="14" style="border-radius:4px">{{o.name}}</button></template></div></template></div>
<div style="position:relative"><button aria-label="Tema" onClick="{{themeToggle}}" style="height:30px;display:flex;align-items:center;gap:6px;padding:0 10px;background:var(--card)"><img src="{{themeIcon}}" alt="" width="20" height="14" style="border-radius:4px">▾</button><template data-if="{{themeOpen}}"><div style="position:absolute;right:0;top:34px;z-index:9;background:var(--solid);border:1px solid var(--line);border-radius:14px;padding:4px;min-width:130px;display:flex;flex-direction:column"><template data-for="{{themes}}" data-as="o"><button onClick="{{o.pick}}" style="display:flex;align-items:center;gap:8px;padding:7px 10px;background:{{o.bg}};color:{{o.fg}}"><img src="{{o.icon}}" alt="" width="20" height="14" style="border-radius:4px">{{o.name}}</button></template></div></template></div>
</div>
<template data-if="{{isOpt}}"><div style="display:contents">
<label style="display:flex;align-items:center;gap:10px;padding:8px 14px;border-radius:14px;background:var(--card);border:1px solid var(--ac);cursor:pointer"><input type="checkbox" checked="{{rp}}" onChange="{{rpToggle}}"><span><b style="display:block">{{rpT}}</b><span style="font-size:12px;color:var(--mut)">{{rpD}}</span></span></label>
<div style="display:flex;gap:6px;align-items:center"><span style="color:var(--mut);margin-right:4px">{{rec}}</span>
<template data-for="{{presets}}" data-as="p"><button onClick="{{p.pick}}" style="flex:1;height:28px;border:1px solid var(--line)">{{p.name}}{{p.warn}}</button></template></div>
<div style="flex:1;display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:8px;align-content:start;min-height:0;overflow:auto;padding-bottom:60px;animation:{{anim}}">
<template data-for="{{groups}}" data-as="g"><section style="background:var(--card);border-radius:16px;padding:8px 10px"><div style="font-weight:800;color:var(--hd);padding-bottom:4px">{{g.name}}</div>
<template data-for="{{g.items}}" data-as="r"><label class="i"><input type="checkbox" checked="{{r.on}}" onChange="{{r.toggle}}"><span style="overflow:hidden;text-overflow:ellipsis;color:{{r.color}}">{{r.t}}</span><template data-if="{{r.perm}}"><span role="img" aria-label="{{r.permT}}" title="{{r.permT}}" style="flex:none;margin-left:auto;display:grid;place-items:center;width:20px;height:20px;border-radius:50%;color:var(--warn);border:1px solid var(--line);background:var(--card)"><svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 11h12v9H6zM9 11V8a3 3 0 0 1 6 0v3"></path></svg></span></template><span class="tip">{{r.d}}<template data-if="{{r.perm}}"><br><b style="color:var(--warn)">{{r.permT}}</b></template></span></label></template></section></template>
</div>
<div style="display:flex;gap:8px;align-items:center">
<div style="flex:1;color:var(--mut)">{{count}}</div>
<button onClick="{{clear}}" style="height:34px;padding:0 14px">{{clearT}}</button>
<button style="height:34px;padding:0 18px;border:1px solid var(--line)" onClick="{{doUndo}}">{{undo}}</button>
<button style="height:34px;padding:0 22px;background:var(--ac);color:var(--on);font-weight:600" onClick="{{doApply}}">{{apply}}</button>
</div>
</div></template>
<template data-if="{{isApps}}"><div style="display:flex;gap:6px;flex-wrap:wrap"><template data-for="{{chips}}" data-as="c"><button onClick="{{c.pick}}" style="padding:4px 12px;border:1px solid var(--line);background:{{c.bg}};color:{{c.fg}}">{{c.name}}</button></template></div>
<div class="ag" style="flex:1;min-height:0;overflow:auto;padding-bottom:110px;animation:{{anim}}">
<template data-for="{{appGroups}}" data-as="g"><section><button onClick="{{g.fold}}" style="padding:4px 8px;margin:4px 0;font-weight:800;font-size:14px;color:var(--hd)">{{g.name}}</button>
<div style="display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:6px"><template data-for="{{g.shown}}" data-as="r"><label class="i card" style="border-color:{{r.bd}};background:{{r.bg}}"><input type="checkbox" checked="{{r.on}}" onChange="{{r.toggle}}" style="position:absolute;opacity:0"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:{{r.hue}};color:#fff;font-weight:800;text-align:center;line-height:26px;position:relative">{{r.l}}<template data-if="{{r.icon}}"><img src="{{r.icon}}" data-alt="{{r.alt}}" alt="" referrerpolicy="no-referrer" style="position:absolute;inset:0;width:26px;height:26px;border-radius:6px;object-fit:contain"></template></span><span style="overflow:hidden;text-overflow:ellipsis;font-weight:600">{{r.t}}</span><span class="tip"><b>{{r.d}}</b><br>{{r.tags}}<br>{{r.lic}}<br>{{r.arch}}</span></label></template></div></section></template></div>
<div style="display:flex;justify-content:flex-end;align-items:center;gap:8px"><span style="flex:1;color:var(--mut);font-size:12px">{{umsg}}</span><button onClick="{{appClear}}" style="height:34px;padding:0 14px">{{clearT}}</button><button style="height:34px;padding:0 22px;background:var(--ac);color:var(--on);font-weight:600" onClick="{{doInstall}}">{{install}}</button><button onClick="{{update}}" style="height:34px;padding:0 22px;border:1px solid var(--ac);font-weight:600">{{updateT}}</button></div></template>
<template data-if="{{isSys}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:10px;animation:{{anim}}">
<template data-if="{{done}}"><div style="flex:none;display:flex;align-items:center;gap:12px"><h1 style="flex:1;margin:0;font-size:22px">{{sysT}}</h1><button onClick="{{scan}}" style="height:36px;padding:0 22px;border:1px solid var(--ac)">{{againT}}</button></div></template>
<template data-if="{{idle}}"><div style="margin:auto;width:100%;max-width:720px;display:flex;flex-direction:column;align-items:center;gap:16px;text-align:center;padding:10px 0">
<div class="orb"><i></i><i></i><span><svg width="46" height="46" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 4h18v12H3zM8 20h8M12 16v4M6 11h3l2-4 3 7 2-3h2"/></svg></span></div>
<div><h1 style="margin:0;font-size:28px">{{sysT}}</h1><p style="margin:8px auto 0;max-width:460px;color:var(--mut);line-height:1.55">{{heroT}}</p></div>
<button class="go" onClick="{{scan}}">{{scanT}}</button>
<div style="width:100%;display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin-top:6px"><template data-for="{{tiles}}" data-as="t"><div class="tile" style="animation-delay:{{t.d}}"><b style="display:block;color:var(--hd)">{{t.h}}</b><span style="font-size:12px;color:var(--mut)">{{t.t}}</span></div></template></div>
</div></template>
<template data-if="{{scanning}}"><div role="status" style="margin:auto;display:flex;flex-direction:column;align-items:center;gap:16px;text-align:center">
<div class="orb busy"><i></i><i></i><span><svg width="46" height="46" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" aria-hidden="true"><path d="M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM16 16l4 4"/></svg></span></div>
<b style="font-size:18px">{{wait}}</b>
<div style="width:280px;height:6px;border-radius:9px;background:var(--line);overflow:hidden"><div class="slide"></div></div>
<div style="display:flex;gap:8px;flex-wrap:wrap;justify-content:center;max-width:520px"><template data-for="{{tiles}}" data-as="t"><span class="pulse" style="animation-delay:{{t.d}}">{{t.h}}</span></template></div>
</div></template>
<template data-if="{{done}}"><div style="flex:none;display:flex;flex-direction:column;gap:12px;padding:0 4px 14px;animation:f0 .4s ease">
<div class="hero"><div style="flex:1;min-width:220px"><b style="font-size:18px;display:block">{{recT}}</b><div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:10px"><template data-for="{{specs}}" data-as="x"><span style="padding:4px 12px;border-radius:99px;background:rgba(255,255,255,.14);font-size:12px">{{x}}</span></template></div></div><button onClick="{{useRec}}" style="height:40px;padding:0 24px;background:#fff;color:#004a86;font-weight:700">{{useT}}</button></div>
<section class="box" style="border-color:var(--ac)"><div style="display:flex;align-items:center;gap:12px"><div style="flex:1"><b style="font-size:16px">{{stT}}</b><div style="color:var(--mut);font-size:12px">{{stHint}}</div></div><button onClick="{{stGo}}" style="height:34px;padding:0 20px;background:var(--ac);color:var(--on);font-weight:600">{{stGoT}}</button></div>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));column-gap:28px;margin-top:8px"><template data-for="{{stTop}}" data-as="a"><div style="display:flex;align-items:center;gap:10px;padding:8px 0;border-top:1px solid var(--line)"><span aria-hidden="true" style="flex:none;width:8px;height:8px;border-radius:50%;background:{{a.ic}}"></span><span style="flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">{{a.name}}</span><span style="color:{{a.ic}};font-size:12px">{{a.impact}}</span><span style="color:var(--mut);font-size:12px;width:62px;text-align:right">{{a.ram}}</span></div></template></div></section>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:12px"><template data-for="{{rings}}" data-as="t"><div class="box" style="display:flex;align-items:center;gap:14px"><div style="flex:none;width:68px;height:68px;border-radius:50%;background:conic-gradient({{t.g}} {{t.v}},var(--line) 0);display:flex;align-items:center;justify-content:center"><b style="width:52px;height:52px;border-radius:50%;background:var(--solid);display:flex;align-items:center;justify-content:center;font-size:15px">{{t.v}}</b></div><span style="color:var(--mut)">{{t.k}}</span></div></template></div>
<template data-if="{{full}}"><div class="box" style="display:flex;align-items:center;gap:12px;border-color:#e8890c"><span style="flex:1">⚠ {{fullT}}</span><button onClick="{{goCare}}" style="padding:6px 16px;border:1px solid var(--ac)">{{cName}}</button></div></template>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:12px"><template data-for="{{others}}" data-as="c"><section class="box lift"><div style="display:flex;align-items:center;gap:10px;margin-bottom:6px"><span style="flex:none;width:34px;height:34px;border-radius:12px;background:var(--ac);color:#fff;display:flex;align-items:center;justify-content:center"><svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{{c.ic}}"/></svg></span><b style="font-size:14px">{{c.name}}</b></div><template data-for="{{c.rows}}" data-as="r"><div style="display:flex;justify-content:space-between;gap:12px;padding:7px 0;border-top:1px solid var(--line)"><span style="color:var(--mut);min-width:0;overflow:hidden;text-overflow:ellipsis">{{r.k}}</span><span style="text-align:right;font-weight:600;color:{{r.fg}}">{{r.v}}</span></div></template></section></template></div>
</div></template>
</div></template>
<template data-if="{{isStart}}"><div style="flex:1;min-height:0;display:flex;flex-direction:column;gap:8px;animation:{{anim}}">
<div style="display:flex;align-items:center;gap:10px"><button onClick="{{back}}" style="height:32px;padding:0 14px;border:1px solid var(--line)">← {{backT}}</button><div><h1 style="margin:0;font-size:20px">{{stT}}</h1><div style="color:var(--mut);font-size:12px">{{stSum}}</div></div></div>
<div style="flex:1;min-height:0;overflow:auto;background:var(--card);border:1px solid var(--line);border-radius:18px">
<div style="display:grid;grid-template-columns:minmax(0,1fr) 60px 40px 60px 100px 310px;gap:8px;padding:10px 14px;color:var(--mut);border-bottom:1px solid var(--line)"><template data-for="{{stH}}" data-as="h"><span>{{h}}</span></template><span></span></div>
<template data-for="{{stApps}}" data-as="a"><div style="display:grid;grid-template-columns:minmax(0,1fr) 60px 40px 60px 100px 310px;gap:8px;align-items:center;padding:7px 14px;border-bottom:1px solid var(--line)">
<span style="display:flex;align-items:center;gap:8px;min-width:0"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:var(--ac);color:#fff;font-weight:800;text-align:center;line-height:26px">{{a.l}}</span><span style="min-width:0"><b style="display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{{a.name}}</b><span style="font-size:11px;color:var(--mut)">{{a.pub}}</span></span></span>
<b style="color:{{a.ic}}">{{a.impact}}</b><span>{{a.cpu}}</span><span>{{a.ram}}</span><span style="font-size:12px">{{a.status}}</span>
<span style="display:flex;gap:6px;justify-content:flex-end"><template data-if="{{a.canStop}}"><button onClick="{{a.stop}}" style="padding:4px 10px;border:1px solid var(--line)">{{a.stopT}}</button></template><template data-if="{{a.canEco}}"><button onClick="{{a.eco}}" style="padding:4px 8px;border:1px solid var(--ac);font-size:11px;white-space:nowrap">{{a.ecoT}}</button></template><template data-if="{{a.canToggleStartup}}"><button onClick="{{a.startup}}" style="padding:4px 8px;border:1px solid var(--warn);font-size:11px;white-space:nowrap">{{a.startupT}}</button></template></span></div></template></div></div></template>
<template data-if="{{searching}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:6px"><div role="status" style="color:var(--mut)">{{foundT}}</div>
<template data-if="{{none}}"><div>{{noneT}}</div></template>
<template data-for="{{found}}" data-as="f"><div style="display:flex;align-items:center;gap:10px;padding:7px 14px;border-radius:14px;background:var(--card)"><template data-if="{{f.box}}"><input type="checkbox" aria-label="{{f.t}}" checked="{{f.on}}" onChange="{{f.toggle}}"></template><span style="flex:1;min-width:0"><b style="display:block">{{f.t}}</b><span style="font-size:11px;color:var(--mut)">{{f.where}}</span></span><button onClick="{{f.open}}" style="padding:4px 14px;border:1px solid var(--line)">{{openT}} →</button></div></template></div></template>
<template data-if="{{isBench}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:10px"><style>.bw{width:100%;max-width:780px;margin:0 auto;display:flex;flex-direction:column;gap:14px;padding:0 6px 16px;box-sizing:border-box}.bp{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px}.bp button{display:flex;flex-direction:column;align-items:center;gap:6px;padding:18px 8px;border:1px solid var(--line);border-radius:20px;font-size:16px;cursor:pointer;transition:transform .25s ease,border-color .32s ease,background-color .32s ease,color .32s ease,box-shadow .32s ease}.bp button:hover{transform:translateY(-2px);border-color:var(--hd)}.bp small{font-size:12px;opacity:.8}.bc{box-shadow:inset 0 1px 0 var(--line);background:var(--card);border:1px solid var(--line);border-radius:18px;padding:18px 20px}
@keyframes benchFadeA{0%{opacity:0;transform:translate3d(0,12px,0) scale(.992);filter:blur(1.5px)}65%{opacity:.88;filter:blur(.35px)}100%{opacity:1;transform:translate3d(0,0,0) scale(1);filter:blur(0)}}
@keyframes benchFadeB{0%{opacity:0;transform:translate3d(0,12px,0) scale(.992);filter:blur(1.5px)}65%{opacity:.88;filter:blur(.35px)}100%{opacity:1;transform:translate3d(0,0,0) scale(1);filter:blur(0)}}
.bench-fade-a,.bench-fade-b{will-change:opacity,transform,filter;animation-duration:.58s;animation-timing-function:cubic-bezier(.22,1,.36,1);animation-fill-mode:both}
.bench-fade-a{animation-name:benchFadeA}
.bench-fade-b{animation-name:benchFadeB}
.bench-intro{display:flex;flex-direction:column;gap:7px;padding:2px 2px 5px}
.bench-eyebrow{font-size:10px;font-weight:800;letter-spacing:.13em;text-transform:uppercase;color:var(--hd)}
.bench-intro h2{margin:0;font-size:21px;line-height:1.25;font-weight:750;color:var(--fg)}
.bench-intro p{margin:0;max-width:680px;color:var(--mut);font-size:13px;line-height:1.6}
.bench-help{display:block;color:var(--mut);font-size:11px;line-height:1.45;margin-top:1px}
.bench-note-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:10px}
.bench-note{padding:12px 14px;border:1px solid var(--line);border-radius:13px;background:var(--solid);display:flex;flex-direction:column;gap:5px}
.bench-note b{font-size:12px;color:var(--hd)}.bench-note b.bench-eyebrow{font-size:10px;line-height:1.4;font-weight:800;letter-spacing:.13em;text-transform:uppercase;color:var(--hd)}
.bench-note span{font-size:12px;line-height:1.5;color:var(--mut)}
@media (prefers-reduced-motion:reduce){.bench-fade-a,.bench-fade-b{animation:none!important;filter:none!important;transform:none!important}}.bf{height:40px;border-radius:12px;border:1px solid var(--line);background:var(--solid);color:var(--fg);padding:0 12px;font:inherit;width:100%;box-sizing:border-box}.bn{flex:none;width:28px;height:28px;border-radius:50%;display:grid;place-items:center;font-weight:700;border:2px solid var(--line);box-sizing:border-box;transition:background-color .42s ease,border-color .42s ease,color .42s ease}</style><div class="bw">
<h1 style="margin:0;font-size:28px">Benchmark</h1>
<div class="bp"><template data-for="{{parts}}" data-as="p"><button onClick="{{p.pick}}" aria-pressed="{{p.on}}" style="background:{{p.bg}};color:{{p.fg}}"><svg width="34" height="34" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{{p.icon}}"></path></svg><b>{{p.name}}</b><small>{{p.time}}</small></button></template></div>
<div style="display:flex;padding:4px 0"><template data-for="{{steps}}" data-as="t"><div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12px;position:relative"><div style="position:absolute;top:13px;left:0;right:0;height:2px;background:{{t.c}};transition:background-color .42s ease"></div><span class="bn" style="position:relative;background:{{t.bg}};border-color:{{t.c}};color:{{t.fg}}">{{t.n}}</span><span>{{t.name}}</span></div></template></div>
<template data-if="{{s0}}"><div style="display:flex;flex-direction:column;gap:16px" class="bc bench-stage {{benchFx}}">
<div class="bench-intro"><span class="bench-eyebrow">{{introEyebrow}}</span><p>{{introDesc}}</p></div>
<template data-if="{{isCpu}}"><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:14px;align-items:start"><div style="position:relative;display:flex;flex-direction:column;gap:6px"><span class="bench-eyebrow">{{sockT}}</span><button onClick="{{sockToggle}}" aria-expanded="{{sockOpen}}" style="display:flex;justify-content:space-between;align-items:center;gap:8px;height:42px;padding:0 18px;border-radius:99px;border:1px solid var(--line);background:var(--solid);color:var(--fg);cursor:pointer;text-align:left"><span>{{sock}}</span><span aria-hidden="true">{{sockArrow}}</span></button><small class="bench-help">{{sockHelp}}</small><template data-if="{{sockOpen}}"><div style="position:absolute;top:100%;left:0;right:0;z-index:20;margin-top:6px;padding:6px;max-height:260px;overflow:auto;border-radius:18px;border:1px solid var(--line);background:var(--solid);box-shadow:0 12px 32px rgba(0,0,0,.35);display:flex;flex-direction:column;gap:2px"><template data-for="{{sockList}}" data-as="o"><button onClick="{{o.pick}}" style="flex:none;padding:9px 14px;border:0;border-radius:99px;text-align:left;cursor:pointer;background:{{o.bg}};color:{{o.fg}}">{{o.name}}</button></template></div></template></div><div style="position:relative;display:flex;flex-direction:column;gap:6px"><span class="bench-eyebrow">{{modelT}}</span><button onClick="{{modelToggle}}" aria-expanded="{{modelOpen}}" style="display:flex;justify-content:space-between;align-items:center;gap:8px;height:42px;padding:0 18px;border-radius:99px;border:1px solid var(--line);background:var(--solid);color:var(--fg);cursor:pointer;text-align:left"><span>{{modelLabel}}</span><span aria-hidden="true">{{modelArrow}}</span></button><small class="bench-help">{{modelHelp}}</small><template data-if="{{modelOpen}}"><div style="position:absolute;top:100%;left:0;right:0;z-index:20;margin-top:6px;padding:6px;max-height:260px;overflow:auto;border-radius:18px;border:1px solid var(--line);background:var(--solid);box-shadow:0 12px 32px rgba(0,0,0,.35);display:flex;flex-direction:column;gap:2px"><template data-for="{{modelList}}" data-as="o"><button onClick="{{o.pick}}" style="flex:none;padding:9px 14px;border:0;border-radius:99px;text-align:left;cursor:pointer;background:{{o.bg}};color:{{o.fg}}">{{o.name}}</button></template></div></template></div></div></template>
<template data-if="{{isRam}}"><div class="bench-note-grid"><div class="bench-note"><b class="bench-eyebrow">{{ramPerfTitle}}</b><span>{{ramPerfDesc}}</span></div><div class="bench-note"><b class="bench-eyebrow">{{ramStabilityTitle}}</b><span>{{ramStabilityDesc}}</span></div></div></template>
<template data-if="{{isSsd}}"><div style="display:flex;flex-direction:column;gap:8px"><span class="bench-eyebrow">{{specHeading}}</span><span class="bench-help">{{specT}}</span><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:10px"><template data-for="{{spec}}" data-as="q"><label style="flex:1;display:flex;flex-direction:column;gap:3px;font-size:12px">{{q.name}}<input value="{{q.v}}" onChange="{{q.set}}" class="bf"></label></template></div></div></template>
<template data-for="{{tools}}" data-as="d"><div style="display:flex;align-items:center;gap:14px;border-top:1px solid var(--line);padding-top:14px"><span aria-hidden="true" style="width:40px;height:40px;border-radius:12px;display:grid;place-items:center;background:var(--solid);border:1px solid var(--line);color:var(--hd);font-weight:800;font-size:17px;position:relative;flex:none">{{d.ini}}<img src="{{d.icon}}" data-alt="{{d.alt}}" alt="" referrerpolicy="no-referrer" style="position:absolute;inset:0;margin:auto;width:28px;height:28px;border-radius:6px;object-fit:contain;background:var(--solid)"></span><span style="flex:1;min-width:0;display:flex;flex-direction:column;gap:2px"><b>{{d.name}}</b><small style="color:var(--mut);font-size:11px">{{d.role}}</small></span><button onClick="{{d.get}}" style="padding:8px 18px;border:0;border-radius:99px;background:var(--ac);color:var(--on)">{{d.label}}</button><a href="{{d.url}}" target="_blank" rel="noopener" style="color:var(--hd)">{{siteT}} ↗</a></div></template></div></template>
<template data-if="{{s1}}"><div class="bc bench-stage {{benchFx}}"><b style="display:block;font-size:16px;padding-bottom:6px">{{timeT}}</b><template data-for="{{how}}" data-as="h"><div style="display:flex;gap:14px;align-items:center;padding-top:12px;line-height:1.5"><b class="bn" style="border-color:var(--ac);color:var(--hd)">{{h.n}}</b><span>{{h.t}}</span></div></template></div></template>
<template data-if="{{s2}}"><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:16px" class="bc bench-stage {{benchFx}}"><template data-for="{{ask}}" data-as="q"><label style="display:flex;flex-direction:column;gap:4px">{{q.name}}<input inputmode="decimal" value="{{q.v}}" onChange="{{q.set}}" class="bf"></label></template></div></template>
<template data-if="{{s3}}"><div class="bench-stage {{benchFx}}" style="display:flex;flex-direction:column;gap:8px"><b style="font-size:15px">{{who}}</b>
<div style="display:flex;gap:8px"><template data-for="{{sum}}" data-as="m"><div style="background:var(--card);border:1px solid var(--line);border-radius:18px;padding:16px;flex:1;display:flex;flex-direction:column;align-items:center;gap:6px"><span aria-hidden="true" style="flex:none;width:28px;height:28px;border-radius:50%;background:{{m.c}};color:#fff;font-weight:800;text-align:center;line-height:28px">{{m.i}}</span><b style="font-size:28px">{{m.n}}</b><span style="color:var(--mut)">{{m.name}}</span></div></template></div>
<template data-for="{{res}}" data-as="r"><div style="background:var(--card);border:1px solid var(--line);border-left:4px solid {{r.c}};border-radius:14px;padding:14px 16px;display:flex;gap:14px;align-items:flex-start"><span role="img" aria-label="{{r.tag}}" style="flex:none;width:28px;height:28px;border-radius:50%;background:{{r.c}};color:#fff;font-weight:800;text-align:center;line-height:28px">{{r.i}}</span><div style="line-height:1.5"><b style="display:block;font-size:14px">{{r.h}}</b><div>{{r.t}}</div><template data-for="{{r.tips}}" data-as="p"><div style="color:var(--mut)">→ {{p}}</div></template></div></div></template></div></template>
<div style="display:flex;justify-content:space-between;align-items:center;gap:8px"><template data-if="{{showPrev}}"><button onClick="{{prev}}" style="height:40px;padding:0 24px;border-radius:99px;border:1px solid var(--line)">{{prevT}}</button></template><span style="color:var(--warn);font-size:12px;flex:1">{{bmsg}}</span><button onClick="{{next}}" style="height:40px;padding:0 28px;border:0;border-radius:99px;background:var(--ac);color:var(--on);font-weight:600">{{nextT}}</button></div>
</div></div></template>
<template data-if="{{isCare}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:12px;padding:0 6px 16px;animation:{{anim}}">
<div style="flex:none"><h1 style="margin:0;font-size:24px">{{cTitle}}</h1><div style="color:var(--mut)">{{cSub}}</div></div>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px"><template data-for="{{cStats}}" data-as="t"><div style="background:var(--card);border:1px solid var(--line);border-radius:18px;padding:12px 14px"><span style="color:var(--mut)">{{t.k}}</span><b style="display:block;font-size:20px">{{t.v}}</b></div></template></div>
<div style="flex:none;height:8px;border-radius:9px;background:var(--line);overflow:hidden"><div style="height:100%;width:{{cUsed}};background:var(--ac)"></div></div>
<div style="flex:none;display:flex;align-items:center;gap:8px;flex-wrap:wrap"><b style="flex:1;font-size:16px">{{cCleanT}}</b><button onClick="{{cScan}}" style="height:34px;padding:0 16px;border:1px solid var(--line)">{{cScanT}}</button><button onClick="{{cGo}}" style="height:34px;padding:0 20px;background:var(--ac);color:var(--on);font-weight:600">{{cGoT}}</button></div>
<template data-for="{{cClean}}" data-as="c"><label style="flex:none;display:flex;align-items:center;gap:14px;padding:12px 16px;border-radius:16px;background:var(--card);border:1px solid {{c.bd}};cursor:pointer"><input type="checkbox" checked="{{c.on}}" onChange="{{c.toggle}}"><span style="flex:1"><span style="display:flex;align-items:center;gap:8px;flex-wrap:wrap"><b>{{c.name}}</b><template data-if="{{c.badge}}"><small style="padding:2px 7px;border-radius:8px;border:1px solid var(--warn);color:var(--warn);font-size:10px">{{c.badge}}</small></template></span><span style="color:var(--mut);font-size:12px">{{c.desc}}</span></span><b style="color:var(--hd);white-space:nowrap">{{c.size}}</b></label></template>
<b style="flex:none;font-size:16px;margin-top:6px">{{cToolT}}</b>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:10px"><template data-for="{{cTools}}" data-as="c"><div style="display:flex;flex-direction:column;gap:8px;padding:14px;border-radius:16px;background:var(--card);border:1px solid var(--line)"><b>{{c.name}}</b><span style="flex:1;color:var(--mut);font-size:12px">{{c.desc}}</span><button onClick="{{c.run}}" style="align-self:flex-start;padding:6px 16px;border:1px solid var(--ac)">{{cRunT}}</button></div></template></div>
</div></template>
<template data-if="{{isGuide}}"><div style="flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:12px;padding:0 6px 16px;animation:{{anim}}">
<div style="flex:none;display:flex;align-items:center;gap:8px;flex-wrap:wrap"><div style="flex:1;min-width:180px"><h1 style="margin:0;font-size:24px">{{gName}}</h1><div style="color:var(--mut)">{{gSub}}</div></div><template data-for="{{gchips}}" data-as="c"><button class="chip" onClick="{{c.pick}}" style="background:{{c.bg}};color:{{c.fg}}">{{c.name}}</button></template></div>
<div style="flex:none;display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:12px;padding:4px"><template data-for="{{vids}}" data-as="v"><button class="vid" onClick="{{v.pick}}" style="display:flex;flex-direction:column;text-align:left;padding:0;overflow:hidden;border-radius:18px;border:1px solid var(--line);background:var(--card)"><span style="display:block;width:100%;position:relative;aspect-ratio:16/9;background:{{v.hue}}"><img src="{{v.img}}" alt="" style="display:block;width:100%;height:100%;object-fit:cover"><span class="play" aria-hidden="true">▶</span></span><span style="display:flex;flex-direction:column;gap:6px;padding:10px 12px 12px;flex:1"><b style="font-size:13.5px;line-height:1.35;flex:1">{{v.name}}</b><span style="display:flex;justify-content:space-between;gap:8px;font-size:11px"><span style="color:var(--mut)">{{v.ch}}</span></span></span></button></template></div>
</div></template>
</main>
<template data-if="{{modal}}"><div style="position:absolute;inset:0;z-index:20;background:rgba(0,0,0,.6);display:flex;align-items:center;justify-content:center;animation:f0 .25s ease">
<div role="dialog" aria-label="{{mT}}" style="width:560px;background:var(--solid);border:1px solid var(--line);border-radius:24px;padding:22px;display:flex;flex-direction:column;gap:12px;box-shadow:0 24px 60px rgba(0,0,0,.5);animation:f1 .3s ease">
<h2 style="margin:0;font-size:20px">{{mT}}</h2>
<div style="display:flex;gap:10px"><div style="flex:1;min-width:0;background:var(--card);border-radius:14px;padding:10px;overflow:auto;max-height:230px;line-height:1.7"><b style="color:var(--hd)">{{addT}}</b><template data-for="{{adds}}" data-as="x"><div>{{x.t}}</div></template></div><div style="flex:1;min-width:0;background:var(--card);border-radius:14px;padding:10px;overflow:auto;max-height:230px;line-height:1.7"><b style="color:var(--mut)">{{delT}}</b><template data-for="{{dels}}" data-as="x"><div>{{x.t}}</div></template></div></div>
<template data-if="{{warn}}"><div style="border:1px solid var(--warn);border-radius:14px;padding:10px;line-height:1.45;max-height:100px;overflow:auto"><b style="color:var(--warn)">⚠ {{warnT}}</b><div>{{warnList}}</div><div style="color:var(--mut)">{{warnD}}</div></div></template>
<div style="display:flex;justify-content:flex-end;gap:8px"><button onClick="{{close}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{no}}</button><button onClick="{{confirm}}" style="height:36px;padding:0 24px;background:var(--ac);color:var(--on);font-weight:600">{{ok}}</button></div>
</div></div></template>
<template data-if="{{vOpen}}"><div style="position:fixed;inset:0;z-index:45;background:rgba(0,0,0,.7);display:flex;align-items:center;justify-content:center;padding:16px;box-sizing:border-box"><div role="dialog" aria-label="{{vName}}" style="width:700px;max-width:100%;max-height:100%;overflow:auto;background:var(--solid);border:1px solid var(--ac);border-radius:24px;animation:f0 .3s ease"><a href="{{vUrl}}" target="_blank" rel="noopener" style="display:block;position:relative"><img src="{{vImg}}" alt="" style="display:block;width:100%;aspect-ratio:16/9;object-fit:cover"><span style="position:absolute;inset:0;display:flex;align-items:center;justify-content:center;font-size:54px;color:#fff;text-shadow:0 2px 12px #000">▶</span></a><div style="padding:16px 22px;line-height:1.6"><h2 style="margin:0;font-size:20px">{{vName}}</h2><div style="color:var(--mut)">{{vCh}}</div><p style="margin:14px 0;padding:12px 16px;border-radius:16px;background:var(--card);border-left:4px solid var(--ac);font-size:15px">{{vIntro}}</p><template data-if="{{vHas}}"><b style="color:var(--hd)">Videoda neler var?</b><template data-for="{{vParts}}" data-as="q"><div style="display:flex;gap:12px;margin-top:10px;padding:10px 12px;border-radius:14px;background:var(--card)"><span style="flex:none;width:26px;height:26px;border-radius:9px;background:var(--ac);color:var(--on);font-weight:800;display:flex;align-items:center;justify-content:center">{{q.n}}</span><div><b style="display:block">{{q.h}}</b><span style="color:var(--mut)">{{q.t}}</span></div></div></template></template><template data-if="{{vHasNote}}"><div style="margin-top:12px;padding:10px 14px;border-radius:14px;border:1px solid #e8890c">⚠ {{vNote}}</div></template><p style="margin:12px 0 0;word-break:break-all"><a href="{{vUrl}}" target="_blank" rel="noopener" style="color:var(--hd)">{{vUrl}}</a></p><div style="display:flex;justify-content:flex-end;gap:8px;margin-top:14px"><button onClick="{{vClose}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{vShut}}</button><a href="{{vUrl}}" target="_blank" rel="noopener" style="padding:8px 20px;border-radius:99px;background:var(--ac);color:var(--on);text-decoration:none">▶ {{vT}}</a></div></div></div></div></template><template data-if="{{dlg}}"><div style="position:absolute;inset:0;z-index:50;background:rgba(0,0,0,.6);display:flex;align-items:center;justify-content:center"><div role="dialog" aria-label="{{dT}}" style="width:460px;background:var(--solid);border:1px solid var(--line);border-radius:24px;padding:22px;animation:f0 .25s ease"><h2 style="margin:0 0 10px;font-size:19px">{{dT}}</h2><div style="white-space:pre-line;max-height:300px;overflow:auto;line-height:1.5">{{dX}}</div><div style="display:flex;justify-content:flex-end;gap:8px;margin-top:14px"><button onClick="{{dClose}}" style="height:36px;padding:0 20px;border:1px solid var(--line)">{{dNo}}</button><template data-if="{{dAsk}}"><button onClick="{{dRun}}" style="height:36px;padding:0 22px;background:var(--ac);color:var(--on)">{{dYes}}</button></template></div></div></div></template></div></template>
<script>
class DCLogic { setState(o){ this.state={...this.state,...o}; schedule(); } }
let app, queued=false; const tpl=document.getElementById('tpl');
function schedule(){ if(!queued){ queued=true; queueMicrotask(draw); } }
const get=(s,p)=>p.trim().split('.').reduce((o,k)=>o==null?o:o[k],s);
const fill=(t,s)=>{ const one=t.match(/^\{\{([^}]*)\}\}$/); return one?get(s,one[1]):t.replace(/\{\{([^}]*)\}\}/g,(_,p)=>get(s,p)??''); };
function build(n,s,out){
  if(n.nodeType===3){ out.push({text:String(fill(n.nodeValue,s)??'')}); return; }
  if(n.nodeType!==1) return;
  if(n.localName==='template'){
    const kids=[...n.content.childNodes];
    if(n.dataset.for){ (get(s,n.dataset.for.slice(2,-2))||[]).forEach(x=>kids.forEach(k=>build(k,{...s,[n.dataset.as]:x},out))); }
    else if(fill(n.dataset.if,s)) kids.forEach(k=>build(k,s,out));
    return;
  }
  const v={tag:n.localName,ns:n.namespaceURI,attrs:{},ev:{},kids:[]};
  for(const a of n.attributes){ const val=fill(a.value,s);
    if(a.name.startsWith('on')) v.ev[a.name.slice(2)]=val;
    else if(a.name==='value'||a.name==='checked') v[a.name]=val;
    else if(val!=null && val!==false) v.attrs[a.name]=String(val); }
  n.childNodes.forEach(k=>build(k,s,v.kids)); out.push(v);
}
function make(v){ if(v.text!==undefined) return document.createTextNode(v.text); return document.createElementNS(v.ns,v.tag); }
function patch(parent,list){
  list.forEach((v,i)=>{ let el=parent.childNodes[i];
    const same=el && (v.text!==undefined ? el.nodeType===3 : el.localName===v.tag);
    if(!same){ const fresh=make(v); el?parent.replaceChild(fresh,el):parent.appendChild(fresh); el=fresh; }
    if(v.text!==undefined){ if(el.nodeValue!==v.text) el.nodeValue=v.text; return; }
    const prev=el._a||{}; el._a=v.attrs;
    for(const k in prev) if(!(k in v.attrs)) el.removeAttribute(k);
    for(const k in v.attrs) if(prev[k]!==v.attrs[k]){ el.setAttribute(k,v.attrs[k]); if(k==='src'){ el.style.visibility=''; el._tried=0; el.removeAttribute('data-ok'); } }
    el._h=v.ev; el._on=el._on||{};
    for(const e in v.ev){ const type=e==='change'&&el.localName==='input'&&el.type!=='checkbox'?'input':e;
      if(!el._on[type]){ el._on[type]=1; el.addEventListener(type,x=>el._h[e]&&el._h[e](x)); } }
    if(el.localName!=='textarea') patch(el,v.kids);
    if(v.value!==undefined && el.value!==String(v.value??'')) el.value=v.value??'';
    if(v.checked!==undefined) el.checked=!!v.checked;
  });
  while(parent.childNodes.length>list.length) parent.lastChild.remove();
}
function draw(){ queued=false; const vals=app.renderVals(), out=[]; tpl.content.childNodes.forEach(n=>build(n,vals,out)); patch(document.getElementById('root'),out); }
document.addEventListener('error',e=>{ const el=e.target; if(el.tagName!=='IMG') return;
  const alts=(el.getAttribute('data-alt')||'').split('|').filter(Boolean); const i=el._tried||0; if(i<alts.length){ el._tried=i+1; el.src=alts[i]; } else el.style.visibility='hidden'; },true);
document.addEventListener('load',e=>{ const el=e.target; if(el.tagName==='IMG'){ el.style.visibility=''; el.setAttribute('data-ok',''); } },true);


// TR|EN|RU|açıklama|ön ayar (m=minimal s=standart g=oyuncu a=dikkatli)
const G = [
['Gizlilik|Privacy|Приватность',['Reklam kimliğini kapat|Disable ad ID|Откл. рекламный ID|Uygulamaların seni reklam için tanımasını sağlayan kimliği kapatır. Reklam sayısı aynı kalır ama sana özel olmaz.~Disables your ad ID; ads stay but aren’t personal.~Отключает рекламный ID: реклама не персональная.|m','Telemetriyi azalt|Reduce telemetry|Меньше телеметрии|Microsoft’a gönderilen kullanım ve hata verilerini en aza indirir.~Minimises usage and error data sent to Microsoft.~Минимум данных об использовании для Microsoft.|m','Etkinlik geçmişi kapalı|No activity history|Без журнала действий|Açtığın dosya, site ve uygulamaların kaydını tutmayı durdurur.~Stops recording the files, sites and apps you open.~Не записывает открытые файлы, сайты и программы.|s','Konumu kapat|Disable location|Откл. геолокацию|Konum bilgisini kapatır. Harita, hava durumu ve cihaz bulma çalışmayabilir.~Turns off location; maps and weather may not work.~Отключает геолокацию; карты и погода могут не работать.|a','Başlat önerilerini gizle|Hide suggestions|Скрыть советы|Başlat menüsünde çıkan uygulama tavsiyelerini ve tanıtımları gizler.~Hides app suggestions in the Start menu.~Скрывает советы приложений в меню «Пуск».|m','Tüketici özelliklerini kapat|No consumer features|Без рекламных функций|Windows’un sen istemeden oyun ve uygulama yüklemesini engeller.~Stops Windows installing apps you didn’t ask for.~Windows не устанавливает приложения без спроса.|s','Store arama önerileri|No Store suggestions|Без советов Store|Aramada bilgisayarında olmayan Store uygulamalarının önerilmesini durdurur.~No Store app suggestions in search.~Без предложений из Store в поиске.|s','Windows AI kapalı|Disable Windows AI|Откл. ИИ Windows|Recall gibi yapay zekâ özelliklerini kapatır.~Turns off AI features such as Recall.~Отключает функции ИИ, например Recall.|a','Telemetri görevlerini kapat|No telemetry tasks|Откл. задачи телеметрии|Arka planda belirli saatlerde veri toplayan görevleri devre dışı bırakır.~Disables scheduled data collection tasks.~Отключает плановые задачи сбора данных.|s','İpucu ve reklamları kapat|No tips and ads|Без советов и рекламы|Kilit ekranı, bildirim ve Ayarlar’daki ipuçlarını ve reklamları gizler.~Hides tips and ads on lock screen and Settings.~Убирает советы и рекламу на экране блокировки и в параметрах.|m','Cihazımı bul kapalı|No Find My Device|Откл. поиск устройства|Kayıp cihazını haritada bulma özelliğini kapatır. Çalınırsa yerini göremezsin.~You can’t locate a lost or stolen device.~Потерянное устройство нельзя будет найти.|a','Ayar eşitlemeyi kapat|No settings sync|Без синхронизации|Tema ve tercihlerin diğer bilgisayarlarına aktarılmaz.~Preferences aren’t synced to your other PCs.~Настройки не переносятся на другие ПК.|a','Geri bildirim isteklerini kapat|No feedback prompts|Без запросов отзывов|Windows’un arada çıkan “bizi değerlendirin” sorularını durdurur.~Stops “rate us” prompts.~Отключает запросы отзывов.|s','Uygulama takibini kapat|No app tracking|Без слежки за запуском|Başlat menüsünün hangi uygulamayı ne sıklıkta açtığını izlemesini kapatır.~Stops tracking which apps you launch.~Не отслеживает запуск приложений.|s','Yazma verisi toplamayı kapat|No typing data|Без сбора ввода|Yazdıklarından ve el yazından kişisel sözlük oluşturulmasını durdurur.~No personal dictionary from your typing.~Не создаёт словарь из вашего ввода.|s','Pano eşitlemeyi kapat|No clipboard sync|Без синхр. буфера|Kopyaladığın metinler diğer cihazlarına ve buluta gönderilmez.~Copied text isn’t sent to other devices.~Буфер обмена не отправляется в облако.|s']],
['Performans|Performance|Скорость',['Saydamlığı kapat|No transparency|Без прозрачности|Pencerelerdeki yarı saydam görünümü kapatır. Zayıf ekran kartlarında biraz rahatlatır.~Turns off see-through window effects.~Отключает полупрозрачность окон.|s','Animasyonları kapat|No animations|Без анимации|Pencere açılıp kapanma efektlerini kapatır. Geçişler anında olur.~Windows open and close instantly.~Окна открываются мгновенно.|s','Arka plan uygulamaları|Limit background apps|Фоновые приложения|Uygulamaların kapalıyken çalışmasını kısıtlar. Bildirimler gecikebilir.~Limits apps running when closed; notifications may lag.~Ограничивает фоновые приложения; уведомления могут запаздывать.|a','Hazırda bekletmeyi kapat|No hibernation|Без гибернации|Hazırda bekletme dosyasını silerek disk alanı açar. Bu mod artık kullanılamaz.~Frees disk space; hibernation becomes unavailable.~Освобождает место; гибернация станет недоступна.|a','Servisleri elle başlat|Services to manual|Службы вручную|Bazı servisler açılışta değil, yalnızca ihtiyaç olunca başlar.~Some services start only when needed.~Часть служб запускается только при необходимости.|a','Görsel efektler: performans|Best performance visuals|Эффекты: скорость|Gölge ve efektleri azaltır. Görünüm sadeleşir.~Fewer shadows and effects, plainer look.~Меньше теней и эффектов.|g','Başlangıç programları|Startup apps|Автозагрузка|Bilgisayarla birlikte açılan programları gösterir; gereksizleri kapatabilirsin.~Shows startup programs so you can trim them.~Показывает автозагрузку, чтобы убрать лишнее.|','Bellek sıkıştırma kapalı|No memory compression|Без сжатия памяти|RAM sıkıştırmayı kapatır. RAM’in azsa bilgisayar yavaşlayabilir.~May slow the PC if you have little RAM.~При малом объёме ОЗУ ПК может замедлиться.|a','Hızlı başlatmayı kapat|No fast startup|Без быстрого запуска|Bilgisayar tamamen kapanır. Sürücü sorunlarını önleyebilir, açılış uzayabilir.~Full shutdown; boot may take longer.~Полное выключение; запуск может быть дольше.|','Uykuda ağı kapat|No standby network|Без сети во сне|Uykudayken internet bağlantısını keserek pil tüketimini azaltır.~Saves battery by disconnecting during sleep.~Экономит батарею, отключая сеть во сне.|a','Menü gecikmesini azalt|Faster menus|Быстрые меню|Alt menülerin açılmadan önceki bekleme süresini kısaltır.~Submenus open sooner.~Подменю открываются быстрее.|g','Güç kısıtlamasını kapat|No power throttling|Без троттлинга|Windows’un arka plan işlemlerini yavaşlatmasını engeller. Pil daha çabuk biter.~No background slowdown; battery drains faster.~Без замедления фона; батарея садится быстрее.|g','SysMain’i kapat|Disable SysMain|Откл. SysMain|Sık kullanılan programları önceden yükleyen servisi kapatır. Etkisi sisteme göre değişir.~Stops program preloading; effect varies.~Отключает предзагрузку программ; эффект разный.|a','Arama dizinini kapat|No search indexing|Без индексации|Dosya dizini oluşturmayı durdurur. Arka plan disk kullanımı azalır, arama yavaşlar.~Less disk activity, but slower file search.~Меньше нагрузки на диск, но поиск медленнее.|a','Edge arka planda çalışmasın|No Edge background|Edge без фона|Edge’i kapattığında arka planda çalışmaya devam etmesini engeller.~Edge won’t keep running after you close it.~Edge не работает после закрытия.|s']],
['Oyun|Gaming|Игры',['Oyun modunu aç|Enable Game Mode|Игровой режим|Oyun sırasında güncelleme gibi arka plan işlerini sınırlar.~Limits background work while gaming.~Ограничивает фоновые задачи во время игры.|g','Arka plan kaydı kapalı|No game recording|Без фоновой записи|Oyunlarını arka planda sürekli kaydetmeyi durdurur.~Stops constant recording of your games.~Отключает постоянную запись игр.|g','Fare ivmesini kapat|No mouse accel|Без ускорения мыши|Fareyi hızlı oynattığında imlecin fazladan hızlanmasını kapatır. Nişan almak tutarlı olur.~Pointer no longer speeds up with fast movement.~Курсор не ускоряется при резких движениях.|g','GPU zamanlaması|GPU scheduling|Планирование GPU|Ekran kartının kendi işlerini kendisinin sıralamasını açar. Destekleyen donanım gerekir.~GPU schedules its own work; needs support.~Видеокарта сама планирует задачи; нужна поддержка.|g','Yapışkan tuşları kapat|No sticky keys|Без залипания клавиш|Shift’e art arda basınca çıkan uyarı penceresini kapatır.~No pop-up when pressing Shift repeatedly.~Без окна при частом нажатии Shift.|g','Game Bar kapalı|Disable Game Bar|Откл. Game Bar|Win+G ile açılan oyun panelini kapatır.~Turns off the Win+G game panel.~Отключает игровую панель Win+G.|g','Pencereli oyun iyileştirme|Windowed game boost|Оконный режим игр|Pencere modundaki oyunlarda görüntü gecikmesini azaltabilir.~May lower delay in windowed games.~Может снизить задержку в оконных играх.|g','MPO kapalı|Disable MPO|Откл. MPO|Ekranda titreme veya siyah ekran yaşıyorsan yardımcı olabilir.~May help with flicker or black screens.~Может помочь при мерцании или чёрном экране.|a','Zamanlayıcı çözünürlüğü|Timer resolution|Разрешение таймера|Sistem zamanlayıcısını hızlandırır. Güç tüketimi artar, kazancı belirsizdir.~Higher power use, uncertain gain.~Больше расход энергии, польза не гарантирована.|a','USB güç tasarrufunu kapat|No USB suspend|Без сна USB|USB aygıtların güç tasarrufuna geçip kopmasını önler.~Stops USB devices dropping to save power.~USB-устройства не отключаются ради экономии.|g','Tam ekran iyileştirmesi kapalı|No fullscreen optim.|Без оптим. экрана|Tam ekran oyunlarda Windows iyileştirmesini kapatır. Yalnızca sorun varsa dene.~Try only if a full-screen game has issues.~Пробуйте только при проблемах в игре.|a']],
['Temizlik|Cleanup|Очистка',['Geçici dosyaları sil|Delete temp files|Удалить temp-файлы|Programların bıraktığı geçici dosyaları siler. Silinenler geri gelmez.~Deletes temporary files for good.~Безвозвратно удаляет временные файлы.|m','Disk temizleme|Disk cleanup|Очистка диска|Windows’un disk temizleme aracını çalıştırarak gereksiz dosyaları siler.~Runs Windows Disk Cleanup.~Запускает очистку диска Windows.|s','Geri dönüşümü boşalt|Empty recycle bin|Очистить корзину|Geri dönüşüm kutusundaki her şeyi kalıcı olarak siler.~Permanently empties the recycle bin.~Навсегда очищает корзину.|','Güncelleme artıkları|Update leftovers|Остатки обновлений|İndirilmiş eski güncelleme dosyalarını temizler.~Removes old downloaded updates.~Удаляет старые файлы обновлений.|s','DNS önbelleğini temizle|Flush DNS|Сброс DNS|Kayıtlı site adreslerini sıfırlar. Siteler açılmıyorsa yardımcı olur.~Resets cached addresses if sites won’t open.~Сбрасывает кэш адресов, если сайты не открываются.|s','Depolama Algısı|Storage Sense|Контроль памяти|Windows’un gereksiz dosyaları kendiliğinden silme özelliğini ayarlar.~Configures automatic file cleanup.~Настраивает автоочистку файлов.|','Ayrılmış depolamayı kapat|No reserved storage|Без резерва диска|Güncellemeler için ayrılan birkaç GB alanı geri alır.~Reclaims several GB kept for updates.~Возвращает несколько ГБ, занятых под обновления.|a','Bileşen deposu temizliği|Component cleanup|Очистка компонентов|Artık kullanılmayan eski sistem bileşenlerini siler.~Removes unused old system components.~Удаляет старые компоненты системы.|a','SSD TRIM çalıştır|Run SSD TRIM|TRIM для SSD|SSD’ye boş alanları bildirir ve performansını korur.~Tells the SSD which space is free.~Сообщает SSD о свободном месте.|s']],
['Ağ|Network|Сеть',['Cloudflare DNS|Cloudflare DNS|DNS Cloudflare|Site adreslerini çözen sunucuyu Cloudflare (1.1.1.1) yapar.~Uses Cloudflare DNS (1.1.1.1).~Использует DNS Cloudflare (1.1.1.1).|a','Google DNS|Google DNS|DNS Google|Site adreslerini çözen sunucuyu Google (8.8.8.8) yapar.~Uses Google DNS (8.8.8.8).~Использует DNS Google (8.8.8.8).|','IPv4 öncelikli|Prefer IPv4|Приоритет IPv4|IPv6 açık kalır ama bağlantıda önce IPv4 kullanılır.~IPv6 stays on but IPv4 goes first.~IPv6 включён, но IPv4 в приоритете.|a','Teredo’yu kapat|Disable Teredo|Откл. Teredo|Eski bir IPv6 tünelini kapatır. Bazı Xbox bağlantıları etkilenebilir.~Closes an old tunnel; may affect Xbox.~Отключает старый туннель; может влиять на Xbox.|a','Güncelleme paylaşımı kapalı|No P2P updates|Без P2P-обновлений|İndirdiğin güncellemelerin başka bilgisayarlara paylaşılmasını durdurur.~Doesn’t share updates with other PCs.~Не раздаёт обновления другим ПК.|s','Ağ kartı güç tasarrufu|No NIC power saving|Без энергосбер. сети|Ağ kartının güç tasarrufu için uykuya geçmesini önler.~Network card won’t sleep to save power.~Сетевая карта не засыпает.|a']],
['Görünüm|Appearance|Вид',['Dosya uzantıları|Show extensions|Расширения файлов|Dosya adlarının sonundaki .exe, .txt gibi uzantıları gösterir.~Shows endings such as .exe and .txt.~Показывает .exe, .txt и другие расширения.|m','Gizli dosyalar|Show hidden files|Скрытые файлы|Normalde saklanan dosya ve klasörleri görünür yapar.~Makes hidden files visible.~Показывает скрытые файлы.|s','Klasik sağ tık|Classic right-click|Старое меню|Sağ tıkta “Daha fazla seçenek” demeden tüm menüyü gösterir.~Full right-click menu at once.~Сразу полное контекстное меню.|s','Görev çubuğu solda|Taskbar left|Панель слева|Başlat ve uygulama simgelerini görev çubuğunun soluna alır.~Moves taskbar icons to the left.~Значки панели задач слева.|','Araçları kaldır|Remove widgets|Убрать виджеты|Görev çubuğundaki hava durumu ve haber panelini kaldırır.~Removes the weather and news panel.~Убирает панель погоды и новостей.|s','Siyah Windows teması|Windows dark mode|Тёмная тема Windows|Windows ve uyumlu uygulamaları koyu renge alır.~Dark colours for Windows and apps.~Тёмные цвета Windows и приложений.|','Sağ tıkla görevi sonlandır|End task on right-click|Завершить задачу|Donan programı görev çubuğundan sağ tıkla kapatmanı sağlar.~Close a frozen app from the taskbar.~Закрытие зависшей программы с панели задач.|s','Kilit ekranını kapat|No lock screen|Без экрана блокировки|Açılışta resimli kilit ekranını atlar.~Skips the picture lock screen.~Пропускает экран блокировки.|','Açılışta Num Lock|Num Lock on boot|Num Lock при старте|Bilgisayar açıldığında sayı tuşları etkin olur.~Number pad is on at startup.~Цифровая клавиатура включена при старте.|']],
['Sadeleştirme|Debloat|Лишнее',['OneDrive’ı kaldır|Remove OneDrive|Удалить OneDrive|OneDrive’ı kaldırır. Önce dosyalarının bilgisayarda olduğundan emin ol.~Check your files are on this PC first.~Сначала убедитесь, что файлы есть на ПК.|','Copilot’u kaldır|Remove Copilot|Удалить Copilot|Windows’un yapay zekâ yardımcısını kaldırır.~Removes the Windows AI assistant.~Удаляет ИИ-помощника Windows.|a','Bing aramasını kapat|No Bing search|Без Bing в поиске|Başlat’ta arama yaparken internet sonuçlarını göstermez.~No web results in Start search.~Без интернет-результатов в поиске.|m','Xbox uygulamaları|Remove Xbox apps|Удалить Xbox|Xbox uygulamalarını kaldırır. Game Pass kullanıyorsan seçme.~Skip if you use Game Pass.~Не выбирайте, если есть Game Pass.|a','Edge’i hafiflet|Debloat Edge|Упростить Edge|Edge’deki alışveriş, öneri ve tanıtım özelliklerini kapatır.~Turns off shopping and promo features.~Отключает покупки и рекламные функции.|a','Hazır uygulamaları kaldır|Remove bloatware|Удалить лишние приложения|Windows’la gelen ve seçtiğin hazır uygulamaları siler.~Removes preinstalled apps you pick.~Удаляет выбранные встроенные приложения.|a','Edge’i kaldır|Remove Edge|Удалить Edge|Edge tarayıcısını kaldırır. Bazı uygulamalar etkilenebilir.~Some apps may be affected.~Некоторые приложения могут пострадать.|','Brave’i hafiflet|Debloat Brave|Облегчить Brave|Brave’deki ödül, cüzdan gibi ek özellikleri kapatır.~Turns off rewards, wallet and extras.~Отключает награды, кошелёк и прочее.|','Edge yapay zekâsı kapalı|No Edge AI|Без ИИ в Edge|Edge’deki yapay zekâ düğmesi ve özelliklerini kapatır.~Turns off Edge AI features.~Отключает функции ИИ в Edge.|s','Paint ve Not Defteri AI|No Paint/Notepad AI|Без ИИ в Paint|Paint ve Not Defteri’ndeki yapay zekâ araçlarını kapatır.~Turns off AI tools in Paint and Notepad.~Отключает ИИ в Paint и Блокноте.|','Sürücü yazılımı kurulmasın|No companion apps|Без приложений устройств|Aygıt taktığında üreticinin ek programının kendiliğinden kurulmasını engeller.~No extra maker apps when you plug in devices.~Программы производителей не ставятся сами.|s']],
['Güvenlik|Security|Защита',['SmartScreen açık|Keep SmartScreen|SmartScreen вкл.|Zararlı dosya ve sitelere karşı uyaran korumayı açık tutar.~Keeps warnings for harmful files and sites.~Сохраняет защиту от вредных файлов и сайтов.|s','Otomatik oynatma kapalı|No AutoPlay|Без автозапуска|USB veya disk takıldığında içeriğin kendiliğinden çalışmasını engeller.~Drives don’t auto-run when connected.~Диски не запускаются автоматически.|s','Uzak Masaüstü kapalı|No Remote Desktop|Без удал. доступа|Başkasının bu bilgisayara uzaktan bağlanmasını kapatır.~Blocks remote connections to this PC.~Запрещает удалённое подключение.|a','Sistem dosyası onarımı|Repair system files|Восстановить файлы|Bozuk Windows dosyalarını SFC ve DISM ile tarayıp onarır. Uzun sürebilir.~Scans and repairs files; can take long.~Проверяет и чинит файлы; это долго.|']],
['Güncelleme|Updates|Обновления',['Özellik güncellemesi ertele|Delay features|Отложить версии|Yeni Windows sürümlerinin hemen kurulmasını erteler.~Delays new Windows versions.~Откладывает новые версии Windows.|a','Sürücü güncellemesi kapalı|No driver updates|Без драйверов|Windows Update sürücü yüklemez. Sürücüleri kendin güncellemelisin.~You must update drivers yourself.~Драйверы придётся обновлять самому.|a','Otomatik yeniden başlatma|No auto restart|Без авторестарта|Sen oturumdayken güncelleme için yeniden başlatmayı engeller.~No restart while you’re signed in.~Без перезагрузки во время работы.|s','Güncellemeleri duraklat|Pause updates|Пауза обновлений|Güncellemeleri geçici olarak durdurur. Güvenlik yamaları da gecikir.~Security patches are delayed too.~Патчи безопасности тоже задержатся.|']]
];
const U = {
tr:['Tümü','Ara','Önerilen Ön Ayarlar',['Minimal','Standart','Gelişmiş'],'Beyaz tema','Siyah tema','Uygula','Geri al',' ayar seçili'],
en:['All','Search','Recommended presets',['Minimal','Standard','Advanced'],'Light','Dark','Apply','Undo',' selected'],
ru:['Все','Поиск','Рекомендуемые наборы',['Минимум','Стандарт','Продвинутый'],'Светлая','Тёмная','Применить','Отменить',' выбрано']
};
// Rehber eklemek için: [başlık, metin]
const R = {
tr:[['Geri yükleme noktasına nasıl dönülür?','Win+R tuşlarına bas, rstrui yaz ve Enter’a bas. Listeden Lighter’ın oluşturduğu noktayı seçip adımları izle.'],['Ayarları güvenle uygulama','Geri yükleme noktasını açık bırak, birkaç ayarı birden uygulayıp bilgisayarı yeniden başlat ve her şeyin çalıştığını kontrol et.'],['Başlangıç programlarını azaltma','Ctrl+Shift+Esc ile Görev Yöneticisi’ni aç, Başlangıç uygulamaları bölümünden gerekmeyenleri devre dışı bırak.']],
en:[['How to roll back to a restore point','Press Win+R, type rstrui and press Enter. Pick the point Lighter created and follow the steps.'],['Applying settings safely','Keep the restore point on, apply a few settings at a time, restart and check that everything works.'],['Trimming startup apps','Open Task Manager with Ctrl+Shift+Esc and disable what you don’t need under Startup apps.']],
ru:[['Как вернуться к точке восстановления','Нажмите Win+R, введите rstrui и нажмите Enter. Выберите точку, созданную Lighter, и следуйте шагам.'],['Как безопасно применять настройки','Не отключайте точку восстановления, применяйте по несколько настроек, перезагружайтесь и проверяйте работу.'],['Как сократить автозагрузку','Откройте диспетчер задач (Ctrl+Shift+Esc) и отключите лишнее в разделе «Автозагрузка».']]
};
const APPS = [["Tarayıcılar|Browsers|Браузеры",[["Brave","Web tarayıcısı/Web browser/Веб-браузер"],["Edge","Web tarayıcısı/Web browser/Веб-браузер"],["Zen Browser","Web tarayıcısı/Web browser/Веб-браузер"],["Vivaldi","Web tarayıcısı/Web browser/Веб-браузер"],["Firefox","Web tarayıcısı/Web browser/Веб-браузер"],["Helium","Web tarayıcısı/Web browser/Веб-браузер"],["LibreWolf","Web tarayıcısı/Web browser/Веб-браузер"]]],["Oyun|Gaming|Игры",[["Steam","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Epic Games Launcher","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Battle.net","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["EA App","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["Ubisoft Connect","Oyun mağazası ve başlatıcı/Game store and launcher/Магазин и лаунчер"],["CurseForge","Mod yöneticisi/Mod manager/Менеджер модов"],["Modrinth","Mod yöneticisi/Mod manager/Менеджер модов"]]],["Donanım Araçları|Hardware tools|Железо",[["HWiNFO","Donanım bilgisi ve sensörler/Hardware info and sensors/Сведения и датчики"],["HWMonitor","Sıcaklık ve voltaj izler/Temperatures and voltages/Температуры и напряжения"],["CPU-Z","İşlemci bilgisi/Processor details/Сведения о процессоре"],["GPU-Z","Ekran kartı bilgisi/Graphics card details/Сведения о видеокарте"],["CrystalDiskMark","Disk hız testi/Disk speed test/Тест скорости диска"],["CrystalDiskInfo","Disk sağlığı/Disk health/Здоровье диска"],["MSI Afterburner","Ekran kartı ayarı ve izleme/GPU tuning and monitoring/Разгон и мониторинг"],["NVIDIA App","NVIDIA sürücü ve ayarları/NVIDIA drivers and settings/Драйверы NVIDIA"],["AMD Software Adrenalin","AMD sürücü ve ayarları/AMD drivers and settings/Драйверы AMD"],["Ryzen Master","Ryzen işlemci ayarı/Ryzen tuning/Настройка Ryzen"],["Display Driver Uninstaller","Ekran sürücüsünü temiz kaldırır/Clean GPU driver removal/Чистое удаление драйвера"],["OpenRGB","RGB ışık kontrolü/RGB lighting control/Управление подсветкой"],["NVCleanstall","Sade NVIDIA sürücü kurulumu/Slim NVIDIA driver install/Лёгкая установка драйвера"],["Cinebench R23","İşlemci performans testi/CPU benchmark/Тест процессора"],["ZenTimings","Ryzen RAM zamanlamaları/Ryzen RAM timings/Тайминги памяти Ryzen"],["Process Lasso","İşlem önceliği yönetimi/Process priority manager/Приоритеты процессов"],["FurMark","GPU stres testi/GPU stress test/Стресс-тест GPU"],["3DMark Demo","Ücretsiz GPU grafik benchmarkı/Free GPU graphics benchmark/Бесплатный графический тест GPU"],["Prime95","İşlemci ve RAM kararlılık testi/CPU and RAM stability test/Тест стабильности CPU и памяти"],["AIDA64","Sistem bilgisi ve bellek testi/System info and memory test/Сведения и тест памяти"],["CapFrameX","Kare süresi ölçümü ve analizi/Frametime capture and analysis/Анализ времени кадра"],["NVIDIA G-SYNC Tweaks","G-SYNC ayar aracı/G-SYNC tweaking tool/Настройка G-SYNC"],["SCS Killer","Oyun gölgelendiricilerini önceden derler/Precompiles game shaders/Заранее компилирует шейдеры"],["UltraPlus Manager","Ultra+ oyun modlarını kurar/Installs Ultra+ game mods/Ставит моды Ultra+"],["NVIDIA Profile Inspector","Gizli sürücü profili ayarları/Hidden driver profile settings/Скрытые настройки драйвера"],["PureType","OLED ekranda yazı netliği/Sharper text on OLED/Чёткий текст на OLED"],["MacType","Yazı tipi görünümünü değiştirir/Changes font rendering/Меняет отрисовку шрифтов"]]],["Dosya|Files|Файлы",[["WizTree","Disk alanı analizi/Disk space analyser/Анализ места на диске"],["Everything","Anında dosya arama/Instant file search/Мгновенный поиск"],["Files","Modern dosya yöneticisi/Modern file manager/Современный проводник"],["Explorer++","Sekmeli dosya gezgini/Tabbed file explorer/Проводник с вкладками"],["Revo Uninstaller","Programı kalıntısız kaldırır/Removes leftovers too/Удаление без остатков"],["Bulk Crap Uninstaller","Toplu program kaldırma/Bulk uninstaller/Массовое удаление"],["Google Drive","Bulut depolama/Cloud storage/Облачное хранилище"],["Dropbox","Bulut depolama/Cloud storage/Облачное хранилище"],["qBittorrent","Torrent istemcisi/Torrent client/Торрент-клиент"],["WinRAR","Arşiv açma ve sıkıştırma/Archive tool/Архиватор"],["7-Zip","Arşiv açma ve sıkıştırma/Archive tool/Архиватор"],["Internet Download Manager","İndirme yöneticisi (ücretli)/Download manager (paid)/Менеджер загрузок (платный)"]]],["Multimedya|Multimedia|Мультимедиа",[["FxSound","Ses iyileştirici/Sound enhancer/Улучшение звука"],["Equalizer APO","Sistem ekolayzırı/System-wide equaliser/Системный эквалайзер"],["Peace Equalizer","Equalizer APO arayüzü/Interface for Equalizer APO/Интерфейс для APO"],["Voicemeeter","Sanal ses mikseri/Virtual audio mixer/Виртуальный микшер"],["Audacity","Ses düzenleyici/Audio editor/Редактор звука"],["AIMP","Müzik oynatıcı/Music player/Аудиоплеер"],["FFmpeg","Video ve ses dönüştürme aracı/Audio and video converter/Конвертер видео"],["mpv","Video oynatıcı/Video player/Видеоплеер"],["VLC","Video oynatıcı/Video player/Видеоплеер"],["ShareX","Ekran görüntüsü ve kayıt/Screenshots and recording/Скриншоты и запись"],["HDRShot","HDR ekran görüntüsü/HDR screenshots/HDR-скриншоты"],["GIMP","Resim düzenleyici/Image editor/Редактор изображений"],["OBS Studio","Yayın ve ekran kaydı/Streaming and recording/Стримы и запись"]]],["İletişim|Communication|Общение",[["WhatsApp Desktop","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Discord","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Telegram","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["TeamSpeak 3","Mesajlaşma ve sesli sohbet/Chat and voice/Чат и голос"],["Zoom","Görüntülü toplantı/Video meetings/Видеовстречи"],["TeamViewer","Uzaktan bağlantı/Remote access/Удалённый доступ"],["AnyDesk","Uzaktan bağlantı/Remote access/Удалённый доступ"]]],["Geliştirici|Developer|Разработка",[["Blender","3B modelleme/3D modelling/3D-моделирование"],["Claude Desktop","Masaüstünde Claude/Claude on desktop/Claude на ПК"],["Claude Code","Terminalde kod yardımcısı/Coding agent in terminal/ИИ-помощник для кода"],["Codex","Terminalde kod yardımcısı/Coding agent in terminal/ИИ-помощник для кода"],["Git","Sürüm kontrolü/Version control/Контроль версий"],["Git Extensions","Git arayüzü/Git interface/Оболочка Git"],["GitHub Desktop","Git arayüzü/Git interface/Оболочка Git"],["FFmpeg","Video ve ses dönüştürme aracı/Audio and video converter/Конвертер видео"],["Notepad++","Kod ve metin editörü/Code and text editor/Редактор кода"],["VS Code","Kod ve metin editörü/Code and text editor/Редактор кода"],["Visual Studio 2022","Geliştirme ortamı/Full IDE/Среда разработки"],["Python","Programlama ortamı/Programming runtime/Среда выполнения"],["NodeJS","Programlama ortamı/Programming runtime/Среда выполнения"],["NodeJS LTS","Programlama ortamı/Programming runtime/Среда выполнения"],["Ollama","Yerel yapay zekâ modelleri/Local AI models/Локальные модели ИИ"],["LM Studio","Yerel yapay zekâ modelleri/Local AI models/Локальные модели ИИ"]]],["Microsoft Araçları|Microsoft tools|Инструменты Microsoft",[["PowerToys","Windows ek araçları/Extra Windows utilities/Утилиты Windows"],[".NET Desktop Runtime 10",".NET bileşeni/.NET component/Компонент .NET"],[".NET Desktop Runtime",".NET bileşeni/.NET component/Компонент .NET"],[".NET Runtime",".NET bileşeni/.NET component/Компонент .NET"],[".NET SDK",".NET bileşeni/.NET component/Компонент .NET"],[".NET Framework 3.5",".NET bileşeni/.NET component/Компонент .NET"],["ASP.NET Core Runtime",".NET bileşeni/.NET component/Компонент .NET"],["Visual C++ Redistributable","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Edge WebView2 Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Windows SDK","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Windows App SDK Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["DirectX End-User Runtime","Programların ihtiyaç duyduğu bileşen/Component many apps need/Нужный программам компонент"],["Autoruns","Açılışta çalışanları gösterir/Shows what runs at startup/Показывает автозагрузку"]]],["Ağ ve İnternet|Network|Сеть",[["Wireshark","Ağ trafiği analizi/Traffic analysis/Анализ трафика"],["NetLimiter","Uygulama hız sınırlama/Per-app bandwidth limits/Лимит скорости"],["Advanced IP Scanner","Ağdaki cihazları tarar/Scans network devices/Сканер сети"],["Angry IP Scanner","Ağdaki cihazları tarar/Scans network devices/Сканер сети"],["Cloudflare WARP","VPN ile bağlantı/VPN connection/VPN-подключение"],["Proton VPN","VPN ile bağlantı/VPN connection/VPN-подключение"]]],["Kişiselleştirme|Customisation|Персонализация",[["Windhawk","Windows modları/Windows mods/Моды для Windows"],["Twinkle Tray","Monitör parlaklığı/Monitor brightness/Яркость монитора"],["EarTrumpet","Uygulama bazlı ses/Per-app volume/Громкость по приложениям"],["AutoHotkey","Kısayol ve otomasyon/Hotkeys and automation/Горячие клавиши"],["StartAllBack","Başlat menüsü özelleştirme/Start menu customiser/Настройка меню «Пуск»"],["Start11","Başlat menüsü özelleştirme/Start menu customiser/Настройка меню «Пуск»"],["TranslucentTB","Saydam görev çubuğu/See-through taskbar/Прозрачная панель"],["Rainmeter","Masaüstü araçları/Desktop widgets/Виджеты стола"],["PowerToys","Windows ek araçları/Extra Windows utilities/Утилиты Windows"]]]];
const META = {"Prime95":["FTG","",""],"FurMark":["F","k",""],"3DMark Demo":["F","",""],"AIDA64":["P","p",""],"Brave":["FO","y","a"],"Edge":["F","y","a"],"Zen Browser":["FO","y","a"],"Vivaldi":["F","y","a"],"Firefox":["FO","y","a"],"Helium":["FO","y",""],"LibreWolf":["FO","y","a"],"Steam":["F","",""],"Epic Games Launcher":["F","",""],"Battle.net":["F","",""],"EA App":["F","",""],"Ubisoft Connect":["F","",""],"CurseForge":["F","",""],"Modrinth":["FO","",""],"HWiNFO":["MTG","k",""],"HWMonitor":["MT","k",""],"CPU-Z":["FT","",""],"GPU-Z":["FT","",""],"CrystalDiskMark":["FOT","y",""],"CrystalDiskInfo":["FOT","y",""],"MSI Afterburner":["FG","",""],"NVIDIA App":["F","",""],"AMD Software Adrenalin":["F","",""],"Ryzen Master":["FG","",""],"Display Driver Uninstaller":["FTG","",""],"OpenRGB":["FOT","y",""],"NVCleanstall":["FG","",""],"Cinebench R23":["F","",""],"ZenTimings":["FOTG","y",""],"Process Lasso":["MG","",""],"CapFrameX":["FOG","y",""],"SCS Killer":["FG","",""],"UltraPlus Manager":["F","",""],"NVIDIA Profile Inspector":["FOTG","y",""],"MacType":["FOG","y",""],"WizTree":["MT","k",""],"Everything":["FT","y","a"],"Files":["FO","y","a"],"Explorer++":["FOT","y",""],"Revo Uninstaller":["M","",""],"Bulk Crap Uninstaller":["FOT","y",""],"Google Drive":["M","",""],"Dropbox":["M","",""],"qBittorrent":["FO","y",""],"WinRAR":["PT","p","a"],"7-Zip":["FOT","y","a"],"Internet Download Manager":["P","p",""],"FxSound":["FO","y",""],"Equalizer APO":["FOG","y",""],"Peace Equalizer":["F","",""],"Voicemeeter":["FG","k",""],"Audacity":["FO","y",""],"AIMP":["FT","y",""],"FFmpeg":["FOTG","y",""],"mpv":["FOTG","y",""],"VLC":["FOT","y",""],"ShareX":["FOT","y",""],"GIMP":["FO","y",""],"OBS Studio":["FOT","y","a"],"WhatsApp Desktop":["F","",""],"Discord":["M","",""],"Telegram":["FO","y",""],"TeamSpeak 3":["M","",""],"Zoom":["M","",""],"TeamViewer":["M","k",""],"AnyDesk":["MT","k",""],"Blender":["FOT","y","a"],"Claude Desktop":["M","",""],"Claude Code":["G","",""],"Codex":["OG","",""],"Git":["FOTG","y","a"],"Git Extensions":["FO","y",""],"GitHub Desktop":["FO","y","a"],"Notepad++":["FOT","y","a"],"VS Code":["FT","y","a"],"Visual Studio 2022":["MG","k","a"],"Python":["FOG","y","a"],"NodeJS":["FOG","y","a"],"NodeJS LTS":["FOG","y","a"],"Ollama":["FOG","y","a"],"LM Studio":["FG","y",""],"PowerToys":["FO","y","a"],".NET Desktop Runtime 10":["FO","y","a"],".NET Desktop Runtime":["FO","y","a"],".NET Runtime":["FO","y","a"],".NET SDK":["FOG","y","a"],".NET Framework 3.5":["F","",""],"ASP.NET Core Runtime":["FO","y","a"],"Visual C++ Redistributable":["F","","a"],"Edge WebView2 Runtime":["F","","a"],"Windows SDK":["FG","","a"],"Windows App SDK Runtime":["F","","a"],"DirectX End-User Runtime":["F","",""],"Autoruns":["FTG","",""],"Wireshark":["FOG","y","a"],"NetLimiter":["PG","p",""],"Advanced IP Scanner":["F","",""],"Angry IP Scanner":["FOT","y",""],"Cloudflare WARP":["M","",""],"Proton VPN":["M","",""],"Windhawk":["FOG","y",""],"Twinkle Tray":["FO","y",""],"EarTrumpet":["FO","y",""],"AutoHotkey":["FOG","y",""],"StartAllBack":["P","p",""],"Start11":["P","p",""],"TranslucentTB":["FO","y",""],"Rainmeter":["FO","y",""]};
// Rehber videoları: sırayla her rehberin bağlantısını yaz
const VIDEOS = ['','',''];
// Videolar: [YouTube kimliği, başlık, kanal, özet]
const VID = [["Sb5excrfbHk","Monitörünün renklerini bozan ayar","",["Konu: Windows’taki “Uygulamalar için rengi otomatik yönet” özelliği monitörün renklerini fark etmeden bozabiliyor.","Kontrol et: Ayarlar → Sistem → Ekran bölümünden bu özelliğin açık olup olmadığına bak.","Renkler soluk ya da farklı görünüyorsa kapatıp açarak karşılaştır."]],["2ei1STveLYc","Her PC oyuncusunun duyması gereken 12 ipucu","techless",["Konu: PC’de oyun oynayanlara yönelik 12 ipucu.","Türkçe altyazı videoda mevcut.","12 ipucunun ayrıntılı dökümü henüz eklenmedi."]],["5mWMP96UdGU","G-Sync, FreeSync ve V-Sync: düşük gecikme için doğru ayar","",["Ne işe yarar: G-Sync / FreeSync monitörü ekran kartıyla eşitler ve görüntü yırtılmasını (tearing) önler. Yanlış ayarlanırsa gecikmeyi ciddi biçimde artırabilir.","Yapma: FPS’i monitörün tam yenileme hızına sabitleme (240 Hz’de 240 FPS). FPS eşitleme aralığında kalmaz ve yırtılma sürer.","Dikkat: G-Sync + V-Sync açıkken sınır koymazsan sistem düz V-Sync gibi davranır; videodaki ölçümde gecikme 25–26 ms civarında.","Yöntem 1: G-Sync ve V-Sync açık, oyunda NVIDIA Reflex “On + Boost”. Reflex FPS’i kendiliğinden sınırlar (240 Hz’de 224).","Yöntem 2: G-Sync ve V-Sync açık, FPS sınırı yenileme hızının 3 altı (240 Hz’de 237). Oyun içi sınırlayıcı tercih edilir; RTSS ya da NVIDIA sürücüsü de olur.","En düşük gecikme: sınırsız FPS + Reflex, eşitleme kapalı. Fark küçüktür ve yırtılma olur; ikisini de deneyip seç."]],["Lu6X6lhSU_U","CS2 FPS artırma rehberi","CS2 Kitchen",["Konu: CS2’de FPS artırma rehberi.","Kapsam: otomatik Windows kurulumundan Load Line Calibration (LLC) ayarına kadar uzanıyor.","Dikkat: LLC bir BIOS voltaj ayarıdır; Lighter voltaj ayarı önermez, bu bölümü kendi sorumluluğunda değerlendir."]],["bI0WaBPpGzc","Oyun için en hızlı USB portu","CS2 Kitchen",["Konu: Oyunda giriş gecikmesi en düşük USB portunu bulmak (8:35).","Bölümler: test yöntemi; işlemciye bağlı, yonga setine bağlı ve USB hub portlarının karşılaştırması; tüm portların tek tek testi.","Ayrıca MSI modu, kesme önceliği ve yoklama hızının (polling rate) gecikmeye etkisi ele alınıyor."]],["lRrVmrAfro4","CS2 için klavye ayarları rehberi","CS2 Kitchen",["Konu: CS2 için klavye ayarları.","Bölümler: subtick sisteminin girişleri nasıl işlediği, micro strafing ile counter strafing farkı, rapid trigger ve tuş algılama mesafesi, tepki süresi testi.","Sonunda 1000 Hz ile 8000 Hz karşılaştırması ve önerilen klavye ayarları var."]],["cbvdf8PPwJo","NVIDIA Denetim Masası ve G-Sync ayar rehberi","",["Bağlantı: mümkünse DisplayPort kullan; monitör menüsünden Adaptive Sync / FreeSync / VRR’yi aç.","Ekran: en yüksek çözünürlük ve yenileme hızı, RGB, çıkış aralığı “Tam”. G-Sync yalnızca tam ekran modunda açık.","Windows: Oyun Modu açık; grafik ayarlarında pencereli oyun iyileştirmesi açık.","3D ayarları: düşük gecikme modu Ultra, güç yönetimi “Maksimum performans”, gölgelendirici önbelleği “Sınırsız”, Vulkan/OpenGL sunum yöntemi DXGI.","FPS sınırı: yenileme hızının 3 altı (240 Hz’de 237, 120 Hz’de 117). Rekabetçi oyunlarda o oyuna özel V-Sync, FPS sınırı ve düşük gecikme modunu kapat.","Gelişmiş: RTSS’te Reflex sınırlayıcısı ya da Special K kullanımı ve düşük FPS telafisinin (LFC) çalışma mantığı anlatılıyor."]],["j08cAZGMhTM","NVIDIA App nasıl ayarlanmalı?","Hardware Unboxed",["Konu: NVIDIA App’in nasıl ayarlanması gerektiği.","Bölümler: en uygun ekran ayarları (02:10), en uygun grafik ayarları (07:27), NVIDIA katmanı (12:32) ve RTX HDR (15:30).","Aynı içeriğin yazılı hali TechSpot’ta da yayımlanmış."]],["r87cOPfXIyA","AMD Software (Adrenalin) için en iyi ayarlar","Hardware Unboxed",["Ekran: önce Windows’tan en yüksek yenileme hızını seç. AMD’de FreeSync / VRR’yi aç, GPU ölçeklemeyi kapalı bırak.","Renk: RGB 4:4:4 tam aralık; monitör desteklemiyorsa renk derinliğini 8 bite indir. Diğer renk ayarlarına dokunma.","FSR: RDNA3 ve RDNA4 kartlarda FSR yükseltme açık kalsın (FSR 3.1 → FSR 4). RDNA4’te kare üretimi yükseltmesini ayrıca aç. Durumu Alt+R katmanından kontrol et.","Kapalı tut: HYPR-RX, Radeon Super Resolution, Fluid Motion Frames, Enhanced Sync ve Radeon Boost.","Duruma göre: Anti-Lag oyun bazında; bulanık oyunlarda Image Sharpening 2; basit FPS sınırı için Chill’in iki değerini eşitle.","Araçlar: Ctrl+Shift+O performans göstergesi, Ctrl+Shift+E kayıt. Kayıtta kalite için AV1, kolay düzenleme için H.264."]],["mOSHbCGyJ9c","DLSS 4.5: yenilikler, K / M / L ön ayarları ve açma rehberi","",["Yenilik: ikinci nesil Transformer modeli ile daha temiz kenarlar ve daha kararlı görüntü. 6X’e kadar dinamik kare üretimi yalnızca RTX 50 serisinde.","Ön ayarlar: K en hafifi (kalite/dengeli), M performans modu için (yaklaşık %3–5 FPS maliyeti), L ultra performans için en ağırı. RTX 20/30’da M ve L daha çok yük bindirir; K mantıklı.","Açma: sürücüyü güncelle → NVIDIA App → Grafik → DLSS geçersiz kılma → “Önerilen” (ya da özel olarak M / L). Oyunda Performans veya Ultra Performans seç.","Kontrol: NVIDIA katmanında (Alt+Z) istatistiklere DLSS ön ayar göstergesini ekle.","Açılmıyorsa: sürücüyü DDU ile temiz kur ve oyunun ayar dosyasını sil (önce yedekle).","Test: RTX 5080 ile 4K’da fark en çok ince ayrıntılarda görülüyor; FPS farkı küçük, bazı sahnelerde gölgelenme sürüyor."]]];
const CLASH = [['Cloudflare DNS','Google DNS'],['IPv4 öncelikli','IPv6’yı tamamen kapat']];
const pick = (on,k) => { const nm = key => { const [g,i] = key.split('-'); return G[g][1][i].split('|')[0]; }; const n = {...on,[k]:!on[k]}; if(n[k]) CLASH.filter(c => c.includes(nm(k))).forEach(c => Object.keys(n).forEach(o => { if(o!==k && c.includes(nm(o))) n[o]=false; })); return n; };
const IRR = ['OneDrive’ı kaldır','Copilot’u kaldır','Xbox uygulamaları','Hazır uygulamaları kaldır','Araçları kaldır','Geçici dosyaları sil','Geri dönüşümü boşalt','Güncelleme artıkları','Sistem dosyası onarımı'];
const MIN = 'Reklam kimliğini kapat;Telemetriyi azalt;Başlat önerilerini gizle;Tüketici özelliklerini kapat;İpucu ve reklamları kapat;Bing aramasını kapat;Dosya uzantıları'.split(';');
const STD = [...MIN, ...'Etkinlik geçmişi kapalı;Geri bildirim isteklerini kapat;Uygulama takibini kapat;Yazma verisi toplamayı kapat;Telemetri görevlerini kapat;Güncelleme paylaşımı kapalı;Otomatik yeniden başlatma;Otomatik oynatma kapalı;SmartScreen açık;Disk temizleme;Güncelleme artıkları;SSD TRIM çalıştır;Sağ tıkla görevi sonlandır;Sürücü yazılımı kurulmasın;Edge arka planda çalışmasın;DNS önbelleğini temizle'.split(';')];
const SETS = [MIN, STD, [...STD, ...'Oyun modunu aç;Arka plan kaydı kapalı;Fare ivmesini kapat;Yapışkan tuşları kapat;GPU zamanlaması;Pencereli oyun iyileştirme;Servisleri elle başlat;Menü gecikmesini azalt;Windows AI kapalı;Edge yapay zekâsı kapalı;Paint ve Not Defteri AI;Copilot’u kaldır;Edge’i hafiflet;Klasik sağ tık;Gizli dosyalar;Araçları kaldır;IPv4 öncelikli;Saydamlığı kapat;Animasyonları kapat;Görsel efektler: performans;Arka plan uygulamaları;Hazırda bekletmeyi kapat;Hızlı başlatmayı kapat;Güç kısıtlamasını kapat;Uykuda ağı kapat;USB güç tasarrufunu kapat;Ağ kartı güç tasarrufu;Game Bar kapalı;Konumu kapat;Ayar eşitlemeyi kapat;Pano eşitlemeyi kapat;Depolama Algısı;Ayrılmış depolamayı kapat;Bileşen deposu temizliği;Cloudflare DNS;Teredo’yu kapat;Hazır uygulamaları kaldır;Brave’i hafiflet;Uzak Masaüstü kapalı'.split(';')]];
const TAG = {F:['Ücretsiz','Free','Бесплатно'],P:['Ücretli','Paid','Платно'],O:['Açık Kaynak','Open source','Открытый код'],M:['Freemium','Freemium','Freemium'],T:['Taşınabilir','Portable','Портативная'],G:['Gelişmiş Kullanıcı','Power user','Опытным']};
const XT = [['doğrulanmadı','Ticari kullanım','serbest','kişisel kullanım ücretsiz, ticari koşullu','ücretli lisans gerekir'],['not verified','Commercial use','allowed','free for personal use, conditions for business','paid licence required'],['не проверено','Коммерч. использование','разрешено','бесплатно лично, для бизнеса условия','нужна платная лицензия']];
// Taslaktaki örnek veri; PowerShell sürümünde bilgisayardan okunacak. Sütunlar: tr|en|ru
const SYS = [
['İşlemci|Processor|Процессор',[['Model','Örnek işlemci|Sample CPU|Пример'],['Çekirdek / iş parçacığı|Cores / threads|Ядра / потоки','8 / 16'],['Hız|Clock|Частота','4.2 GHz'],['Sıcaklık|Temperature|Температура','48 °C'],['Sanallaştırma|Virtualisation|Виртуализация','Açık|On|Вкл.']]],
['Ekran kartı|Graphics card|Видеокарта',[['Model','Örnek ekran kartı|Sample GPU|Пример'],['VRAM','8 GB'],['Sürücü|Driver|Драйвер','Güncelleme var|Update available|Есть обновление'],['Sıcaklık|Temperature|Температура','42 °C']]],
['Bellek|Memory|Память',[['Toplam|Total|Всего','16 GB'],['Tür ve hız|Type and speed|Тип и частота','DDR5 · 5600 MT/s'],['Dolu yuva|Slots used|Занято слотов','2 / 4'],['XMP / EXPO','Kapalı|Off|Выкл.']]],
['Anakart ve BIOS|Motherboard and BIOS|Плата и BIOS',[['Anakart|Motherboard|Плата','Örnek model|Sample model|Пример'],['BIOS','F5'],['BIOS tarihi|BIOS date|Дата BIOS','12.03.2026'],['Önyükleme|Boot mode|Загрузка','UEFI']]],
['Windows',[['Sürüm|Edition|Выпуск','Windows 11 Pro 25H2'],['Etkinleştirme|Activation|Активация','Etkin|Active|Активна'],['Açık kalma|Uptime|Время работы','3 h 20 min'],['Güç planı|Power plan|Электропитание','Dengeli|Balanced|Сбалансированный']]],
['Güvenlik|Security|Безопасность',[['Secure Boot','Açık|On|Вкл.'],['TPM','2.0'],['Defender','Açık|On|Вкл.'],['Güvenlik duvarı|Firewall|Брандмауэр','Açık|On|Вкл.']]],
['Diskler|Disks|Диски',[['SSD (C:) · 1 TB','İyi · 412 GB boş|Good · 412 GB free|Хорошо · 412 ГБ'],['HDD (D:) · 2 TB','Dikkat · 150 GB boş|Caution · 150 GB free|Внимание · 150 ГБ'],['TRIM','Açık|On|Вкл.']]],
['Ağ ve ekran|Network and display|Сеть и экран',[['Bağlantı|Connection|Подключение','Ethernet · 1 Gbps'],['DNS','Otomatik|Automatic|Авто'],['Ekran|Display|Экран','2560×1440 · 60 Hz'],['Desteklenen|Supported|Поддерживается','165 Hz']]],
['Başlangıç uygulamaları|Startup apps|Автозагрузка',[['Steam','Yüksek etki|High impact|Высокое влияние'],['Discord','Orta etki|Medium impact|Среднее влияние'],['OneDrive','Orta etki|Medium impact|Среднее влияние']]],
['Eksik runtime ve sürücü|Missing runtimes and drivers|Чего не хватает',[['Visual C++ Redistributable','Eksik|Missing|Нет'],['.NET Desktop Runtime 10','Eksik|Missing|Нет'],['Ses sürücüsü|Audio driver|Звуковой драйвер','Güncelleme var|Update available|Есть обновление']]]
];
const STATS = [['CPU kullanımı|CPU usage|Загрузка CPU','12%'],['RAM kullanımı|RAM usage|Загрузка RAM','46%'],['GPU kullanımı|GPU usage|Загрузка GPU','4%'],['C: doluluk|C: used|Занято на C:','59%']];
// ad, yayıncı, etki (3 yüksek), CPU %, RAM MB — örnek veri
const ST = [['OneDrive','Microsoft',2,1,140],['Steam','Valve',3,2,420],['NVIDIA App','NVIDIA',1,0,60],['Discord','Discord Inc.',3,1,380],['Epic Games Launcher','Epic Games',3,2,310],['Microsoft Teams','Microsoft',2,1,260],['Spotify','Spotify AB',2,1,210],['Windows Güvenliği','Microsoft',1,0,20]];
// İşlemciler: soket → [önek, model ekleri]
const CPUS = {
'LGA1151 (6.–7. / 6th–7th)':[['Celeron G','3900 3920 3930 3950'],['Pentium G','4400 4500 4520 4560 4600 4620'],['Core i3-','6098P 6100 6100T 6300 6300T 6320 7100 7100T 7300 7320 7350K'],['Core i5-','6400 6400T 6402P 6500 6500T 6600 6600K 6600T 7400 7400T 7500 7500T 7600 7600K 7600T'],['Core i7-','6700 6700K 6700T 7700 7700K 7700T']],
'LGA1151 (8.–9. / 8th–9th)':[['Celeron G','4900 4920 4930 4950'],['Pentium Gold G','5400 5420 5500 5600 5620'],['Core i3-','8100 8100T 8300 8350K 9100 9100F 9300 9320 9350K 9350KF'],['Core i5-','8400 8400T 8500 8500T 8600 8600K 9400 9400F 9400T 9500 9500F 9600 9600K 9600KF'],['Core i7-','8086K 8700 8700K 8700T 9700 9700F 9700K 9700KF 9700T'],['Core i9-','9900 9900K 9900KF 9900KS 9900T']],
'LGA1200':[['Celeron G','5900 5905 5920 5925'],['Pentium Gold G','6400 6405 6500 6600 6605'],['Core i3-','10100 10100F 10105 10105F 10300 10305 10320 10325'],['Core i5-','10400 10400F 10500 10600 10600K 10600KF 11400 11400F 11500 11600 11600K 11600KF'],['Core i7-','10700 10700F 10700K 10700KF 11700 11700F 11700K 11700KF'],['Core i9-','10850K 10900 10900F 10900K 10900KF 11900 11900F 11900K 11900KF']],
'LGA1700':[['Pentium Gold G','7400'],['Celeron G','6900'],['Intel ','300'],['Core i3-','12100 12100F 12300 13100 13100F 14100 14100F'],['Core i5-','12400 12400F 12500 12600 12600K 12600KF 13400 13400F 13500 13600 13600K 13600KF 14400 14400F 14500 14600 14600K 14600KF'],['Core i7-','12700 12700F 12700K 12700KF 13700 13700F 13700K 13700KF 14700 14700F 14700K 14700KF'],['Core i9-','12900 12900F 12900K 12900KF 12900KS 13900 13900F 13900K 13900KF 13900KS 14900 14900F 14900K 14900KF 14900KS']],
'LGA1851':[['Core Ultra 5 ','225 225F 235 245 245K 245KF 250K_Plus 250KF_Plus'],['Core Ultra 7 ','265 265F 265K 265KF 270K_Plus'],['Core Ultra 9 ','285 285K']],
'AM4':[['Athlon ','200GE 220GE 240GE 3000G'],['Ryzen 3 ','1200 1300X 2200G 3100 3200G 3300X 4100 4300G 5300G'],['Ryzen 5 ','1400 1500X 1600 1600X 1600_AF 2400G 2600 2600X 3400G 3500 3500X 3600 3600X 3600XT 4500 4600G 5500 5500GT 5500X3D 5600 5600G 5600GT 5600T 5600X 5600X3D 5600XT'],['Ryzen 7 ','1700 1700X 1800X 2700 2700X 3700X 3800X 3800XT 4700G 5700 5700G 5700X 5700X3D 5800X 5800X3D 5800XT'],['Ryzen 9 ','3900 3900X 3900XT 3950X 5900 5900X 5900XT 5950X']],
'AM5':[['Ryzen 3 ','8300G'],['Ryzen 5 ','7400F 7500F 7600 7600X 7600X3D 8400F 8500G 8600G 9500F 9600 9600X'],['Ryzen 7 ','7700 7700X 7800X3D 8700F 8700G 9700X 9800X3D 9850X3D'],['Ryzen 9 ','7900 7900X 7900X3D 7950X 7950X3D 9900X 9900X3D 9950X 9950X3D 9950X3D2']]
};
// Ekran kartları: model:referans güç (W)
const GPUS = Object.fromEntries(Object.entries({
NVIDIA:['GT ','1030:30','GTX ','1050:75,1050 Ti:75,1060 3GB:120,1060 6GB:120,1070:150,1070 Ti:180,1080:180,1080 Ti:250,1630:75,1650:75,1650 SUPER:100,1660:120,1660 SUPER:125,1660 Ti:120','RTX ','2060:160,2060 SUPER:175,2070:175,2070 SUPER:215,2080:215,2080 SUPER:250,2080 Ti:250,3050:130,3060:170,3060 Ti:200,3070:220,3070 Ti:290,3080:320,3080 Ti:350,3090:350,3090 Ti:450,4060:115,4060 Ti:160,4070:200,4070 SUPER:220,4070 Ti:285,4070 Ti SUPER:285,4080:320,4080 SUPER:320,4090:450,5050:130,5060:145,5060 Ti:180,5070:250,5070 Ti:300,5080:360,5090:575'],
AMD:['RX ','550:50,560:80,570:150,580:185,590:225,Vega 56:210,Vega 64:295,5500 XT:130,5600 XT:150,5700:180,5700 XT:225,6400:53,6500 XT:107,6600:132,6600 XT:160,6650 XT:180,6700:175,6700 XT:230,6750 XT:250,6800:250,6800 XT:300,6900 XT:300,6950 XT:335,7600:165,7600 XT:190,7700 XT:245,7800 XT:263,7900 GRE:260,7900 XT:315,7900 XTX:355,9060 XT:160,9070:220,9070 XT:304','Radeon ','VII:300'],
Intel:['Arc ','A310:75,A380:75,A580:185,A750:225,A770:225,B570:150,B580:190','UHD Graphics ','610:0,630:0,730:0,750:0,770:0','Iris Xe Graphics ','80EU:0,96EU:0','Arc Graphics ','7-core:0,8-core:0,130V:0,140V:0,140T:0']
}).map(([k,a]) => [k, a.flatMap((x,i) => i%2 ? x.split(',').map(y => { const [m,w] = y.split(':'); return [a[i-1]+m, +w]; }) : [])]));
// Cinebench R23 çoklu çekirdek için yaklaşık referanslar
const REF = {'i7-7700K':6300,'i7-8700K':9000,'i7-9700K':9500,'i5-10400F':8200,'i5-11400F':9800,'i5-12400F':12300,'i5-12600K':17500,'i5-13400F':16000,'i5-13600K':24000,'i5-14400F':16500,'i5-14600K':24500,'i7-12700K':22500,'i7-13700K':30500,'i7-14700K':35000,'i9-13900K':39000,'i9-14900K':40000,'5 245K':25500,'7 265K':36000,'9 285K':42000,'5 2600':7000,'5 3600':9200,'5 5600':10800,'5 5600X':11000,'7 5800X':15000,'7 5800X3D':14500,'9 5900X':21000,'5 7600X':15000,'7 7700X':19500,'7 7800X3D':18000,'9 7950X':37500,'7 9700X':20000,'7 9800X3D':23000,'9 9950X':42000};
// Her bileşen: araçlar, test adımları (tr|en|ru), istenen değerler
const BM = {
cpu:{n:'CPU',min:'≈ 15',tools:[['Cinebench R23','https://www.maxon.net/en/downloads'],['HWiNFO','https://www.hwinfo.com/download/']],
how:[
"Hazırlık: Açık işlerini kaydet, oyunları ve ağır arka plan uygulamalarını kapat. Dizüstü bilgisayarı adaptöre bağla.|Prepare: save your work and close games and heavy background apps. Plug in a laptop.|Подготовка: сохраните работу, закройте игры и тяжёлые фоновые приложения. Подключите ноутбук к адаптеру.",
"HWiNFO’yu Sensors-only modunda aç; CPU Package veya işlemcine uygun Tctl/Tdie sensörünün Minimum/Maximum değerlerini sıfırla.|Open HWiNFO in Sensors-only mode and reset the min/max values for CPU Package or the appropriate Tctl/Tdie sensor.|Откройте HWiNFO в режиме Sensors-only и сбросьте минимумы/максимумы нужного датчика CPU.",
"Cinebench R23’te File → Advanced benchmark seçeneğini aç. Karşılaştırma yapacaksan test süresini ve koşullarını her ölçümde aynı tut.|Enable File → Advanced benchmark in Cinebench R23. Keep test duration and conditions the same between comparisons.|Включите File → Advanced benchmark. Для сравнения сохраняйте одинаковые длительность и условия теста.",
"CPU Multi Core testini çalıştır, ardından Single Core testini ayrı çalıştır. Skorları kaydet.|Run CPU Multi Core, then run Single Core separately. Record both scores.|Запустите CPU Multi Core, затем отдельно Single Core. Запишите оба результата.",
"HWiNFO’dan en yüksek sıcaklığı, Effective Clock ve CPU Package Power değerlerini kaydet. Thermal Throttling göstergesinin Yes/No durumunu not et.|Record max temperature, Effective Clock and CPU Package Power in HWiNFO. Note whether Thermal Throttling is Yes or No.|Запишите максимальную температуру, Effective Clock, CPU Package Power и состояние Thermal Throttling.",
"Sıcaklık sınırını işlemci modelinin üretici teknik verisiyle karşılaştır. Tek bir sıcaklık değeri tek başına arıza veya düşük performans kanıtı değildir.|Compare temperature with the processor maker’s specification. One temperature value alone does not prove a fault or poor performance.|Сравните температуру со спецификацией производителя. Одно значение температуры само по себе не доказывает неисправность."
],
ask:[['multi','Multi Core skoru|Multi Core score|Балл Multi Core'],['single','Single Core skoru|Single Core score|Балл Single Core'],['temp','En yüksek CPU sıcaklığı °C|Peak CPU temperature °C|Максимальная температура CPU °C'],['throttle','HWiNFO Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO Thermal Throttling (Yes/No/Unknown)|HWiNFO Thermal Throttling (Да/Нет/Неизвестно)']]},
gpu:{n:'GPU',min:'≈ 15–25',tools:[['FurMark','https://geeks3d.com/furmark/','Ana test · yoğun yük ve termal davranış|Primary test · heavy load and thermal behaviour|Основной тест · высокая нагрузка и температура'],['3DMark Demo','https://store.steampowered.com/app/223850/3DMarkDemo/?l=turkish','İsteğe bağlı · grafik performans puanı|Optional · graphics performance score|Необязательно · оценка графической производительности'],['HWiNFO','https://www.hwinfo.com/download/','Sensör takibi|Sensor monitoring|Мониторинг датчиков']],
how:[
"Hazırlık: Açık işlerini kaydet, oyunları ve GPU kullanan ağır uygulamaları kapat. Test boyunca bilgisayarın başında kal; dizüstü bilgisayarı üreticinin adaptörüyle kullan.|Prepare: save your work, close games and GPU-heavy apps, and stay with the PC throughout. Use the laptop maker’s power adapter.|Подготовка: сохраните работу, закройте игры и ресурсоёмкие GPU-приложения. Оставайтесь рядом с ПК; ноутбук подключите к штатному адаптеру.",
"HWiNFO’yu Sensors-only modunda aç. GPU Temperature, Hot Spot, VRAM Temperature (varsa), GPU Clock, GPU Power ve Fan sensörlerinin minimum/maksimum değerlerini sıfırla.|Open HWiNFO in Sensors-only mode. Reset min/max values for GPU Temperature, Hot Spot, VRAM Temperature if available, GPU Clock, GPU Power and Fan.|Откройте HWiNFO в режиме Sensors-only. Сбросьте минимальные/максимальные значения температуры GPU, Hot Spot, VRAM (если доступно), частоты, мощности и вентилятора.",
"Ana yük/termal kontrolü olarak FurMark 2’yi aç. Varsayılan ayarlarla, ekran kartına uygun standart bir test seç; test modunu, çözünürlüğü ve süreyi not et. FurMark yoğun sentetik yük oluşturur ve oyun performans puanının yerine geçmez.|Use FurMark 2 as the primary load/thermal check. Choose a standard test suitable for the GPU at default settings; note its mode, resolution and duration. FurMark creates a heavy synthetic load and is not a gaming-performance score.|Используйте FurMark 2 как основной тест нагрузки и температуры. Выберите стандартный тест для GPU с настройками по умолчанию; запишите режим, разрешение и длительность. FurMark создаёт интенсивную синтетическую нагрузку и не является оценкой игровой производительности.",
"İsteğe bağlı grafik performansı ölçümü için Steam’deki ücretsiz 3DMark Demo’yu aç. Demo sürümünde erişilebilen GPU testlerinden uygun olanı seç; test adını, çözünürlüğü ve sonucu kaydet. Time Spy/Fire Strike gibi testlerde toplam puan yerine Graphics Score alanını gir.|For an optional graphics-performance measurement, use the free 3DMark Demo on Steam. Choose an available GPU test in the Demo; record the test name, resolution and result. For tests such as Time Spy/Fire Strike, enter Graphics Score rather than the overall score.|Для дополнительного измерения графической производительности используйте бесплатную демоверсию 3DMark в Steam. Выберите доступный GPU-тест и запишите его название, разрешение и результат. В тестах Time Spy/Fire Strike вводите Graphics Score, а не общий балл.",
"Görüntü bozulması, donma, sürücü sıfırlanması, olağandışı ses/koku veya üreticinin belirttiği sıcaklık/güç uyarısı görülürse testi hemen durdur. Testleri gözetimsiz bırakma ve gereksiz yere tekrarlama.|Stop immediately if you see artifacts, freezing, a driver reset, unusual noise/odour, or a maker-specified temperature/power warning. Do not leave tests unattended or repeat them unnecessarily.|Немедленно остановите тест при артефактах, зависании, сбросе драйвера, необычном шуме/запахе или предупреждении производителя по температуре/мощности. Не оставляйте тест без присмотра и не повторяйте его без необходимости.",
"HWiNFO’dan maksimum GPU/Hot Spot/VRAM sıcaklıklarını, GPU Clock, güç, fan hızını ve varsa Thermal/Power Limit durumunu kaydet. Tek bir sıcaklığı evrensel eşikle değerlendirme; kart modelinin üretici sınırlarını esas al.|Record max GPU/Hot Spot/VRAM temperatures, GPU Clock, power, fan speed and Thermal/Power Limit status if available. Do not judge one temperature against a universal threshold; use the exact card maker’s limits.|Запишите максимальные температуры GPU/Hot Spot/VRAM, частоту, мощность, скорость вентилятора и состояние Thermal/Power Limit, если доступно. Не используйте универсальный температурный порог; учитывайте ограничения производителя конкретной карты."
],
ask:[['fmMode','FurMark 2 test modu/preseti|FurMark 2 test mode/preset|Режим/пресет FurMark 2'],['mins','FurMark test süresi (dakika)|FurMark test duration (minutes)|Длительность FurMark (минуты)'],['fm','FurMark 2 puanı (benchmark modu kullandıysan)|FurMark 2 score (if benchmark mode was used)|Балл FurMark 2 (если использовался benchmark)'],['markTest','3DMark Demo test adı (Time Spy, Fire Strike vb.)|3DMark Demo test name (Time Spy, Fire Strike, etc.)|Название теста 3DMark Demo (Time Spy, Fire Strike и т. д.)'],['markScore','3DMark GPU Graphics Score / GPU puanı|3DMark GPU Graphics Score / GPU score|Graphics Score / балл GPU в 3DMark'],['temp','GPU sıcaklığı °C|GPU temperature °C|Температура GPU °C'],['hot','GPU Hot Spot °C|GPU hot spot °C|Hot Spot GPU °C'],['vram','VRAM sıcaklığı °C (varsa)|VRAM temperature °C (if available)|Температура VRAM °C (если доступно)'],['fan','Fan hızı % (varsa)|Fan speed % (if available)|Скорость вентилятора % (если доступно)'],['throttle','HWiNFO GPU Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO GPU Thermal Throttling (Yes/No/Unknown)|HWiNFO GPU Thermal Throttling (Да/Нет/Неизвестно)'],['artifacts','Görüntü hatası/donma/sürücü sıfırlanması (Evet/Hayır)|Artifacts/freeze/driver reset (Yes/No)|Артефакты/зависание/сброс драйвера (Да/Нет)']]},
ram:{n:'RAM',min:'10–60+',tools:[['AIDA64','https://www.aida64.com/downloads'],['HWiNFO','https://www.hwinfo.com/download/'],['Prime95','https://www.mersenne.org/download/']],
how:[
"Hazırlık: Açık işlerini kaydet. RAM kapasitesini, çalışan MT/s hızını ve BIOS’ta XMP/EXPO durumunu not et.|Prepare: save your work. Note RAM capacity, current MT/s and XMP/EXPO status in BIOS.|Подготовка: сохраните работу. Запишите объём RAM, текущую скорость MT/s и состояние XMP/EXPO.",
"Bant genişliği ve gecikme ölçümü için AIDA64 → Tools → Cache & Memory Benchmark bölümünü aç. Read, Write, Copy ve Latency sonuçlarını kaydet.|For bandwidth and latency, open AIDA64 → Tools → Cache & Memory Benchmark. Record Read, Write, Copy and Latency.|Для пропускной способности и задержки откройте AIDA64 → Tools → Cache & Memory Benchmark. Запишите Read, Write, Copy и Latency.",
"Kararlılık testi ayrı bir işlemdir. İstersen Prime95 Blend kullan; bu hız benchmarkı değildir ve CPU’yu da yükler.|Stability testing is separate. You may use Prime95 Blend; it is not a speed benchmark and also loads the CPU.|Проверка стабильности — отдельная задача. Можно использовать Prime95 Blend; это не тест скорости, он также нагружает CPU.",
"Prime95 sırasında hata, duran worker veya sistem kararsızlığı görülürse testi durdur ve sonucu kaydet. Hatasız bir oturum tek başına mutlak kararlılık garantisi değildir.|Stop and record the test if Prime95 reports errors, stopped workers or system instability. One error-free session is not an absolute stability guarantee.|Остановите и запишите результат, если Prime95 сообщает об ошибках, остановленных потоках или нестабильности. Один успешный сеанс не гарантирует абсолютную стабильность.",
"HWiNFO’dan CPU sıcaklığı ve varsa DIMM sıcaklığını kaydet. Sıcaklığı modül/işlemci üreticisinin sınırlarıyla karşılaştır.|Record CPU temperature and DIMM temperature if available. Compare them with the module/CPU maker’s specifications.|Запишите температуру CPU и DIMM, если доступно. Сравните со спецификациями производителя."
],
ask:[['speed','Çalışan RAM hızı MT/s|Current RAM speed MT/s|Текущая скорость RAM MT/s'],['rated','Kitin ilan edilen hızı MT/s|Rated kit speed MT/s|Заявленная скорость комплекта MT/s'],['read','AIDA64 Read MB/s|AIDA64 Read MB/s|AIDA64 Read МБ/с'],['write','AIDA64 Write MB/s|AIDA64 Write MB/s|AIDA64 Write МБ/с'],['copy','AIDA64 Copy MB/s|AIDA64 Copy MB/s|AIDA64 Copy МБ/с'],['latency','AIDA64 Latency ns|AIDA64 Latency ns|AIDA64 Latency нс'],['mins','Prime95 test süresi (dk)|Prime95 test time (min)|Время Prime95 (мин)'],['err','Raporlanan hata sayısı|Reported error count|Число ошибок'],['temp','CPU sıcaklığı °C|CPU temperature °C|Температура CPU °C'],['throttle','HWiNFO CPU Thermal Throttling (Evet/Hayır/Bilinmiyor)|HWiNFO CPU Thermal Throttling (Yes/No/Unknown)|HWiNFO CPU Thermal Throttling (Да/Нет/Неизвестно)']]},
ssd:{n:'SSD',min:'≈ 5',tools:[['CrystalDiskMark','https://crystalmark.info/en/software/crystaldiskmark/'],['CrystalDiskInfo','https://crystalmark.info/en/software/crystaldiskinfo/']],
how:[
"Hazırlık: Büyük indirme/kopyalama işlemlerini durdur ve test edeceğin diski seç. Aynı disk üzerinde başka ağır iş çalıştırma.|Prepare: stop large downloads/copies, select the target drive and avoid other heavy I/O on it.|Подготовка: остановите большие загрузки/копирования, выберите диск и не выполняйте на нём другую тяжёлую работу.",
"CrystalDiskInfo’da SMART genel durumunu, sıcaklığı ve model bilgisini kontrol et. Sağlık yüzdesinin hangi SMART alanından geldiğini not et.|In CrystalDiskInfo, check SMART overall status, temperature and model. Note which SMART field the health percentage represents.|В CrystalDiskInfo проверьте общий SMART-статус, температуру и модель. Уточните, какое поле SMART означает процент здоровья.",
"CrystalDiskMark’ta doğru diski seç. Varsayılan test profilini ve test boyutunu not ederek tek bir standart tur çalıştır.|Select the correct drive in CrystalDiskMark. Run one standard pass and note the test profile and size.|Выберите правильный диск в CrystalDiskMark. Выполните один стандартный запуск и запишите профиль и размер теста.",
"SEQ1M okuma/yazma sonuçlarını kaydet. Katalog hızıyla kıyaslarken üreticinin kullandığı test koşullarının aynı olmayabileceğini unutma.|Record SEQ1M read/write. Remember the maker’s rated speed may use different test conditions.|Запишите SEQ1M чтение/запись. Условия теста производителя могут отличаться.",
"Testi art arda tekrarlama. Yazma yükü, sıcaklık, doluluk, SLC önbelleği ve güç yönetimi sonuçları etkileyebilir.|Do not repeat tests back-to-back. Write load, temperature, fill level, SLC cache and power management can affect results.|Не повторяйте тесты подряд. На результат влияют запись, температура, заполнение, SLC-кэш и управление питанием."
],
ask:[['status','SMART genel durum (İyi/Dikkat/Kötü/Bilinmiyor)|SMART overall status (Good/Caution/Bad/Unknown)|Общий статус SMART (Хорошо/Внимание/Плохо/Неизвестно)'],['health','Kalan sağlık/ömür % (araç açıkça veriyorsa)|Remaining health/life % (only if explicitly reported)|Оставшееся здоровье/ресурс % (если явно указано утилитой)'],['temp','Disk sıcaklığı °C|Drive temperature °C|Температура диска °C'],['read','SEQ1M okuma MB/s|SEQ1M read MB/s|SEQ1M чтение МБ/с'],['write','SEQ1M yazma MB/s|SEQ1M write MB/s|SEQ1M запись МБ/с']]}
};
// Rapor satırı: l (0 iyi, 1 dikkat, 2 sorun), h başlık, t açıklama, tips öneriler. Metinler tr|en|ru
function analyse(c, model, v, T) {
  const out = [];
  const P = x => T(...x.split('|'));
  const add = (l,h,t,...tips) => out.push({l, h:P(h), t:P(t), tips:tips.map(P)});
  // Accept Turkish/English decimal and thousands separators: 23.500 -> 23500, 83,5 -> 83.5.
  const num = k => {
    let raw = String(v[k] ?? '').trim().replace(/\s+/g,'').replace(/[^\d,.-]/g,'');
    if (!raw || !/[\d]/.test(raw)) return NaN;
    const comma = raw.lastIndexOf(','), dot = raw.lastIndexOf('.');
    if (comma >= 0 && dot >= 0) {
      const decimal = comma > dot ? ',' : '.';
      raw = raw.replace(/[.,]/g, (m, offset) => m === decimal && offset === (decimal === ',' ? comma : dot) ? '.' : '');
    } else if (comma >= 0) {
      raw = /^-?\d{1,3}(,\d{3})+$/.test(raw) ? raw.replace(/,/g,'') : raw.replace(',','.');
    } else if (dot >= 0) {
      raw = /^-?\d{1,3}(\.\d{3})+$/.test(raw) ? raw.replace(/\./g,'') : raw;
    }
    const n = Number(raw);
    return Number.isFinite(n) ? n : NaN;
  };
  const yes = k => /^(evet|yes|да|true|1)$/i.test(String(v[k] ?? '').trim());
  const no = k => /^(hayır|hayir|no|нет|false|0)$/i.test(String(v[k] ?? '').trim());
  const present = k => String(v[k] ?? '').trim() !== '';

  if (c==='cpu') {
    const temp=num('temp'), multi=num('multi'), single=num('single'), throttled=yes('throttle'), throttleKnown=yes('throttle')||no('throttle');
    const key=Object.keys(REF).find(k=>model.endsWith(k));
    if (multi>0 && key) {
      const pct=Math.round(multi/REF[key]*100), level=pct<80?2:pct<90?1:0;
      add(level,'Cinebench R23 Multi Core sonucu|Cinebench R23 Multi Core result|Результат Cinebench R23 Multi Core',
        `${multi} puan; kayıtlı yaklaşık referans ${REF[key]} puanın %${pct}’i. Bu referans kesin standart değildir; test süresi, soğutma, güç profili, BIOS ve arka plan yükü sonucu değiştirir.|${multi} points; ${pct}% of the stored rough reference ${REF[key]}. This is not a fixed standard; duration, cooling, power profile, BIOS and background load affect the result.|${multi} баллов; ${pct}% от ориентировочного значения ${REF[key]}. Это не строгий стандарт: на результат влияют длительность, охлаждение, питание, BIOS и фоновые процессы.`,
        ...(level?['Aynı Cinebench sürümü, test süresi ve benzer güç/soğutma koşullarıyla tekrar ölç; CPU Package Power ve Effective Clock değerlerini de karşılaştır.|Retest with the same Cinebench version, duration and comparable power/cooling; also compare CPU Package Power and Effective Clock.|Повторите тест с той же версией Cinebench, длительностью и сопоставимыми условиями; сравните CPU Package Power и Effective Clock.']:[]));
    } else if (multi>0) {
      add(1,'CPU referansı bulunamadı|No CPU reference available|Нет ориентира для CPU',`${multi} puan kaydedildi. Bu işlemci modeli için Lighter veritabanında doğrulanmış referans yok; yalnızca aynı model ve aynı test koşullarıyla karşılaştır.|${multi} points recorded. Lighter has no validated reference for this CPU; compare only with the same model and test conditions.|Записано ${multi} баллов. У Lighter нет проверенного ориентира для этой модели; сравнивайте только с той же моделью и условиями.`);
    }
    if (single>0) add(0,'Cinebench R23 Single Core sonucu|Cinebench R23 Single Core result|Результат Cinebench R23 Single Core',`${single} puan kaydedildi. Aynı işlemci modeli, test sürümü ve arka plan koşullarıyla karşılaştır.|${single} points recorded. Compare with the same CPU model, test version and background conditions.|Записано ${single} баллов. Сравнивайте с той же моделью CPU, версией теста и фоновыми условиями.`);
    if (temp>0) add(0,'CPU sıcaklığı kaydedildi|CPU temperature recorded|Температура CPU записана',`${temp} °C. Bu değer tek başına sorun veya yeterli soğutma kanıtı değildir. İşlemci modelinin üretici tarafından belirtilen sıcaklık sınırı, kullanılan sensör ve test sırasındaki davranışla birlikte değerlendirilmelidir.|${temp} °C. This value alone does not prove a fault or adequate cooling. Interpret it with the CPU maker’s temperature limit, sensor type and behaviour during the test.|${temp} °C. Само по себе это значение не доказывает неисправность или достаточность охлаждения. Учитывайте предел производителя, тип датчика и поведение во время теста.`);
    if (throttled) add(2,'CPU Thermal Throttling bildirildi|CPU thermal throttling reported|Сообщён Thermal Throttling CPU','HWiNFO test sırasında termal sınırlama bildirdi. Bu, işlemcinin ilgili koşullarda sıcaklık/limit yönetimine girdiğini gösterir; nedenini tek başına belirlemez.|HWiNFO reported thermal throttling during the test. This shows the CPU reached a thermal/limit-management condition, but does not identify the cause by itself.|HWiNFO сообщил о термальном ограничении во время теста. Это указывает на срабатывание ограничения, но само по себе не определяет причину.','Soğutucu montajını, fan/pompa çalışmasını, hava akışını ve işlemci üreticisinin sıcaklık/güç sınırlarını incele.|Check cooler mounting, fan/pump operation, airflow and the CPU maker’s thermal/power limits.|Проверьте установку кулера, вентиляторы/помпу, воздушный поток и пределы производителя.');
    else if (throttleKnown) add(0,'CPU Thermal Throttling bildirilmedi|No CPU thermal throttling reported|Thermal Throttling CPU не обнаружен','Girilen HWiNFO verisine göre test sırasında Thermal Throttling bildirilmedi.|Based on the HWiNFO value entered, no thermal throttling was reported during the test.|По введённым данным HWiNFO термальное ограничение во время теста не отмечено.');
    else if (present('throttle')) add(1,'CPU sınırlama durumu belirsiz|CPU limit status unknown|Состояние ограничений CPU неизвестно','Thermal Throttling alanı Evet/Hayır olarak girilmedi. HWiNFO sensöründen tekrar kontrol et.|Thermal Throttling was not entered as Yes/No. Check the HWiNFO sensor again.|Поле Thermal Throttling не заполнено ответом Да/Нет. Проверьте датчик HWiNFO.');
    if (/i[3579]-1[34]\d{3}/i.test(model)) add(1,'Intel 13./14. nesil BIOS kontrolü|Intel 13th/14th Gen BIOS check|Проверка BIOS Intel 13/14-го поколения','Bu işlemci ailesinde anakart üreticisinin güncel BIOS sürümünü ve Intel varsayılan güç profillerini kontrol etmek faydalı olabilir.|For this CPU family, check the motherboard maker’s current BIOS and Intel default power settings.|Для этого семейства CPU полезно проверить актуальный BIOS платы и настройки питания Intel по умолчанию.','BIOS güncellemesini yalnızca tam anakart modeli ve üretici yönergeleri doğrulandıktan sonra değerlendir.|Consider a BIOS update only after verifying the exact motherboard model and maker instructions.|Рассматривайте обновление BIOS только после проверки точной модели платы и инструкций производителя.');
  }

  if (c==='gpu') {
    const furmark=num('fm'), furmarkMode=String(v.fmMode??'').trim(), mins=num('mins'), markScore=num('markScore'), markTest=String(v.markTest??'').trim(), temp=num('temp'), hot=num('hot'), vram=num('vram'), fan=num('fan'), throttled=yes('throttle'), throttleKnown=yes('throttle')||no('throttle');
    if (present('fmMode')) add(0,'FurMark 2 test bilgisi|FurMark 2 test details|Параметры теста FurMark 2',`Test modu/preseti: ${furmarkMode}. Sonuçları aynı GPU modeli, FurMark sürümü, çözünürlük ve test moduyla karşılaştır.|Test mode/preset: ${furmarkMode}. Compare only with the same GPU model, FurMark version, resolution and test mode.|Режим/пресет: ${furmarkMode}. Сравнивайте только с той же моделью GPU, версией FurMark, разрешением и режимом теста.`);
    if (mins>0) add(0,'FurMark test süresi|FurMark test duration|Длительность теста FurMark',`${mins} dakika kaydedildi. Bu süre tek başına kararlılık garantisi değildir; test sonucu sensörler ve olası hatalarla birlikte değerlendirilmelidir.|${mins} minutes recorded. Duration alone does not prove stability; interpret it with sensor data and any reported errors.|Записано ${mins} минут. Одна длительность не гарантирует стабильность; оценивайте её вместе с датчиками и зарегистрированными ошибками.`);
    if (furmark>0) add(0,'FurMark 2 benchmark sonucu|FurMark 2 benchmark result|Результат benchmark FurMark 2',`${furmark} puan kaydedildi. Yalnızca aynı GPU modeli, FurMark sürümü, test modu, çözünürlük ve ayarlarla karşılaştır. Bu puan farklı modlardaki stres testleriyle kıyaslanamaz.|${furmark} points recorded. Compare only with the same GPU model, FurMark version, test mode, resolution and settings. Scores from different stress-test modes are not comparable.|Записано ${furmark} баллов. Сравнивайте только с той же моделью GPU, версией FurMark, режимом, разрешением и настройками. Баллы разных режимов стресс-теста несопоставимы.`);
    if (markTest) add(0,'3DMark Demo test bilgisi|3DMark Demo test details|Данные теста 3DMark Demo',`Seçilen test: ${markTest}. Sonuçları yalnızca aynı 3DMark testi, sürümü, çözünürlük ve ayarlarla karşılaştır.|Selected test: ${markTest}. Compare only with the same 3DMark test, version, resolution and settings.|Выбранный тест: ${markTest}. Сравнивайте только с тем же тестом 3DMark, версией, разрешением и настройками.`);
    if (markScore>0) add(0,'3DMark Demo GPU performans sonucu|3DMark Demo GPU performance result|Результат GPU в 3DMark Demo',`${markScore} puan kaydedildi. Time Spy veya Fire Strike gibi testlerde GPU Graphics Score alanını kullan; toplam 3DMark puanını GPU puanıyla karıştırma. Sonuçları aynı test, GPU modeli, sürücü ve ayarlarla karşılaştır.|${markScore} points recorded. For tests such as Time Spy or Fire Strike, use the GPU Graphics Score; do not confuse the overall 3DMark score with the GPU score. Compare using the same test, GPU model, driver and settings.|Записано ${markScore} баллов. В тестах Time Spy или Fire Strike используйте GPU Graphics Score; не путайте общий балл 3DMark с оценкой GPU. Сравнивайте при том же тесте, модели GPU, драйвере и настройках.`);
    if (temp>0) add(0,'GPU sıcaklığı kaydedildi|GPU temperature recorded|Температура GPU записана',`${temp} °C. Core sıcaklığı kart modeline ve sensöre göre yorumlanmalıdır; tek bir evrensel eşik kullanılamaz.|${temp} °C. Interpret core temperature using the exact card model and sensor; there is no universal threshold.|${temp} °C. Температуру ядра нужно оценивать по конкретной модели и датчику; универсального порога нет.`);
    if (hot>0) add(0,'GPU Hot Spot kaydedildi|GPU hot spot recorded|Hot Spot GPU записан',`${hot} °C. Core–Hot Spot farkını kart üreticisinin teknik bilgileri, kart modeli ve yük koşullarıyla birlikte değerlendir.|${hot} °C. Interpret the core-to-hot-spot delta with the card maker’s specifications, exact model and load conditions.|${hot} °C. Оценивайте разницу Core–Hot Spot с учётом спецификации производителя, модели и нагрузки.`);
    if (vram>0) add(0,'VRAM sıcaklığı kaydedildi|VRAM temperature recorded|Температура VRAM записана',`${vram} °C. Sınırlar bellek türüne ve ekran kartı modeline göre değişir; üretici verisi olmadan otomatik sorun kararı verilmez.|${vram} °C. Limits vary by memory type and GPU model; do not automatically classify it as a problem without maker data.|${vram} °C. Пределы зависят от типа памяти и модели GPU; без данных производителя нельзя автоматически считать это проблемой.`);
    if (fan>=0 && present('fan')) add(0,'GPU fan bilgisi kaydedildi|GPU fan data recorded|Данные вентилятора GPU записаны',`Fan hızı %${fan}. Bu değer fan eğrisi, sıcaklık ve kartın soğutma tasarımıyla birlikte yorumlanmalıdır.|Fan speed ${fan}%. Interpret it with the fan curve, temperature and cooler design.|Скорость вентилятора ${fan}%. Оценивайте вместе с кривой, температурой и конструкцией охлаждения.`);
    if (throttled) add(2,'GPU Thermal Throttling bildirildi|GPU thermal throttling reported|Сообщён Thermal Throttling GPU','HWiNFO test sırasında termal sınırlama bildirdi. Sensörün adını ve limit nedenini incele.|HWiNFO reported thermal throttling during the test. Review the sensor name and limit reason.|HWiNFO сообщил о термальном ограничении. Проверьте имя датчика и причину лимита.','Fanların çalışmasını, kartın hava akışını ve üreticinin sıcaklık sınırlarını kontrol et. Güç limitini gelişigüzel düşürme.|Check fan operation, card airflow and maker temperature limits. Do not arbitrarily lower the power limit.|Проверьте вентиляторы, обдув карты и температурные пределы производителя. Не снижайте лимит мощности произвольно.');
    else if (throttleKnown) add(0,'GPU Thermal Throttling bildirilmedi|No GPU thermal throttling reported|Thermal Throttling GPU не обнаружен','Girilen HWiNFO verisine göre test sırasında termal sınırlama bildirilmedi.|Based on the HWiNFO value entered, no thermal throttling was reported during the test.|По введённым данным HWiNFO термальное ограничение во время теста не отмечено.');
    if (yes('artifacts')) add(2,'Görüntü hatası veya sürücü sıfırlanması bildirildi|Artifacts or driver reset reported|Сообщены артефакты или сброс драйвера','Test sırasında görüntü bozulması, donma veya sürücü sıfırlanması yaşandı. Bu tek başına GPU arızasını kanıtlamaz; ayar, sürücü, güç ve sıcaklık koşulları birlikte incelenmeli.|Artifacts, a freeze or a driver reset occurred. This alone does not prove GPU failure; settings, driver, power and temperature should be reviewed together.|Во время теста были артефакты, зависание или сброс драйвера. Это само по себе не доказывает отказ GPU; проверьте настройки, драйвер, питание и температуру.','Testi durdur; fabrika varsayılanı ayarlarda ve üretici sürücüsüyle yeniden değerlendir. Tekrarlarsa üretici tanılamasına/servise başvur.|Stop the test; reassess at stock settings with the maker’s driver. If it repeats, use vendor diagnostics or service.|Остановите тест; проверьте на заводских настройках с драйвером производителя. При повторении обратитесь к диагностике производителя/в сервис.');
    else if (present('artifacts')) add(0,'Görüntü hatası bildirilmedi|No artifacts reported|Артефакты не отмечены','Girilen bilgiye göre test sırasında görüntü hatası, donma veya sürücü sıfırlanması yaşanmadı.|Based on the entered information, no artifact, freeze or driver reset occurred during the test.|По введённым данным артефактов, зависания или сброса драйвера во время теста не было.');
  }

  if (c==='ram') {
    const speed=num('speed'), rated=num('rated'), errors=num('err'), mins=num('mins'), temp=num('temp');
    const read=num('read'), write=num('write'), copy=num('copy'), latency=num('latency');
    if (errors>0) add(2,'Bellek testinde hata bildirildi|Memory test error reported|Сообщена ошибка теста памяти',`${errors} hata girildi. Bu, test koşullarında bellek alt sisteminin hatasız çalışmadığını gösterir; tek başına arızalı modülü belirlemez.|${errors} errors were entered. Memory was not error-free under these conditions; this alone does not identify a faulty module.|Указано ошибок: ${errors}. Память не прошла тест без ошибок; это не определяет неисправный модуль.`, 'Önce varsayılan bellek ayarlarında tekrar test et; ardından modülleri, BIOS uyumluluğunu ve bellek kontrolcüsünü incele.|Retest at default memory settings first, then review modules, BIOS compatibility and the memory controller.|Сначала повторите тест на настройках памяти по умолчанию, затем проверьте модули, совместимость BIOS и контроллер памяти.');
    else if (mins>0) add(0,'Bellek kararlılık testi süresi|Memory stability-test duration|Длительность теста стабильности памяти',`${mins} dakika kaydedildi. Hata bildirilmemesi olumlu bir bulgudur ancak kısa/tek oturum tüm kullanım koşullarında kararlılığı garanti etmez.|${mins} minutes recorded. No reported errors is positive, but one session does not guarantee stability in every workload.|Записано ${mins} минут. Отсутствие ошибок — хороший признак, но один сеанс не гарантирует стабильность во всех нагрузках.`);
    const vals=[['Read',read,'MB/s'],['Write',write,'MB/s'],['Copy',copy,'MB/s'],['Latency',latency,'ns']].filter(x=>Number.isFinite(x[1])&&x[1]>0);
    if (vals.length) add(0,'RAM bant genişliği ve gecikme|RAM bandwidth and latency|Пропускная способность и задержка RAM',vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Sonuçları aynı platform, bellek hızı, zamanlama ve AIDA64 sürümüyle karşılaştır.|'+vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Compare on the same platform, memory speed, timings and AIDA64 version.|'+vals.map(x=>`${x[0]} ${x[1]} ${x[2]}`).join(' · ')+'. Сравнивайте на той же платформе, частоте, таймингах и версии AIDA64.');
    if (speed>0 && rated>0) {
      const pct=Math.round(speed/rated*100);
      add(pct<90?1:0,'RAM çalışma hızı|RAM operating speed|Рабочая скорость RAM',`${speed} MT/s girildi; kitin ilan edilen hızı ${rated} MT/s (%${pct}). İlan edilen profil hızı her CPU/anakart kombinasyonunda garanti değildir.|${speed} MT/s entered; the kit’s rated profile is ${rated} MT/s (${pct}%). The rated profile is not guaranteed on every CPU/motherboard combination.|Указано ${speed} MT/s; заявленный профиль комплекта — ${rated} MT/s (${pct}%). Он не гарантируется для каждой комбинации CPU и платы.`,...(pct<90?['BIOS’ta XMP/EXPO durumunu, anakart QVL listesini ve işlemci bellek denetleyicisi desteğini kontrol et. Profili açmadan önce kararlılığı değerlendir.|Check XMP/EXPO, the motherboard QVL and CPU memory-controller support. Consider stability before enabling a profile.|Проверьте XMP/EXPO, список QVL платы и поддержку контроллера памяти CPU. Перед включением профиля оцените стабильность.']:[]));
    }
    if (temp>0) add(0,'CPU sıcaklığı RAM testi sırasında kaydedildi|CPU temperature recorded during RAM test|Температура CPU во время теста RAM',`${temp} °C. Bu CPU sensör değeridir; RAM modül sıcaklığıyla karıştırma. DIMM sensörü varsa ayrıca kaydet.|${temp} °C. This is a CPU sensor value, not RAM-module temperature. Record DIMM temperature separately if available.|${temp} °C. Это датчик CPU, а не модулей RAM. При наличии отдельно запишите температуру DIMM.`);
  }

  if (c==='ssd') {
    const status=String(v.status??'').trim().toLocaleLowerCase('tr').normalize('NFD').replace(/[\u0300-\u036f]/g,''), health=num('health'), temp=num('temp'), read=num('read'), write=num('write');
    if (/(kotu|kritik|bad|poor|unhealthy)/i.test(status)) add(2,'SMART sağlık uyarısı|SMART health warning|Предупреждение SMART','Disk aracı kötü/kritik durum bildiriyor. Önemli dosyaları hemen yedekle ve disk üreticisinin tanılama aracını kullan.|The drive utility reports a bad/critical state. Back up important files and use the drive maker’s diagnostic utility.|Утилита сообщает о плохом/критическом состоянии. Создайте резервную копию и запустите диагностику производителя.');
    else if (/(dikkat|uyari|caution|warning)/i.test(status)) add(1,'SMART dikkat uyarısı|SMART caution warning|Предупреждение SMART','Disk aracı dikkat/uyarı durumu bildiriyor. Hangi SMART özniteliğinin uyarı verdiğini ve üretici açıklamasını incele.|The drive utility reports a caution state. Review the SMART attribute and vendor explanation that triggered it.|Утилита сообщает предупреждение. Проверьте атрибут SMART и пояснение производителя.','Önemli verilerini yedekle.|Back up important data.|Сделайте резервную копию важных данных.');
    else if (/(iyi|good|healthy|ok)/i.test(status)) add(0,'SMART durumu iyi olarak raporlandı|SMART status reported as good|SMART сообщает о хорошем состоянии','Bu, aracın mevcut sağlık değerlendirmesidir; düzenli yedeklemenin yerini tutmaz.|This is the utility’s current health assessment; it does not replace regular backups.|Это текущая оценка утилиты; она не заменяет резервное копирование.');
    if (health>=0 && present('health')) add(0,'Kalan sağlık/ömür değeri kaydedildi|Remaining health/life value recorded|Записан остаточный ресурс',`%${health} girildi. Yalnızca CrystalDiskInfo veya üretici aracı açıkça kalan sağlık/ömür yüzdesi gösteriyorsa bu alanı kullan. NVMe “Percentage Used” kalan ömür yüzdesiyle aynı değildir.|${health}% entered. Use this only when the tool explicitly reports remaining health/life. NVMe “Percentage Used” is not the same as remaining life.|Введено ${health}%. Используйте это поле только для явно указанного остаточного ресурса. NVMe “Percentage Used” — не то же самое, что оставшийся ресурс.`);
    if (temp>0) add(0,'Disk sıcaklığı kaydedildi|Drive temperature recorded|Температура накопителя записана',`${temp} °C. Sıcaklık sınırları sürücü modeline ve sensöre göre değişir; üretici teknik verisiyle karşılaştır.|${temp} °C. Temperature limits vary by drive model and sensor; compare with maker specifications.|${temp} °C. Температурные пределы зависят от модели и датчика; сравните со спецификацией производителя.`);
    const nm=(v.name||'SSD').trim();
    for (const [got,rated,label] of [[read,num('rread'),'Okuma'],[write,num('rwrite'),'Yazma']]) {
      if (!(got>0)) continue;
      if (!(rated>0)) add(0,`${label} hızı kaydedildi|${label} speed recorded|Записана скорость ${label.toLowerCase()}`,`${got} MB/s. Katalog hızı girilmedi; karşılaştırma yapılmadı.|${got} MB/s. No rated speed was entered, so no comparison was made.|${got} МБ/с. Паспортная скорость не введена; сравнение не выполнено.`);
      else {
        const pct=Math.round(got/rated*100);
        add(pct<65?1:0,'Katalog hızına göre yaklaşık karşılaştırma|Approximate comparison with rated speed|Приблизительное сравнение с паспортной скоростью',`${nm}: ${got} MB/s; girilen katalog değeri ${rated} MB/s (%${pct}). Bu oran arıza teşhisi değildir; test profili, kuyruk derinliği, doluluk, sıcaklık, önbellek ve güç yönetimi sonucu etkiler.|${nm}: ${got} MB/s; entered rated value ${rated} MB/s (${pct}%). This ratio is not a fault diagnosis; profile, queue depth, fill level, temperature, cache and power management affect results.|${nm}: ${got} МБ/с; указано ${rated} МБ/с (${pct}%). Это не диагностика неисправности: влияют профиль, очередь, заполнение, температура, кэш и питание.`,...(pct<65?['Aynı test profili ve disk koşullarında tekrar ölç; üreticinin katalog hızının hangi koşullarda alındığını doğrula.|Retest with the same profile and drive conditions; verify the conditions used for the maker’s rated speed.|Повторите тест с тем же профилем и условиями; проверьте условия измерения паспортной скорости.']:[]));
      }
    }
  }
  if (!out.length) add(1,'Veri girilmedi|No data entered|Нет данных','Analiz için önceki adımda en az bir değer gir.|Enter at least one value in the previous step.|Введите хотя бы одно значение.');
  return out.sort((a,b)=>b.l-a.l);
}
class Component extends DCLogic {
state = { lang:'tr', dark:true, cat:-1, n:0, q:'', ap:{}, tag:'', modal:-1, page:'opt', g:-1, open:true, rp:true, menu:'', on:{} };
renderVals() {
const V = this.base(), s = this.state, q = s.q.trim(); if (!q) return {...V, searching:false};
const li = ['tr','en','ru'].indexOf(s.lang), low = x => String(x).toLocaleLowerCase(s.lang), has = (...a) => low(a.join(' ')).includes(low(q));
const go = o => () => this.setState({q:'', ...o, n:s.n+1});
const found = [
...V.groups.flatMap(g => g.items.map(r => ({t:r.t, where:V.optName+' · '+g.name, box:true, on:r.on, toggle:r.toggle, open:go({page:'opt'})}))),
...V.appGroups.flatMap(g => g.items.map(r => ({t:r.t, where:V.aName+' · '+g.name, box:true, on:r.on, toggle:r.toggle, open:go({page:'apps'})}))),
...V.guides.map((r,i) => ({...r, i})).filter(r => has(r.t,r.d)).map(r => ({t:r.t, where:V.gName, open:go({page:'guide', g:r.i})})),
...V.stApps.filter(a => has(a.name,a.pub)).map(a => ({t:a.name, where:V.stT, open:go({page:'start'})})),
...V.sys.flatMap(c => c.rows.filter(r => !c.manage && has(c.name,r.k,r.v)).map(r => ({t:r.k+': '+r.v, where:V.sName+' · '+c.name, open:go({page:'sys', scan:2})})))
];
return {...V, searching:true, isOpt:false, isApps:false, isGuide:false, isSys:false, isStart:false, isBench:false, found, none:!found.length,
foundT:found.length+[' sonuç',' results',' результатов'][li], noneT:['Sonuç bulunamadı.','Nothing found.','Ничего не найдено.'][li], openT:['Git','Open','Открыть'][li]};
}
base() {
const s = this.state, u = U[s.lang], li = ['tr','en','ru'].indexOf(s.lang), X = XT[li];
const sel = a => a ? {bg:'var(--ac)', fg:'var(--on)'} : {bg:'transparent', fg:'var(--fg)'};
const go = o => this.setState({q:'', ...o, n:s.n+1});
const groups = G.map(([name,list],gi) => ({gi, name:name.split('|')[li], items:list.map((x,i) => { const p = x.split('|'), k = gi+'-'+i; return {t:p[li], perm:IRR.includes(p[0]), permT:['Geri alınamaz','Can’t be undone','Нельзя отменить'][li], d:p[3].split('~')[li], color:p[4]==='a'?'var(--warn)':'var(--fg)', on:!!s.on[k], toggle:() => this.setState({on:pick(s.on,k)})}; }).filter(r => r.t.toLocaleLowerCase(s.lang).includes(s.q.toLocaleLowerCase(s.lang)))})).filter(g => (s.cat<0 || g.gi===s.cat) && g.items.length);
const all = G.flatMap(([,list],gi) => list.map((x,i) => { const p = x.split('|'); return {k:gi+'-'+i, tr:p[0], t:p[li], risk:p[4]==='a'||IRR.includes(p[0]), flag:p[4]}; }));
const inP = (x,i) => SETS[i].includes(x.tr);
const M = s.modal<0 ? null : {add:all.filter(x => inP(x,s.modal) && !s.on[x.k]), del:all.filter(x => !inP(x,s.modal) && s.on[x.k]), risk:all.filter(x => inP(x,s.modal) && x.risk)};
const W = [['Eklenecekler','Kaldırılacak seçimler','Dikkat: aşağıdaki işlemler sorun çıkarabilir','Silinen dosyalar ve kaldırılan uygulamalar geri yükleme noktasıyla geri gelmeyebilir.','Onaylıyorum','Vazgeç','Değişiklik yok','Seçimi temizle'],
['Will be added','Will be deselected','Caution: these can cause problems','Deleted files and removed apps may not come back with a restore point.','I approve','Cancel','No changes','Clear selection'],
['Будет добавлено','Будет снято','Внимание: возможны проблемы','Удалённые файлы и приложения могут не восстановиться из точки восстановления.','Подтверждаю','Отмена','Нет изменений','Сбросить']][li];
const svg = b => 'data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 30 20">'+b+'</svg>');
const F = { tr:svg('<path fill="#e30a17" d="M0 0h30v20H0z"/><circle cx="11" cy="10" r="5" fill="#fff"/><circle cx="12.3" cy="10" r="4" fill="#e30a17"/><path fill="#fff" d="M15 10l5-1.6-3 4.1V7.5l3 4.1z"/>'),
en:svg('<path fill="#012169" d="M0 0h30v20H0z"/><path stroke="#fff" stroke-width="4" d="M0 0l30 20M30 0L0 20"/><path stroke="#c8102e" stroke-width="1.6" d="M0 0l30 20M30 0L0 20"/><path stroke="#fff" stroke-width="7" d="M15 0v20M0 10h30"/><path stroke="#c8102e" stroke-width="4" d="M15 0v20M0 10h30"/>'),
ru:svg('<path fill="#fff" d="M0 0h30v7H0z"/><path fill="#0039a6" d="M0 7h30v6H0z"/><path fill="#d52b1e" d="M0 13h30v7H0z"/>') };
const moon = svg('<path fill="#4cc2ff" d="M17 2a8 8 0 1 0 6 13 7 7 0 0 1-6-13z"/>'), sun = svg('<g stroke="#e8a400" stroke-width="2"><circle cx="15" cy="10" r="4" fill="#e8a400"/><path d="M15 1v3M15 16v3M6 10h3M21 10h3M9 4l2 2M19 14l2 2M21 4l-2 2M11 14l-2 2"/></g>');
const tog = m => () => this.setState({menu:s.menu===m?'':m});
const sa = s.sa||{};
const stRows = [...ST].sort((a,b) => b[2]-a[2] || b[4]-a[4]).map(([name,pub,imp,cpu,ram]) => { const a = sa[name]||{}; const set = v => () => this.setState({sa:{...sa,[name]:{...a,...v}}});
return {name, pub, l:name[0], impact:[['Düşük','Low','Низкое'],['Orta','Medium','Среднее'],['Yüksek','High','Высокое']][imp-1][li], ic:['var(--mut)','var(--hd)','var(--warn)'][imp-1], cpu:a.stop?'0%':cpu+'%', ram:a.stop?'0 MB':ram+' MB',
status:a.stop?['Durduruldu','Stopped','Остановлено'][li]:a.eco?['Güç tasarrufunda','Efficiency mode','Экономия энергии'][li]:['Çalışıyor','Running','Работает'][li],
stopT:a.stop?['Başlat','Start','Запустить'][li]:['Durdur','Stop','Остановить'][li], stop:set({stop:!a.stop, eco:false}),
ecoT:a.eco?['Tasarrufu kapat','Turn saving off','Выкл. экономию'][li]:['Güç tasarrufu','Power saving','Экономия'][li], eco:set({eco:!a.eco}), canEco:!a.stop && name!=='Windows Güvenliği', canStop:name!=='Windows Güvenliği'}; });
return { theme:s.dark?'dark':'light', langIcon:F[s.lang], themeIcon:s.dark?moon:sun, langToggle:tog('lang'), themeToggle:tog('theme'), langOpen:s.menu==='lang', themeOpen:s.menu==='theme',
themes:[true,false].map(d => ({name:d?u[5]:u[4], icon:d?moon:sun, ...sel(d===s.dark), pick:() => this.setState({dark:d, menu:''})})),
isOpt:s.page==='opt', isGuide:s.page==='guide', goOpt:() => go({page:'opt'}), goGuide:() => go({page:'guide'}),
optBg:sel(s.page==='opt').bg, optFg:sel(s.page==='opt').fg, gBg:sel(s.page==='guide').bg, gFg:sel(s.page==='guide').fg, gName:['Rehberler','Guides','Руководства'][li],
videos:VID.map(([id,title,ch],i) => ({name:title||'Video '+(i+1)+' · başlık bekleniyor', ch:ch||'YouTube', hue:'hsl('+(200+i*17)+' 55% 30%)', bd:s.vid===i?'var(--ac)':'var(--line)', pick:() => this.setState({vid:s.vid===i?null:i})})),
vOpen:s.vid!=null, vName:s.vid!=null ? VID[s.vid][1]||'Video '+(s.vid+1) : '', vUrl:s.vid!=null ? 'https://www.youtube.com/watch?v='+VID[s.vid][0] : '',
vSum:s.vid!=null ? (VID[s.vid][3].length ? VID[s.vid][3] : ['Bu videonun özeti henüz eklenmedi.']) : [],
written:['Yazılı rehberler','Written guides','Текстовые гайды'][li],
vT:['Videoyu izle','Watch video','Смотреть видео'][li], vNo:['Video bağlantısı eklenecek','Video link to be added','Видео будет добавлено'][li],
guides:R[s.lang].map(([t,d],i) => ({t, d, video:VIDEOS[i]||'', noVideo:!VIDEOS[i], open:s.g===i, toggle:() => this.setState({g:s.g===i?-1:i})})),
isApps:s.page==='apps', goApps:() => go({page:'apps'}), aBg:sel(s.page==='apps').bg, aFg:sel(s.page==='apps').fg, aName:['Uygulamalar','Apps','Приложения'][li],
appGroups:APPS.map(([n,list],gi) => ({name:n.split('|')[li], items:list.filter(x => x[0].toLowerCase().includes(s.q.toLowerCase()) && (!s.tag || (META[x[0]]||[''])[0].includes(s.tag))).map(([t,d]) => { const [tg='',c='',ar=''] = META[t]||[];
const T = [...tg].map(k => TAG[k][li]).join(' · ') || X[0];
return {t, os:tg.includes('O'), bd:s.ap[t]?'var(--ac)':'var(--line)', bg:s.ap[t]?'rgba(0,120,212,.28)':'var(--card)', l:t.replace('.','')[0], hue:'hsl('+(gi*37+200)%360+' 60% 42%)', tags:T, d:d.split('/')[li], lic:X[1]+': '+(c?X[{y:2,k:3,p:4}[c]]:X[0]), arch:ar==='a'?'x64 · ARM64':'ARM64: '+X[0], on:!!s.ap[t], toggle:() => this.setState({ap:{...s.ap,[t]:!s.ap[t]}})}; })})).filter(g => g.items.length).map(g => { const shut = !!(s.fold||{})[g.name]; return {...g, shown:shut?[]:g.items, sign:shut?'+':'−', fold:() => this.setState({fold:{...(s.fold||{}),[g.name]:!shut}})}; }),
chips:['',...Object.keys(TAG)].map(k => ({name:k?TAG[k][li]:u[0], ...sel(s.tag===k), pick:() => go({tag:k})})),
updateT:['Güncelle','Update','Обновить'][li]+' ('+Object.values(s.ap).filter(Boolean).length+')', update:() => this.setState({upd:true}), umsg:s.upd?['Taslakta güncelleme yapılmaz; PowerShell sürümünde seçilenler güncellenecek.','No real update in this draft; the PowerShell version will update the selection.','В макете обновления нет; это сделает версия PowerShell.'][li]:'',
appClear:() => this.setState({ap:{}}), install:['İndir','Install','Установить'][li]+' ('+Object.values(s.ap).filter(Boolean).length+')',
isSys:s.page==='sys', goSys:() => go({page:'sys'}), sBg:sel(s.page==='sys'||s.page==='start').bg, sFg:sel(s.page==='sys'||s.page==='start').fg, sName:['Sistem','System','Система'][li],
sysT:['Sistem Analizi','System analysis','Анализ системы'][li], sysSub:['Donanım ve Windows bilgileri bu bilgisayardan taranır. Bazı sensörler için ek araç gerekebilir.','Hardware and Windows information is read from this PC. Some sensors may require an additional tool.','Сведения о железе и Windows считываются с этого ПК. Для некоторых датчиков может понадобиться дополнительная программа.'][li],
scanT:['Analizi başlat','Run analysis','Начать анализ'][li], wait:['Bilgisayar inceleniyor…','Checking your PC…','Проверяем компьютер…'][li], scanning:s.scan===1, done:s.scan===2,
scan:() => { if (s.scan===1) return; this.setState({scan:1}); setTimeout(() => this.setState({scan:2}), 1600); },
recT:['Sisteminiz için Standart ön ayarını öneriyoruz','We recommend the Standard preset for your system','Для вашей системы советуем набор «Стандарт»'][li],
recD:['Günlük kullanım için dengeli; uygulamadan önce değişiklikleri görüp onaylarsınız.','Balanced for daily use; you review and approve the changes first.','Подходит для повседневной работы; изменения сначала нужно подтвердить.'][li],
useT:['Ön ayarı uygula','Apply preset','Применить набор'][li], useRec:() => this.setState({modal:1, menu:''}),
stats:STATS.map(([k,v]) => ({k:k.split('|')[li], v})),
stApps:stRows, isStart:s.page==='start', back:() => go({page:'sys'}), backT:['Geri','Back','Назад'][li], stT:['Başlangıç uygulamaları','Startup apps','Автозагрузка'][li],
stSum:stRows.length+['  uygulama · etkisi büyükten küçüğe','  apps · highest impact first','  приложений · по убыванию влияния'][li],
stH:[['Uygulama','App','Приложение'],['Etki','Impact','Влияние'],['CPU'],['RAM'],['Durum','Status','Состояние']].map(h => h[li]||h[0]),
sys:SYS.map(([n,rows]) => n.startsWith('Başlangıç') ? {name:n.split('|')[li], manage:() => go({page:'start'}), manageT:['Yönet','Manage','Управлять'][li], rows:stRows.slice(0,4).map(a => ({k:a.name, v:a.impact+' · '+a.status}))} : ({name:n.split('|')[li], rows:rows.map(([k,v]) => ({k:k.split('|')[li]||k, v:v.split('|')[li]||v}))})),
...(() => {
const T = (...a) => a[li], b = s.bm||{c:'cpu', step:0, v:{}, fx:'bench-fade-b'}, set = o => this.setState({bm:{...b, msg:'', ...o}}), stageSet = o => set({...o, fx:b.fx==='bench-fade-a'?'bench-fade-b':'bench-fade-a'}), B = BM[b.c];
const pickd = (b.sel||{})[b.c]||{}, src = b.c==='gpu'?GPUS:CPUS, sock = pickd.sock||Object.keys(src)[0], models = b.c==='gpu' ? src[sock].map(g => g[0]) : src[sock].flatMap(([p,l]) => l.split(' ').map(x => p+x.replace('_',' ')));
const vals = b.v[b.c]||{}, L = ['İyi|Good|Хорошо','Dikkat|Caution|Внимание','Sorun|Problem|Проблема'];
return { isBench:s.page==='bench', goBench:() => go({page:'bench'}), bBg:sel(s.page==='bench').bg, bFg:sel(s.page==='bench').fg, bName:'Benchmark',
parts:Object.keys(BM).map(k => ({name:BM[k].n, ...sel(k===b.c), ...(k===b.c?{}:{bg:'var(--card)'}), on:k===b.c, time:BM[k].min+T(' dk',' min',' мин'), icon:{cpu:'M6 6h12v12H6zM10 10h4v4h-4zM9 2v4M15 2v4M9 18v4M15 18v4M2 9h4M2 15h4M18 9h4M18 15h4',gpu:'M2 4v17M2 7h19v10H2M15 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6M6 10h4M6 14h4M6 17v3h8v-3',ram:'M3 7h18v9H3zM7 10v3M11 10v3M15 10v3M6 16v3M10 16v3M14 16v3M18 16v3',ssd:'M5 3h14v18H5zM8 7h8v6H8zM8 17h.01M12 17h4'}[k], pick:() => { if (k===b.c) return; stageSet({c:k, step:0, open:''}); }})),
steps:[T('1 · Hazırlık','1 · Setup','1 · Подготовка'),T('2 · Test','2 · Test','2 · Тест'),T('3 · Sonuçlar','3 · Results','3 · Результаты'),T('4 · Analiz','4 · Analysis','4 · Анализ')].map((name,i) => ({name:name.slice(4), n:i<b.step?'✓':i+1, c:i<=b.step?'var(--ac)':'var(--line)', bg:i<=b.step?'var(--ac)':'var(--solid)', fg:i<=b.step?'var(--on)':'var(--mut)'})),
s0:b.step===0, s1:b.step===1, s2:b.step===2, s3:b.step===3, benchFx:b.fx==='bench-fade-b'?'bench-fade-b':'bench-fade-a', showPrev:b.step>0, isCpu:b.c==='cpu'||b.c==='gpu', isSsd:b.c==='ssd', isRam:b.c==='ram',
introEyebrow:b.c==='cpu'?T('İŞLEMCİ TESTİ','CPU TEST','ТЕСТ CPU'):b.c==='gpu'?T('EKRAN KARTI TESTİ','GPU TEST','ТЕСТ GPU'):b.c==='ram'?T('BELLEK TESTİ','MEMORY TEST','ТЕСТ ПАМЯТИ'):T('DEPOLAMA TESTİ','STORAGE TEST','ТЕСТ НАКОПИТЕЛЯ'),
introDesc:b.c==='cpu'?T('Soket ve tam işlemci modelini seçin. Lighter, Cinebench R23 sonuçlarını aynı işlemci modeline ait referanslarla değerlendirsin.','Choose the socket and exact processor model. Lighter will compare Cinebench R23 results with references for that processor.','Выберите сокет и точную модель процессора. Lighter сравнит Cinebench R23 с результатами для этой модели.'):b.c==='gpu'?T('Üretici ve ekran kartı modelini seçin. FurMark sıcaklık ve kararlılık kontrolü için; 3DMark Demo ise isteğe bağlı grafik performansı ölçümü içindir.','Choose the vendor and GPU model. FurMark checks thermals and stability; 3DMark Demo is an optional graphics-performance test.','Выберите производителя и модель GPU. FurMark проверяет температуру и стабильность, а 3DMark Demo — дополнительный тест графической производительности.'):b.c==='ram'?T('Test öncesinde çalışan bellek hızınızı ve XMP/EXPO durumunu not edin. Hız ölçümü ile kararlılık testinin farklı amaçları olduğunu unutmayın.','Before testing, note the current memory speed and XMP/EXPO status. Performance and stability tests serve different purposes.','Перед тестом запишите текущую скорость памяти и состояние XMP/EXPO. Тест скорости и проверка стабильности решают разные задачи.'):T('Disk modelini ve üreticinin belirttiği sıralı okuma/yazma hızlarını girin. Sonuçlar, aynı test profili ve benzer koşullarla değerlendirilir.','Enter the drive model and the manufacturer’s rated sequential read/write speeds. Results should be compared under the same profile and similar conditions.','Введите модель накопителя и заявленные производителем скорости последовательного чтения/записи. Сравнивайте результаты при одинаковом профиле и похожих условиях.'),
ramPerfTitle:T('Performans ölçümü · AIDA64','Performance · AIDA64','Производительность · AIDA64'),ramPerfDesc:T('Read, Write, Copy ve Latency değerlerini kaydedin. Bunlar bellek bant genişliği ve gecikmesini gösterir.','Record Read, Write, Copy and Latency. These describe memory bandwidth and latency.','Запишите Read, Write, Copy и Latency. Они показывают пропускную способность и задержку памяти.'),ramStabilityTitle:T('Kararlılık kontrolü · Prime95','Stability check · Prime95','Стабильность · Prime95'),ramStabilityDesc:T('Blend testi hız benchmarkı değildir; CPU’yu da yükler. Hata sayısını ve test süresini ayrı kaydedin.','Blend is not a speed benchmark and also loads the CPU. Record errors and duration separately.','Blend — не тест скорости и также нагружает CPU. Записывайте ошибки и длительность отдельно.'),
 socks:Object.keys(b.c==='gpu'?GPUS:CPUS), sock, models, model:pickd.model||'', choose:b.c==='gpu'?T('Ekran kartı modelinizi seçin','Choose your graphics card model','Выберите модель видеокарты'):T('İşlemci modelinizi seçin','Choose your processor model','Выберите модель процессора'),
spec:[['name',T('SSD modeli','SSD model','Модель SSD')],['rread',T('Katalog sıralı okuma hızı (MB/s)','Rated sequential read (MB/s)','Паспортное последовательное чтение (МБ/с)')],['rwrite',T('Katalog sıralı yazma hızı (MB/s)','Rated sequential write (MB/s)','Паспортная последовательная запись (МБ/с)')]].map(([k,name]) => ({name, v:vals[k]||'', set:e => set({v:{...b.v,[b.c]:{...vals,[k]:e.target.value}}})})),
specHeading:T('Sürücü bilgileri','Drive details','Сведения о накопителе'), specT:T('Modeli ve üreticinin teknik sayfasında belirtilen sıralı okuma/yazma hızlarını girin. Bu değerler karşılaştırma içindir; farklı test profilleri birebir karşılaştırılamaz.','Enter the model and the sequential read/write speeds listed by the manufacturer. These are comparison references; different test profiles are not directly comparable.','Введите модель и заявленные производителем скорости последовательного чтения/записи. Это ориентиры; разные профили тестирования напрямую несопоставимы.'),
sockT:b.c==='gpu'?T('Ekran kartı üreticisi','Graphics card vendor','Производитель видеокарты'):T('İşlemci soketi / ailesi','Processor socket / family','Сокет / семейство процессора'), modelT:b.c==='gpu'?T('Ekran kartı modeli','Graphics card model','Модель видеокарты'):T('İşlemci modeli','Processor model','Модель процессора'), sockHelp:b.c==='gpu'?T('Önce ekran kartınızın üreticisini seçin.','First choose your graphics card vendor.','Сначала выберите производителя видеокарты.'):T('İşlemcinizin kullandığı soket veya platformu seçin.','Choose the socket or platform used by your processor.','Выберите сокет или платформу процессора.'), modelHelp:b.c==='gpu'?T('Tam model seçimi, test sonuçlarının doğru ekran kartıyla karşılaştırılmasını sağlar.','Selecting the exact model keeps benchmark comparisons relevant.','Точная модель позволяет корректно сравнивать результаты теста.'):T('Tam model seçimi, Cinebench referanslarının doğru işlemciyle eşleşmesini sağlar.','Selecting the exact model matches the correct Cinebench references.','Точная модель позволяет подобрать правильные результаты Cinebench.'),
sockOpen:b.open==='sock', modelOpen:b.open==='model', sockArrow:b.open==='sock'?'▴':'▾', modelArrow:b.open==='model'?'▴':'▾', modelLabel:pickd.model||(b.c==='gpu'?T('Ekran kartı modelinizi seçin','Choose your graphics card model','Выберите модель видеокарты'):T('İşlemci modelinizi seçin','Choose your processor model','Выберите модель процессора')),
sockToggle:() => set({open:b.open==='sock'?'':'sock'}), modelToggle:() => set({open:b.open==='model'?'':'model'}),
sockList:Object.keys(src).map(k => ({name:k, ...sel(k===sock), pick:() => set({open:'', sel:{...b.sel,[b.c]:{sock:k, model:''}}})})),
modelList:models.map(m => ({name:m, ...sel(m===pickd.model), pick:() => set({open:'', sel:{...b.sel,[b.c]:{sock, model:m}}})})),
setSock:e => set({sel:{...b.sel,[b.c]:{sock:e.target.value, model:''}}}), setModel:e => set({sel:{...b.sel,[b.c]:{sock, model:e.target.value}}}), siteT:T('Resmi site','Official site','Официальный сайт'),
tools:B.tools.map(([name,url,role]) => ({name, role:role?role.split('|')[li]:'', ini:name[0], url, icon:'/logo/'+encodeURIComponent(name), alt:DOM[name]?['https://www.google.com/s2/favicons?sz=64&domain='+DOM[name],'https://icons.duckduckgo.com/ip3/'+DOM[name]+'.ico','https://'+DOM[name]+'/favicon.ico'].join('|'):'', label:T('Uygulamalara ekle','Add to apps','Добавить в приложения'), get:() => { this.setState({ap:{...s.ap,[name]:true}}); set({msg:T(name+' Uygulamalar listesinde işaretlendi.',name+' is ticked in the Apps list.',name+' отмечено в списке приложений.')}); }})),
timeT:T('Tahmini süre: '+B.min+' dakika','Estimated time: '+B.min+' minutes','Примерно '+B.min+' минут'), how:B.how.map((h,i) => ({n:i+1, t:h.split('|')[li]})),
ask:B.ask.map(([k,n]) => ({name:n.split('|')[li], v:vals[k]||'', set:e => set({v:{...b.v,[b.c]:{...vals,[k]:e.target.value}}})})),
who:pickd.model || (b.c==='ssd' && vals.name) || B.n, res:b.step===3 ? analyse(b.c, pickd.model||'', vals, T).map(r => ({...r, i:['✓','!','✕'][r.l], c:['#16a34a','#e8890c','#e5484d'][r.l], tag:L[r.l].split('|')[li]})) : [],
sum:(() => { if (b.step!==3) return []; const a = analyse(b.c, pickd.model||'', vals, T); return [[0,'✓','#16a34a'],[1,'!','#e8890c'],[2,'✕','#e5484d']].map(([l,i,c]) => ({i, c, n:a.filter(r => r.l===l).length, name:L[l].split('|')[li]})); })(),
bmsg:b.msg||'', prevT:T('Geri','Back','Назад'), nextT:b.step===3 ? T('Yeni test','New test','Новый тест') : b.step===2 ? T('Analiz et','Analyse','Анализировать') : T('Sonraki adım','Next step','Далее'),
prev:() => stageSet({step:Math.max(0,b.step-1)}),
next:() => { if (b.step===0 && (b.c==='cpu'||b.c==='gpu') && !pickd.model) return set({msg:T('Önce modelini seç.','Choose your model first.','Сначала выберите модель.')});
if (b.step===0 && b.c==='ssd' && !vals.rread) return set({msg:T('Katalog okuma hızını gir.','Enter the rated read speed.','Введите паспортную скорость чтения.')});
if (b.step===3) return stageSet({step:0, v:{...b.v,[b.c]:{}}}); stageSet({step:b.step+1, open:''}); } };
})(),
navW:s.open?'158px':'52px', navOp:s.open?1:0, navToggle:() => this.setState({open:!s.open}), navLabel:['Menüyü aç veya kapat','Toggle menu','Меню'][li], optName:['Optimizasyon','Optimization','Оптимизация'][li],
langs:['tr','en','ru'].map(k => ({name:{tr:'Türkçe',en:'English',ru:'Русский'}[k], icon:F[k], ...sel(k===s.lang), pick:() => go({lang:k, menu:''})})),
presets:u[3].map((name,i) => ({name, warn:i===3?' ⚠':'', pick:() => this.setState({modal:i, menu:''})})),
modal:!!M, mT:M?u[3][s.modal]:'', addT:W[0]+(M?' ('+M.add.length+')':''), delT:W[1]+(M?' ('+M.del.length+')':''), adds:M&&M.add.length?M.add:[{t:W[6]}], dels:M&&M.del.length?M.del:[{t:W[6]}],
warn:!!M&&M.risk.length>0, warnT:W[2], warnList:M?M.risk.map(x => x.t).join(', '):'', warnD:'', ok:W[4], no:W[5], clearT:W[7],
close:() => this.setState({modal:-1}),
 clear:() => this.setState({on:{}}),
confirm:() => { const on = {}; all.forEach(x => { if (inP(x,s.modal)) on[x.k] = true; }); this.setState({on, modal:-1}); },
rp:s.rp, rpToggle:() => this.setState({rp:!s.rp}),
rpT:['Geri yükleme noktası oluştur','Create a restore point','Создать точку восстановления'][li],
rpD:['Olası bir olumsuz durumda tekrar eskiye dönebilmeniz için açık bırakmanızı öneriyoruz.','We recommend leaving this on so you can roll back if something goes wrong.','Рекомендуем не отключать, чтобы можно было всё вернуть, если что-то пойдёт не так.'][li],
groups, q:s.q, type:e => this.setState({q:e.target.value}), search:u[1], rec:u[2], apply:u[6], undo:u[7], count:Object.values(s.on).filter(Boolean).length+u[8], anim:'f'+(s.n%2)+' .3s ease' };
}
}

const TOKEN=location.hash.slice(1);
const api=async(cmd,body)=>{ const r=await fetch('/api/'+cmd,{method:'POST',headers:{'X-Token':TOKEN},body:JSON.stringify(body||{})}); if(!r.ok) throw new Error(await r.text()); return r.json(); };
const DOM={'Brave':'brave.com','Edge':'microsoft.com','Zen Browser':'zen-browser.app','Vivaldi':'vivaldi.com','Firefox':'mozilla.org','Helium':'helium.computer','LibreWolf':'librewolf.net','Steam':'store.steampowered.com','Epic Games Launcher':'epicgames.com','Battle.net':'battle.net','EA App':'ea.com','Ubisoft Connect':'ubisoft.com','CurseForge':'curseforge.com','Modrinth':'modrinth.com','HWiNFO':'hwinfo.com','HWMonitor':'cpuid.com','CPU-Z':'cpuid.com','GPU-Z':'techpowerup.com','CrystalDiskMark':'crystalmark.info','CrystalDiskInfo':'crystalmark.info','MSI Afterburner':'msi.com','NVIDIA App':'nvidia.com','AMD Software Adrenalin':'amd.com','Ryzen Master':'amd.com','Cinebench R23':'maxon.net','FurMark':'geeks3d.com','3DMark Demo':'3dmark.com','Prime95':'mersenne.org','AIDA64':'aida64.com','CapFrameX':'capframex.com','Everything':'voidtools.com','WizTree':'diskanalyzer.com','Google Drive':'drive.google.com','Dropbox':'dropbox.com','qBittorrent':'qbittorrent.org','WinRAR':'win-rar.com','7-Zip':'7-zip.org','VLC':'videolan.org','GIMP':'gimp.org','OBS Studio':'obsproject.com','ShareX':'getsharex.com','Audacity':'audacityteam.org','AIMP':'aimp.ru','Discord':'discord.com','Telegram':'telegram.org','WhatsApp Desktop':'whatsapp.com','Zoom':'zoom.us','TeamViewer':'teamviewer.com','AnyDesk':'anydesk.com','TeamSpeak 3':'teamspeak.com','Blender':'blender.org','Claude Desktop':'claude.ai','Claude Code':'claude.ai','Codex':'openai.com','Git':'git-scm.com','GitHub Desktop':'github.com','VS Code':'code.visualstudio.com','Python':'python.org','NodeJS':'nodejs.org','NodeJS LTS':'nodejs.org','Ollama':'ollama.com','LM Studio':'lmstudio.ai','Wireshark':'wireshark.org','Proton VPN':'protonvpn.com','Windhawk':'windhawk.net','AutoHotkey':'autohotkey.com','Rainmeter':'rainmeter.net','Start11':'stardock.com'};
Object.assign(DOM,{"Files": "files.community", "Explorer++": "explorerplusplus.com", "Revo Uninstaller": "revouninstaller.com", "Bulk Crap Uninstaller": "bcuninstaller.com", "Internet Download Manager": "internetdownloadmanager.com", "FxSound": "fxsound.com", "Equalizer APO": "sourceforge.net", "Peace Equalizer": "sourceforge.net", "Voicemeeter": "vb-audio.com", "FFmpeg": "ffmpeg.org", "mpv": "mpv.io", "Git Extensions": "gitextensions.github.io", "Notepad++": "notepad-plus-plus.org", "Visual Studio 2022": "visualstudio.microsoft.com", "Display Driver Uninstaller": "wagnardsoft.com", "OpenRGB": "openrgb.org", "NVCleanstall": "techpowerup.com", "ZenTimings": "zentimings.com", "Process Lasso": "bitsum.com", "SCS Killer": "github.com", "NVIDIA Profile Inspector": "github.com", "MacType": "mactype.net", "Advanced IP Scanner": "advanced-ip-scanner.com", "Angry IP Scanner": "angryip.org", "Cloudflare WARP": "cloudflare.com", "NetLimiter": "netlimiter.com", "Twinkle Tray": "twinkletray.com", "EarTrumpet": "eartrumpet.app", "StartAllBack": "startallback.com", "TranslucentTB": "github.com", "PowerToys": "microsoft.com", ".NET Desktop Runtime 10": "microsoft.com", ".NET Desktop Runtime": "microsoft.com", ".NET Runtime": "microsoft.com", ".NET SDK": "microsoft.com", ".NET Framework 3.5": "microsoft.com", "ASP.NET Core Runtime": "microsoft.com", "Visual C++ Redistributable": "microsoft.com", "Edge WebView2 Runtime": "microsoft.com", "Windows SDK": "microsoft.com", "Windows App SDK Runtime": "microsoft.com", "DirectX End-User Runtime": "microsoft.com", "Autoruns": "microsoft.com"});
let prefs={}; try{ prefs=JSON.parse(localStorage.getItem('lighter')||'{}'); }catch(e){}
class App extends Component {
  constructor(){ super(); this.state={...this.state,...prefs,startup:[],dlg:null}; }
  say(title,text,ok){ this.setState({dlg:{title,text,ok}}); }
  async run(cmd,body){ this.say('Lighter',this.T('Çalışıyor, lütfen bekle…','Working, please wait…','Выполняется, подождите…'));
    try{ const r=await api(cmd,body); this.say('Lighter',r.message); return r; }catch(e){ this.say(this.T('Hata','Error','Ошибка'),String(e.message||e)); } }
  T(...a){ return a[['tr','en','ru'].indexOf(this.state.lang)]; }
  async loadSystem(){
    const d=await api('system'); SYS.length=0;
    d.cards.forEach(c=>SYS.push([c.title,c.rows])); SYS.push(['Başlangıç uygulamaları|Startup apps|Автозагрузка',[]]);
    STATS.length=0; d.stats.forEach(x=>STATS.push(x)); this.setState({startup:d.startup,scan:2});
  }
  renderVals(){
    const v=super.renderVals(), s=this.state, T=(...a)=>this.T(...a);
    try{ localStorage.setItem('lighter',JSON.stringify({lang:s.lang,dark:s.dark,open:s.open})); }catch(e){}
    const chosen=()=>{ const out=[]; G.forEach(([,list],gi)=>list.forEach((x,i)=>{ if(s.on[gi+'-'+i]) out.push(x.split('|')[0]); })); return out; };
    const ask=(cmd,text,body)=>()=>this.say('Lighter',text,()=>this.run(cmd,body));
    const tweaks=(cmd,word)=>()=>{
      const names=chosen();
      if(!names.length) return;
      const irreversible=cmd==='apply'?names.filter(name=>IRR.includes(name)):[];
      const warning=irreversible.length
        ? T('\n\n⚠ DİKKAT: Bu seçimde geri alınamayan işlemler var. Geri yükleme noktası silinen dosyaları veya kaldırılan uygulamaları geri getirmez. Uygulama paketlerini kaldırmak diğer kullanıcı profillerini ve yeni kullanıcı kurulumunu da etkileyebilir:\n','\n\n⚠ WARNING: This selection contains irreversible actions. A restore point does not recover deleted files or removed apps. Removing app packages can also affect other and future user profiles:\n','\n\n⚠ ВНИМАНИЕ: в выборе есть необратимые действия. Точка восстановления не вернёт файлы или приложения. Удаление пакетов может повлиять на другие и новые профили пользователей:\n')+irreversible.join('\n')
        : '';
      ask(cmd,names.length+' '+word+'\n\n'+names.join('\n')+warning,{names,restore:s.rp})();
    };
    v.doApply=tweaks('apply',T('ayar uygulanacak:','settings will be applied:','настроек будет применено:'));
    v.doUndo=tweaks('undo',T('ayar geri alınacak:','settings will be undone:','настроек будет отменено:'));
    const apps=Object.keys(s.ap).filter(k=>s.ap[k]);
    const pkg=verb=>()=>{ if(apps.length) ask('apps',apps.join('\n'),{names:apps,verb})(); };
    v.doInstall=pkg('install'); v.update=pkg('upgrade'); v.umsg='';
    v.appGroups.forEach(g=>g.shown.forEach(r=>{ const h=DOM[r.t]; r.icon='/logo/'+encodeURIComponent(r.t); r.alt=h?['https://www.google.com/s2/favicons?sz=64&domain='+h,'https://icons.duckduckgo.com/ip3/'+h+'.ico','https://'+h+'/favicon.ico'].join('|'):''; }));
    v.videos.forEach((x,i)=>x.img='https://i.ytimg.com/vi/'+VID[i][0]+'/mqdefault.jpg');
    v.videos.forEach((x,i)=>{ const y=(s.ch||{})[VID[i][0]]||{}; x.ch=y.author||VID[i][2]||''; x.name=VID[i][1]||y.title||'Video '+(i+1); });
    const CATS=[T('Tümü','All','Все'),T('Ekran','Display','Экран'),T('Ekran kartı','Graphics','Видеокарта'),T('Oyun','Gaming','Игры'),T('Donanım','Hardware','Железо')];
    const OF=CAT, gc=s.gcat||0;
    v.gchips=CATS.map((name,i)=>({name, bg:i===gc?'var(--ac)':'transparent', fg:i===gc?'var(--on)':'var(--fg)', pick:()=>this.setState({gcat:i})}));
    v.vids=v.videos.map((x,i)=>({...x, cat:CATS[OF[i]], k:OF[i]})).filter(x=>!gc||x.k===gc);
    v.gSub=v.vids.length+' video';
    v.wg=v.guides.map((g,i)=>({...g, n:i+1, sign:g.open?'−':'+', bd:g.open?'var(--ac)':'var(--line)'}));
    const cur=s.vid!=null?v.videos[s.vid]:null, inf=(cur&&INFO[VID[s.vid][0]])||['Bu videonun açıklaması henüz hazırlanmadı. Aşağıdaki bağlantıdan izleyebilirsin.',[],''];
    if(cur){ v.vName=cur.name; } v.vIntro=inf[0]; v.vParts=inf[1].map((p,i)=>({n:i+1,h:p[0],t:p[1]})); v.vHas=inf[1].length>0; v.vNote=inf[2]; v.vHasNote=!!inf[2];
    v.idle=s.scan!==1&&s.scan!==2; v.againT=T('Yeniden analiz et','Analyse again','Повторить анализ');
    v.heroT=T('Bilgisayarının donanımını, disk sağlığını ve eksiklerini tek seferde incele. Analiz hiçbir şeyi değiştirmez.','Check your hardware, disk health and missing items in one go. The analysis changes nothing.','Проверьте железо, здоровье дисков и чего не хватает. Анализ ничего не меняет.');
    v.tiles=[[T('Donanım','Hardware','Железо'),T('İşlemci, ekran kartı, RAM, anakart','CPU, GPU, RAM, motherboard','CPU, GPU, RAM, плата')],[T('Diskler','Disks','Диски'),T('Sağlık durumu ve boş alan','Health and free space','Здоровье и место')],[T('Başlangıç','Startup','Автозагрузка'),T('Açılışta çalışan uygulamalar','Apps that start with Windows','Программы автозапуска')],[T('Runtime ve sürücüler','Runtimes and drivers','Среды и драйверы'),T('Kurulu bileşen sürümleri ve eksik sürücüler','Installed component versions and missing drivers','Версии компонентов и отсутствующие драйверы')]].map(([h,t],i)=>({h,t,d:(i*0.3)+'s'}));
    const IC=['M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4','M3 7h18v10H3zM8 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM15 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM6 17v3','M3 8h18v8H3zM7 16v3M12 16v3M17 16v3M7 11v2M12 11v2M17 11v2','M4 4h16v16H4zM8 8h5v5H8zM16 8v8M8 16h5','M3 5l8-1v7H3zM13 4l8-1v8h-8zM3 13h8v7l-8-1zM13 13h8v8l-8-1z','M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6z','M4 5h16v6H4zM4 13h16v6H4zM8 8h1M8 16h1','M3 12h18M12 3c5 5 5 13 0 18-5-5-5-13 0-18zM12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z','M12 3l10 17H2zM12 10v4M12 17h.01','M13 2L4 14h7l-1 8 9-12h-7z'];
    const GOOD='#22c55e', WARN='#e8890c';
    const fmt=(k,x,i)=>{ let t=String(x), bg='var(--fg)';
      if(t==='On'||t==='True'){ t=T('Açık','On','Вкл.'); bg=GOOD; } else if(t==='Off'||t==='False'){ t=T('Kapalı','Off','Выкл.'); bg=WARN; }
      else if(/^Healthy/.test(t)){ t=t.replace('Healthy',T('Sağlıklı','Healthy','Исправен')); bg=GOOD; } else if(/^(Warning|Unhealthy)/.test(t)){ bg=WARN; }
      else if(i===8){ bg=/Kurulu görünmüyor|Not detected|Не обнаружен/.test(t)||/Sürücü sorunu|Driver problem|Проблема драйвера/.test(k)?WARN:/görünmüyor|Nothing|Всё|Runtime.*(sürüm|version|версии)/i.test(t+' '+k)?GOOD:WARN; }
      return {k,v:t,fg:bg}; };
    v.sys.forEach((c,i)=>{ c.ic=IC[i]||IC[0]; c.rows=c.manage?v.stApps.slice(0,4).map(a=>({k:a.name,v:a.impact+' · '+a.status,bg:'transparent'})):c.rows.map(r=>fmt(r.k,r.v,i)); });
    v.rings=v.stats.map(t=>({...t, g:parseInt(t.v,10)>85?'#e5484d':'#00498c 0,#2b9bf0'}));
    const first=i=>v.sys[i]&&v.sys[i].rows[0]?v.sys[i].rows[0]:null;
    v.specs=[first(0)&&first(0).v, first(1)&&first(1).k, first(2)&&first(2).v+' RAM', first(4)&&first(4).v].filter(Boolean);
    const disk=v.stats[2]?parseInt(v.stats[2].v,10):0; v.full=disk>85; v.fullT=T('C: diskinin %'+disk+'’i dolu. Bakım bölümünden yer açabilirsin.','Drive C: is '+disk+'% full. You can free space in Care.','Диск C: заполнен на '+disk+'%. Освободите место в разделе обслуживания.');
    v.vImg=s.vid!=null?'https://i.ytimg.com/vi/'+VID[s.vid][0]+'/hqdefault.jpg':''; v.vCh=s.vid!=null?v.videos[s.vid].ch:''; v.vClose=()=>this.setState({vid:null}); v.vShut=T('Kapat','Close','Закрыть');
    v.scan=()=>{ this.setState({scan:1}); this.loadSystem().catch(e=>{ this.setState({scan:0}); this.say('Lighter',String(e.message)); }); };
    const act=(item,action)=>async()=>{
      const body={name:item.name,id:item.id,location:item.location,action};
      if(action==='startup-disable'||action==='startup-enable'){
        const msg=action==='startup-disable'
          ? T(item.name+' başlangıçta otomatik açılmayacak. Devam edilsin mi?',item.name+' will no longer start automatically. Continue?',item.name+' больше не будет запускаться автоматически. Продолжить?')
          : T(item.name+' başlangıçta yeniden etkinleştirilecek. Devam edilsin mi?',item.name+' will be enabled at startup. Continue?',item.name+' снова будет запускаться автоматически. Продолжить?');
        this.say('Lighter',msg,()=>{ (async()=>{ const r=await this.run('process',body); if(r) await this.loadSystem(); })(); });
        return;
      }
      const r=await this.run('process',body); if(r) this.loadSystem();
    };
    v.stApps=s.startup.map(a=>{ const lv=a.impact; return {name:a.name.replace(/_[0-9A-F]{16,}$/i,'').replace(/^MicrosoftEdgeAutoLaunch$/,'Microsoft Edge'),pub:a.publisher||'',l:a.name[0],
      impact:T('Açılış: ','Boot: ','Запуск: ')+(lv<0?T('ölçülmedi','not measured','нет данных'):[T('düşük','low','низкое'),T('orta','medium','среднее'),T('yüksek','high','высокое')][lv]), ic:lv<0?'var(--mut)':['var(--mut)','var(--hd)','var(--warn)'][lv],
      cpu:'-', ram:a.ram+' MB', status:a.running?T('Çalışıyor','Running','Работает'):T('Kapalı','Not running','Не запущено'),
      canStop:a.running, canEco:a.running, canToggleStartup:a.managed===true,
      startupT:a.enabled?T('Başlangıçtan çıkar','Disable startup','Отключить запуск'):T('Başlangıca ekle','Enable startup','Включить запуск'),
      stopT:T('İşlemi durdur','Stop process','Остановить процесс'), ecoT:T('EcoQoS uygula','Apply EcoQoS','Включить EcoQoS'),
      stop:act(a,'stop'), eco:act(a,'eco'), startup:act(a,a.enabled?'startup-disable':'startup-enable')}; });
    v.sys.forEach(c=>{ if(c.manage) c.rows=v.stApps.slice(0,4).map(a=>({k:a.name,v:a.impact+' · '+a.status})); });
    v.others=v.sys.filter(c=>!c.manage); v.stTop=v.stApps.slice(0,6); v.stGo=()=>this.setState({page:'start',n:s.n+1}); v.stGoT=T('Yönet','Manage','Управлять');
    const measured=s.startup.filter(a=>a.impact>=0), hi=measured.filter(a=>a.impact===2).length;
    v.stHint=measured.length
      ? s.startup.length+T(' başlangıç öğesi · ',' startup entries · ',' элементов автозагрузки · ')+hi+T(' yüksek etkili (',' high impact (',' с высоким влиянием (')+measured.length+T(' ölçüldü)',' rated)',' оценено)')
      : s.startup.length+T(' başlangıç öğesi · Windows etki bilgisi ölçülmedi',' startup entries · Windows impact rating unavailable',' элементов автозагрузки · оценка влияния Windows недоступна');
    v.specLine=(v.specs||[]).join('  ·  ');
    const d=s.dlg; v.dlg=!!d; v.dT=d&&d.title; v.dX=d&&d.text; v.dAsk=!!(d&&d.ok);
    v.dNo=d&&d.ok?T('Vazgeç','Cancel','Отмена'):T('Kapat','Close','Закрыть'); v.dYes=T('Onaylıyorum','I approve','Подтверждаю');
    v.dClose=()=>this.setState({dlg:null}); v.dRun=()=>{ const f=d.ok; this.setState({dlg:null}); f(); };
    return v;
  }
}
VID.push(['G6NajL0Np1U','Bozuk ya da soluk NVAPI HDR nasıl düzeltilir?','',[]],['UeDyXWxlO7I','RHI: DLSS, RenoDX HDR ve OptiScaler tek uygulamada','',[]],['Q62GdKl4T3Q','CS2 gecikme ayarları testi: G-Sync, V-Sync, Reflex','',[]],['R34OIW8pf_g','Eski RTX kartlarda DLSS 5','',[]],['RwhXRchczPg','','',[]]);
// [kısaca, [[alt başlık, açıklama]], uyarı notu]
const INFO={
Sb5excrfbHk:['Windows’un renk yönetimi özelliği, monitörünün renklerini sen fark etmeden değiştirebiliyor.',[['Sorun ne?','“Uygulamalar için rengi otomatik yönet” açıkken renkler beklediğinden farklı görünebilir.'],['Nerede?','Ayarlar → Sistem → Ekran bölümündeki renk ayarlarına bak.'],['Nasıl anlarsın?','Özelliği kapatıp açarak tanıdık bir görselde renkleri karşılaştır.']],'Renk hassas iş yapıyorsan değiştirmeden önce mevcut ayarını not al.'],
'2ei1STveLYc':['PC’de oyun oynayan herkese yönelik 12 ipucu.',[['İçerik','On iki maddenin ayrıntılı dökümü henüz eklenmedi; videoyu izleyerek görebilirsin.'],['Dil','Türkçe altyazı mevcut.']],''],
'5mWMP96UdGU':['Görüntü yırtılmasını önlerken gecikmeyi düşük tutmanın doğru yolu.',[['Sık yapılan hata','FPS’i tam yenileme hızına sabitlemek. 240 Hz’de 240 FPS sınırı eşitlemeyi devre dışı bırakır.'],['Gizli tuzak','G-Sync + V-Sync açık ve sınır yoksa düz V-Sync gibi davranır; videodaki ölçümde 25–26 ms.'],['Yöntem 1','G-Sync + V-Sync + Reflex “On + Boost”. 240 Hz’de FPS 224’te tutulur.'],['Yöntem 2','G-Sync + V-Sync + yenileme hızının 3 altında FPS sınırı (240 Hz’de 237).'],['En düşük gecikme','Sınırsız FPS + Reflex; fark küçüktür ve yırtılma görülür.']],'İki yöntemi de dene ve hangisinin sana daha iyi geldiğine bak.'],
Lu6X6lhSU_U:['CS2’de daha yüksek FPS için baştan sona bir rehber.',[['Kapsam','Otomatik Windows kurulumundan BIOS tarafındaki ayarlara kadar uzanıyor.'],['Son bölüm','Load Line Calibration (LLC) ayarı da ele alınıyor.']],'LLC bir voltaj ayarıdır. Lighter voltaj değişikliği önermez; bu kısmı kendi sorumluluğunda değerlendir.'],
bI0WaBPpGzc:['Fare ve klavyeyi hangi USB portuna takmanın gecikmeyi en aza indirdiği test ediliyor.',[['Test yöntemi','Portların gecikmesinin nasıl ölçüldüğü anlatılıyor.'],['Karşılaştırma','İşlemciye bağlı portlar, yonga setine bağlı portlar ve USB hub.'],['Ek konular','MSI modu, kesme önceliği ve yoklama hızının (polling rate) etkisi.']],'Kendi anakartında hangi portun işlemciye bağlı olduğunu kılavuzundan kontrol et.'],
lRrVmrAfro4:['CS2’de tuş girişlerinin nasıl işlendiği ve klavyenin nasıl ayarlanacağı.',[['Temel','Subtick sistemi girişleri nasıl işliyor?'],['Hareket','Micro strafing ile counter strafing farkı.'],['Manyetik klavyeler','Rapid trigger ve tuş algılama mesafesi, tepki süresi testi.'],['Yoklama hızı','1000 Hz ile 8000 Hz karşılaştırması ve önerilen ayarlar.']],''],
cbvdf8PPwJo:['NVIDIA kartlarda G-Sync ve Denetim Masası ayarları, adım adım (Fransızca anlatım).',[['Bağlantı','Mümkünse DisplayPort; monitör menüsünde Adaptive Sync / VRR açık.'],['Ekran','En yüksek çözünürlük ve yenileme hızı, RGB, “Tam” aralık. G-Sync yalnızca tam ekran modunda.'],['3D ayarları','Düşük gecikme: Ultra. Güç: maksimum performans. Gölgelendirici önbelleği: sınırsız.'],['FPS sınırı','Yenileme hızının 3 altı (120 Hz’de 117).'],['Rekabetçi oyunlar','O oyuna özel V-Sync, FPS sınırı ve düşük gecikme modunu kapat.']],'Sürücü güncellemeleri bazı ayarları sıfırlayabilir; güncellemeden sonra kontrol et.'],
j08cAZGMhTM:['NVIDIA App içindeki ekran, grafik ve katman ayarlarının nasıl yapılacağı.',[['Ekran ayarları','Videoda 02:10’da başlıyor.'],['Grafik ayarları','07:27’de genel ve oyun bazlı ayarlar.'],['NVIDIA katmanı','12:32’de oyun içi menü.'],['RTX HDR','15:30’da anlatılıyor.']],'Aynı içeriğin yazılı hali TechSpot’ta da var.'],
r87cOPfXIyA:['AMD ekran kartı sahipleri için Adrenalin yazılımında açılacak ve kapatılacak ayarlar.',[['Ekran','Windows’tan en yüksek yenileme hızını seç; FreeSync / VRR’yi aç.'],['Renk','RGB 4:4:4 tam aralık; gerekirse 8 bite in.'],['FSR','Desteklenen kartlarda FSR sürücü yükseltmesini açık bırak; Alt+R ile doğrula.'],['Kapalı tut','HYPR-RX, Super Resolution, Fluid Motion Frames, Enhanced Sync, Boost.'],['Duruma göre','Anti-Lag oyun bazında; Image Sharpening 2; FPS sınırı için Chill.']],'Anti-Lag sonrası takılma olursa kapat.'],
mOSHbCGyJ9c:['DLSS 4.5 ile gelen yenilikler, ön ayarların farkı ve nasıl açılacağı.',[['Yenilik','İkinci nesil Transformer modeli; 6X dinamik kare üretimi yalnızca RTX 50’de.'],['K / M / L','K hafif, M performans modu için, L ultra performans için en ağırı.'],['Açma','Sürücüyü güncelle → NVIDIA App → Grafik → DLSS geçersiz kılma → Önerilen.'],['Kontrol','Alt+Z katmanındaki istatistiklerden aktif ön ayarı gör.']],'RTX 20 ve 30 serisinde M ve L daha çok performans götürür.'],
G6NajL0Np1U:['NVAPI HDR bozuk ya da soluk göründüğünde nasıl düzeltileceğini anlatan rehber.',[['Araçlar','Video açıklamasında ReShade ve uyumlu oyunlara RenoDX kuran RHI aracı paylaşılıyor.'],['Ne zaman?','Oyunda HDR renkleri yıkanmış ya da yanlış görünüyorsa.']],'ReShade gibi araçlar çevrim içi oyunlarda hile koruması sorunu çıkarabilir.'],
UeDyXWxlO7I:['RHI, oyunlara görüntü modlarını tek uygulamadan kurup güncellemeyi sağlayan bir araç.',[['Tek tıkla kurulum','Modları ayrı ayrı indirmek yerine aynı uygulamadan kurup güncelliyorsun.'],['RenoDX HDR','Uyumlu oyunlarda HDR görüntüsünü iyileştiren mod.'],['DLSS ve OptiScaler','Ölçekleme teknolojilerini oyunlarda değiştirmeye ya da eklemeye yarıyor.'],['Kare üretimi','Videoda tüm RTX kartlar için kare üretiminden söz ediliyor; Display Commander’ın kareleri daha akıcı sıraladığı anlatılıyor.'],['İndirme','Video açıklamasında RHI’nin GitHub sayfasının bağlantısı var.']],'Oyun dosyalarını değiştiren araçları çevrim içi oyunlarda kullanma; önce oyun dosyalarının yedeğini al.'],
R34OIW8pf_g:['Eski nesil RTX ekran kartlarında DLSS 5 konusunu ele alan video.',[['Resmi durum','NVIDIA önceliği RTX 50’ye verdi, RTX 40 desteğini sonradan açıkladı. RTX 30 ve 20 için resmi plan duyurulmadı (genel bilgi).'],['Eski kartlar','Bu kartlarda DLSS 5 topluluk modlarıyla deneysel olarak çalıştırılıyor (genel bilgi).'],['Performans','Desteklenmeyen kartlarda FPS çok ciddi düşebilir; önce tek bir oyunda dene (genel bilgi).']],'Modları çevrim içi oyunlarda kullanma; hile koruması hesabını engelleyebilir.'],
Q62GdKl4T3Q:['CS2’de gecikmeyi etkileyen eşitleme ve düşük gecikme ayarlarının testi.',[['Test edilenler','G-Sync, V-Sync, NVIDIA Reflex ve Low Latency modu.'],['Amaç','Hangi birleşimin daha düşük gecikme verdiğini görmek.']],'Sonuçlar monitör ve sisteme göre değişebilir.']};
const CAT=[1,3,1,3,4,4,2,2,2,2,1,2,3,0,0];
// Bakım: [kimlik, tr|en|ru ad, tr|en|ru ne yapılacağı, tür] tür: clean = siler, check = yalnızca inceler, repair = onarır
const CARE=[
['temp','Geçici dosyalar|Temporary files|Временные файлы','Windows ve uygulamaların geçici dosyalarının bulunduğu alanlar temizlenir. Yalnızca 1 günden eski dosyalar alınır; kullanımda olanlar atlanır. Belgeler, Masaüstü ve İndirilenler klasörlerine dokunulmaz.|Cleans temporary files created by Windows and apps. Only files older than 1 day are removed; files in use are skipped. Documents, Desktop and Downloads are not touched.|Очищаются временные файлы Windows и приложений старше одного дня; используемые файлы пропускаются. Документы, рабочий стол и загрузки не затрагиваются.','clean'],
['dns','DNS önbelleği|DNS cache|Кэш DNS','DNS önbelleği temizlenir. Dosya silinmez.|Flushes the DNS cache. No files are deleted.|Очищает кэш DNS.','clean'],
['bin','Geri dönüşüm kutusu|Recycle bin|Корзина','Kutudaki her şey KALICI olarak silinir.|Everything in the bin is deleted permanently.|Всё в корзине удаляется навсегда.','clean'],
['wu','Windows Update önbelleği|Windows Update cache|Кэш обновлений','İndirilmiş güncelleme dosyaları silinir; Windows gerekirse yeniden indirir.|Deletes downloaded update files; Windows downloads them again if needed.|Удаляет скачанные обновления.','clean'],
['sfc','SFC taraması|SFC scan|Проверка SFC','Sistem dosyaları kontrol edilir ve bozuk olanlar onarılır (sfc /scannow).|Checks and repairs system files (sfc /scannow).|Проверяет и чинит системные файлы.','repair'],
['dism','DISM onarımı|DISM repair|Восстановление DISM','Windows bileşen deposu kontrol edilip onarılır. İnternet gerekebilir.|Repairs the Windows component store; may need internet.|Чинит хранилище компонентов.','repair'],
['disk','Disk kontrolü|Disk check|Проверка диска','C: diski hata için taranır, hiçbir şey değiştirilmez.|Scans drive C: for errors without changing anything.|Проверяет диск C: без изменений.','check'],
['store','Bileşen deposu analizi|Component store analysis|Анализ компонентов','Deponun boyutu ve temizlik gerekip gerekmediği gösterilir.|Shows the store size and whether cleanup is recommended.|Показывает размер хранилища.','check']];
class CareApp extends App {
  async scanCare(){ this.setState({careBusy:true}); try{ const d=await api('scan'); this.setState({care:d,careBusy:false}); }catch(e){ this.setState({careBusy:false}); this.say('Lighter',String(e.message)); } }
  async runCare(ids){ await this.run('maint',{ids}); this.scanCare(); }
  renderVals(){
    const v=super.renderVals(), s=this.state, T=(...a)=>this.T(...a), li=['tr','en','ru'].indexOf(s.lang), L=x=>x.split('|')[li];
    const d=s.care||{}, sel=s.csel||{}, size=b=>b==null?'—':b>=1073741824?(b/1073741824).toFixed(1)+' GB':b>=1048576?(b/1048576).toFixed(1)+' MB':Math.round(b/1024)+' KB';
    const preview=ids=>()=>{
      if(!ids.length) return this.say('Lighter',T('Önce işlem seç.','Select something first.','Сначала выберите.'));
      const details=CARE.filter(c=>ids.includes(c[0])).map(c=>'• '+L(c[1])+(d[c[0]]!=null?' ('+size(d[c[0]])+')':'')+'\n'+L(c[2])).join('\n\n');
      const warnings=[];
      if(ids.includes('temp')) warnings.push(T('Windows ve uygulamaların geçici dosyaları arasından yalnızca 1 günden eski olanlar kaldırılır. Bu dosyalar Geri Dönüşüm Kutusu’na taşınmaz. Belgeler, Masaüstü ve İndirilenler klasörlerine dokunulmaz.','Only temporary files older than one day are removed. They are not moved to the Recycle Bin. Documents, Desktop and Downloads are not touched.','Удаляются только временные файлы старше одного дня. Они не перемещаются в корзину. Документы, рабочий стол и загрузки не затрагиваются.'));
      if(ids.includes('bin')) warnings.push(T('Geri Dönüşüm Kutusu boşaltılır. İçindeki dosyalar kalıcı olarak silinir.','The Recycle Bin is emptied. Its contents are permanently deleted.','Корзина очищается; её содержимое удаляется безвозвратно.'));
      if(ids.includes('wu')) warnings.push(T('İndirilmiş Windows Update dosyaları silinir. Windows ihtiyaç duyarsa bunları yeniden indirir.','Downloaded Windows Update files are removed. Windows can download them again if needed.','Загруженные файлы Windows Update удаляются; при необходимости Windows скачает их снова.'));
      const warning=warnings.length?'\n\n⚠ '+warnings.join('\n'):'';
      this.say(T('Şunlar yapılacak','This will happen','Будет выполнено'), details+warning, ()=>this.runCare(ids));
    };
    v.isCare=s.page==='care'&&!v.searching; v.cName=T('Bakım','Care','Обслуживание');
    v.cBg=s.page==='care'?'var(--ac)':'transparent'; v.cFg=s.page==='care'?'var(--on)':'var(--fg)';
    v.goCare=()=>{ this.setState({page:'care',q:'',n:s.n+1}); this.scanCare(); };
    const total=['temp','bin','wu'].reduce((a,k)=>a+(d[k]||0),0);
    v.cTitle=T('Windows Bakım Merkezi','Windows Care Center','Центр обслуживания');
    v.cSub=T('Her işlemden önce hangi alanın temizleneceğini ve nelerin etkileneceğini görebilirsin. Geçici dosyalar ve indirilen Windows Update paketleri temizlenir. Geri Dönüşüm Kutusu’nu boşaltmak içindekileri kalıcı olarak kaldırır.','Before each cleanup, you can see which area is affected. Temporary files and downloaded Windows Update packages are removed. Emptying the Recycle Bin permanently removes its contents.','Перед очисткой можно увидеть, какие данные будут затронуты. Временные файлы и загруженные пакеты Windows Update удаляются. Очистка корзины удаляет её содержимое навсегда.');
    v.cStats=[[T('Temizlenebilir','Cleanable','Можно очистить'),s.care?size(total):'—'],[T('Toplam temizlenen','Total cleaned','Всего очищено'),size(d.cleaned||0)],[T('C: boş alan','C: free','Свободно на C:'),size(d.free)],[T('Durum','Status','Статус'),s.careBusy?T('Taranıyor…','Scanning…','Сканирование…'):T('Hazır','Ready','Готово')]].map(([k,x])=>({k,v:x}));
    v.cUsed=d.total?Math.round(100-100*d.free/d.total)+'%':'0%';
    const card=c=>({name:L(c[1]), desc:L(c[2]), size:d[c[0]]!=null?size(d[c[0]]):'', badge:c[0]==='bin'?T('Kalıcı silme','Permanent delete','Удаление навсегда'):c[0]==='temp'?T('Geçici dosya temizliği','Temporary file cleanup','Очистка временных файлов'):c[0]==='wu'?T('Yeniden indirilebilir','Can be redownloaded','Можно скачать снова'):'', on:!!sel[c[0]], bd:['temp','bin','wu'].includes(c[0])?'var(--warn)':sel[c[0]]?'var(--ac)':'var(--line)', toggle:()=>this.setState({csel:{...sel,[c[0]]:!sel[c[0]]}}), run:preview([c[0]])});
    v.cClean=CARE.filter(c=>c[3]==='clean').map(card); v.cTools=CARE.filter(c=>c[3]!=='clean').map(card);
    v.cCleanT=T('Temizlik','Cleanup','Очистка'); v.cToolT=T('Kontrol ve onarım','Check and repair','Проверка и ремонт');
    v.cScanT=T('Yeniden tara','Scan again','Сканировать'); v.cScan=()=>this.scanCare();
    v.cGoT=T('Seçilenleri temizle','Clean selected','Очистить выбранное'); v.cGo=preview(CARE.filter(c=>c[3]==='clean'&&sel[c[0]]).map(c=>c[0]));
    v.cRunT=T('İncele ve çalıştır','Review and run','Запустить');
    return v;
  }
}
// Ek ayarlar: [grup sırası, 'tr|en|ru|açıklama tr~en~ru|işaret', Gelişmiş ön ayarında mı]
[[0,'Pano geçmişini kapat|No clipboard history|Без журнала буфера|Win+V pano geçmişi tutulmaz.~Turns off Win+V clipboard history.~Отключает журнал буфера Win+V.|',0],
[0,'Tarayıcı ve Office telemetrisi|Browser and Office telemetry|Телеметрия браузеров и Office|Chrome, Firefox ve Office’in kullanım verisi göndermesini politika ile kapatır.~Turns off usage data in Chrome, Firefox and Office by policy.~Отключает телеметрию Chrome, Firefox и Office.|',1],
[1,'Klasör türü algılamayı kapat|No folder type detection|Без определения типа папок|Büyük klasörler Dosya Gezgini’nde daha hızlı açılabilir.~Large folders may open faster in Explorer.~Большие папки могут открываться быстрее.|',1],
[1,'svchost bölmesini kapat|No svchost splitting|Без разделения svchost|Servisler daha az işlemde toplanır. İşlem sayısı azalır ama bir servis çökerse diğerlerini etkileyebilir.~Groups services into fewer processes; one crash may affect others.~Меньше процессов, но сбой затронет соседние службы.|a',0],
[2,'Filtre ve geçiş tuşlarını kapat|No filter and toggle keys|Без фильтрации клавиш|Oyunda tuşa uzun basınca çıkan erişilebilirlik uyarıları engellenir.~Stops accessibility prompts from long key presses.~Без подсказок при долгом нажатии.|',1],
[4,'IPv6’yı tamamen kapat|Disable IPv6 fully|Полностью откл. IPv6|Bazı ağ, VPN ve Xbox özellikleri çalışmayabilir. Sorun yoksa kapatma.~May break some network, VPN and Xbox features.~Может нарушить сеть, VPN и Xbox.|a',0],
[5,'Galeriyi gizle, Bu Bilgisayar ile aç|Hide Gallery, open This PC|Скрыть Галерею|Dosya Gezgini “Bu Bilgisayar” ile açılır, Galeri gizlenir.~Explorer opens This PC and hides Gallery.~Проводник открывает «Этот компьютер».|',0],
[5,'Bildirim merkezini kapat|Disable notification center|Откл. центр уведомлений|Bildirimler ve takvim açılır penceresi kapanır. Önemli uyarıları kaçırabilirsin.~No notifications or calendar flyout; you may miss alerts.~Без уведомлений и календаря.|a',0],
[5,'Saati UTC olarak yorumla|Read clock as UTC|Часы в UTC|Yalnızca Linux ile çift önyükleme yapıyorsan gerekir.~Only needed when dual booting with Linux.~Нужно только при двойной загрузке с Linux.|a',0],
[5,'Uzun dosya yollarını aç|Enable long paths|Длинные пути|260 karakter yol sınırını destekleyen programlarda kaldırır.~Removes the 260 character limit for supporting apps.~Снимает лимит 260 символов.|',1],
[6,'OneDrive eşitlemesini kapat|Turn off OneDrive sync|Откл. синхронизацию OneDrive|OneDrive kaldırılmaz ama dosya eşitlemez.~OneDrive stays installed but stops syncing.~OneDrive остаётся, но не синхронизирует.|a',0],
[7,'BIOS yazılım enjeksiyonunu engelle|Disable WPBT|Отключить WPBT|Anakart üreticisinin Windows’a kendiliğinden program yüklemesini engeller (WPBT).~Stops firmware from installing software into Windows (WPBT).~Запрещает прошивке ставить программы.|',1],
[7,'Kayıt defteri yedeğini aç|Enable registry backup|Резервная копия реестра|Windows kayıt defterini düzenli olarak yedekler.~Windows backs up the registry periodically.~Периодическая копия реестра.|',1]
].forEach(([g,x,adv])=>{ G[g][1].push(x); if(adv) SETS[2].push(x.split('|')[0]); });
U.tr[3][2]='Kapsamlı'; U.en[3][2]='Advanced'; U.ru[3][2]='Продвинутый';
app=new CareApp(); draw();
(async()=>{ let ch={}; try{ ch=JSON.parse(localStorage.getItem('lighter-ch')||'{}'); }catch(e){}
  app.setState({ch});
  try{ Object.assign(ch, await api('channels',{ids:VID.map(x=>x[0]).filter(id=>!ch[id])})); }catch(e){}
  app.setState({ch:{...ch}});
  await Promise.all(VID.map(async x=>{ if(ch[x[0]]&&ch[x[0]].author) return;
    try{ const d=await (await fetch('https://noembed.com/embed?url=https://www.youtube.com/watch?v='+x[0])).json(); if(d.author_name){ ch[x[0]]={author:d.author_name,title:d.title}; app.setState({ch:{...ch}}); } }catch(e){} }));
  try{ localStorage.setItem('lighter-ch',JSON.stringify(ch)); }catch(e){}
})();
const lighterHeartbeat=setInterval(()=>api('ping').catch(()=>{}),15000);
addEventListener('pagehide',()=>{ clearInterval(lighterHeartbeat); fetch('/api/bye',{method:'POST',headers:{'X-Token':TOKEN},body:'{}',keepalive:true}).catch(()=>{}); });
addEventListener('keydown',e=>{ if(e.key==='Escape') app.setState({vid:null,dlg:null}); });

</script></body></html>
'@
$logoDir = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'logolar' }
$token = [guid]::NewGuid().ToString('N'); $hostName = '127.0.0.1:47831'
$web = New-Object Net.HttpListener; $web.Prefixes.Add("http://$hostName/")
try { $web.Start() } catch { Write-Warning "Lighter zaten açık olabilir: $_"; Start-Sleep 5; return }
$url = "http://$hostName/#$token"
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (Test-Path $edge) {
  # Kısayol explorer ile açılır; böylece tarayıcı yönetici haklarıyla çalışmaz
  $lnk = Join-Path $dir 'ac.lnk'; $s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
  $s.TargetPath = $edge; $s.Arguments = "--app=$url --window-size=1120,760"; $s.Save()
  Start-Process explorer.exe "`"$lnk`""; Start-Sleep 4; Remove-Item $lnk -ErrorAction SilentlyContinue
} else { Write-Host "Tarayıcıda aç: $url" }
Write-Host 'Lighter çalışıyor. Bu pencereyi kapatırsan program durur.'
$pending = $web.GetContextAsync()
$lastHeartbeat = Get-Date
$closing = $false
while ($true) {
  if (-not $pending.Wait(5000)) {
    if ($closing -or ((Get-Date) - $lastHeartbeat).TotalSeconds -gt 90) { break }
    continue
  }
  $ctxt = $pending.Result; $rq = $ctxt.Request; $rs = $ctxt.Response; $status = 200; $type = 'application/json'
  try {
    if ($rq.UserHostName -ne $hostName) { $status = 403; $out = 'yasak' }
    elseif ($rq.HttpMethod -eq 'GET' -and $rq.Url.AbsolutePath -eq '/') { $out = $html; $type = 'text/html' }
    elseif ($rq.HttpMethod -eq 'GET' -and $rq.Url.AbsolutePath.StartsWith('/logo/')) {
      # logolar klasöründeki dosyalar; yalnızca klasörde listelenen ada eşleşen sunulur
      $want = [uri]::UnescapeDataString($rq.Url.AbsolutePath.Substring(6))
      $file = if ($logoDir -and (Test-Path $logoDir)) { Get-ChildItem $logoDir -File | Where-Object { $_.BaseName -eq $want -and $_.Extension -in '.png', '.jpg', '.jpeg', '.ico', '.svg', '.webp' } | Select-Object -First 1 }
      if ($file) {
        $img = [IO.File]::ReadAllBytes($file.FullName)
        $rs.ContentType = @{ '.png' = 'image/png'; '.jpg' = 'image/jpeg'; '.jpeg' = 'image/jpeg'; '.ico' = 'image/x-icon'; '.svg' = 'image/svg+xml'; '.webp' = 'image/webp' }[$file.Extension.ToLower()]
        $rs.OutputStream.Write($img, 0, $img.Length)
      } else { $rs.StatusCode = 404 }
      $rs.Close(); $pending = $web.GetContextAsync(); continue
    }
    elseif ($rq.HttpMethod -ne 'POST' -or $rq.Headers['X-Token'] -cne $token) { $status = 403; $out = 'yasak' }
    else {
      $req = (New-Object IO.StreamReader($rq.InputStream, [Text.Encoding]::UTF8)).ReadToEnd() | ConvertFrom-Json
      $res = switch ($rq.Url.AbsolutePath) {
        '/api/ping' { $lastHeartbeat = Get-Date; @{} }
        '/api/bye' { $closing = $true; @{} }
        '/api/scan' { Get-Care }
        '/api/maint' { @{ message = Invoke-Care $req.ids } }
        '/api/channels' { Get-Channels $req.ids }
        '/api/system' { Get-System }
        '/api/apply' { @{ message = Invoke-Tweaks $req $false } }
        '/api/undo' { @{ message = Invoke-Tweaks $req $true } }
        '/api/apps' { @{ message = Invoke-Apps $req } }
        '/api/process' { @{ message = Invoke-Process $req } }
        default { throw 'bilinmeyen istek' }
      }
      $out = $res | ConvertTo-Json -Depth 8 -Compress
    }
  } catch { $status = 500; $out = $_.Exception.Message; Log "HATA $_" }
  try { $bytes = [Text.Encoding]::UTF8.GetBytes([string]$out); $rs.StatusCode = $status; $rs.ContentType = "$type; charset=utf-8"; $rs.OutputStream.Write($bytes, 0, $bytes.Length); $rs.Close() } catch { }
  if ($closing) { break }
  $pending = $web.GetContextAsync()
}
try { $web.Stop() } catch { }
try { $web.Close() } catch { }
[Environment]::Exit(0)
