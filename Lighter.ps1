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
$coreDir = Join-Path $PSScriptRoot 'Core'
foreach ($moduleName in @('Storage.psm1','Diagnostics.psm1','Network.psm1','Applications.psm1','ChangeHistory.psm1')) {
  $modulePath = Join-Path $coreDir $moduleName
  if (-not (Test-Path -LiteralPath $modulePath -PathType Leaf)) { throw "Lighter modülü bulunamadı: $moduleName" }
  Import-Module -Name $modulePath -Force -ErrorAction Stop
}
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
X "Klasik sağ tık" { New-Item "$ctx\InprocServer32" -Force -Value '' | Out-Null } { param($old) Restore-RegTree $ctx $old } { Save-RegTree $ctx }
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
    $shown = if ($req.labels.$n) { $req.labels.$n } else { $n }
    if (-not $T.ContainsKey($n)) { $bad += "• $shown"; continue }
    try {
      if ($undo) { Undo-Tweak $T[$n] } else { Set-Tweak $T[$n] }
      $ok++
      $reversible = -not ($T[$n].ContainsKey('on') -and -not $T[$n].off)
      $historyAction = if ($undo) { 'restored' } else { 'applied' }
      Add-LighterChangeHistory -Name $n -Action $historyAction -Reversible $reversible
      Log "OK $n"
    } catch {
      $m = $_.Exception.Message
      $hint = if ($m -match 'tekrar dene|geri alınamaz') { " ($m)" }
      $bad += "• $shown$hint"
      Add-LighterChangeHistory -Name $n -Action 'failed' -Reversible $true -Details $m
      Log "HATA $n $_"
    }
  }
  $en = $req.lang -eq 'en'; $ru = $req.lang -eq 'ru'
  $msg = if ($en) { "Settings $(if ($undo) { 'undone' } else { 'applied' }): $ok" } elseif ($ru) { "$(if ($undo) { 'Отменено' } else { 'Применено' }) настроек: $ok" } else { "$ok ayar $(if ($undo) { 'geri alındı' } else { 'uygulandı' })." }
  if ($bad.Count) {
    $head = if ($en) { "Settings that failed: $($bad.Count)" } elseif ($ru) { "Не удалось настроек: $($bad.Count)" } else { "$($bad.Count) ayar yapılamadı:" }
    $msg += "`n`n$head`n$($bad -join "`n")"
  }
  $restart = if ($en) { 'Restart your PC to finish applying the changes.' } elseif ($ru) { 'Перезагрузите компьютер, чтобы изменения вступили в силу.' } else { 'Değişikliklerin tamamı için bilgisayarı yeniden başlat.' }
  "$msg`n`n$restart$note"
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
function Start-UserPowerShell($scriptText) {
  # WinGet must run as the interactive desktop user, not from Lighter's elevated token.
  $sessionId = (Get-Process -Id $PID).SessionId
  $explorer = Get-CimInstance -ClassName Win32_Process -Filter "Name = 'explorer.exe'" -ErrorAction Stop |
    Where-Object { $_.SessionId -eq $sessionId } | Select-Object -First 1
  if (-not $explorer) { throw 'Masaüstü kullanıcısı bulunamadı; WinGet yönetici penceresinden başlatılmadı.' }

  $owner = Invoke-CimMethod -InputObject $explorer -MethodName GetOwner -ErrorAction Stop
  if ($owner.ReturnValue -ne 0 -or -not $owner.User) { throw 'Masaüstü kullanıcısı belirlenemedi; WinGet güvenli şekilde başlatılamadı.' }
  $accountName = if ($owner.Domain) { "$($owner.Domain)\$($owner.User)" } else { [string]$owner.User }
  $desktopSid = (New-Object System.Security.Principal.NTAccount($accountName)).Translate([Security.Principal.SecurityIdentifier]).Value
  $currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  if ($desktopSid -ne $currentSid) {
    throw 'Windows oturumu farklı bir yönetici hesabıyla çalışıyor. WinGet işlemi için Lighter ile aynı kullanıcı hesabını kullanarak yeniden aç.'
  }

  $target = Join-Path $PSHOME 'powershell.exe'
  if (-not (Test-Path -LiteralPath $target)) { throw 'Windows PowerShell çalıştırılabilir dosyası bulunamadı.' }
  $scriptPath = Join-Path $env:TEMP ("Lighter-WinGet-" + [guid]::NewGuid().ToString('N') + '.ps1')
  $link = Join-Path $dir ("lighter-user-" + [guid]::NewGuid().ToString('N') + '.lnk')
  $shell = $null; $shortcut = $null
  try {
    # Launch a real script file so its contents need no nested shell escaping.
    $utf8Bom = New-Object System.Text.UTF8Encoding($true)
    [System.IO.File]::WriteAllText($scriptPath, $scriptText, $utf8Bom)

    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($link)
    $shortcut.TargetPath = $target
    $shortcut.Arguments = "-NoExit -NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`""
    $shortcut.WorkingDirectory = $env:USERPROFILE
    $shortcut.Save()

    # Explorer opens the shortcut with the normal desktop user's token.
    Start-Process explorer.exe -ArgumentList ('"' + $link + '"') -ErrorAction Stop
    Start-Sleep -Seconds 3
  }
  catch {
    Remove-Item -LiteralPath $scriptPath -Force -ErrorAction SilentlyContinue
    throw
  }
  finally {
    if (Test-Path -LiteralPath $link) { Remove-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue }
    if ($shortcut) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shortcut) }
    if ($shell) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell) }
  }
}
function Invoke-Apps($req) {
  $verb = if ($req.verb -eq 'upgrade') { 'upgrade' } else { 'install' }
  $apps = @(); $manual = @(); $adminCmds = @()
  foreach ($item in @($req.items)) {
    if (-not $item) { continue }
    $itemName = [string]$item.name
    $itemId = [string]$item.id
    $itemVerb = [string]$item.verb
    if ($itemVerb -notin @('install','upgrade','uninstall')) { throw "Geçersiz paket işlemi: $itemVerb" }
    if ($itemId -notmatch '^[A-Za-z0-9][A-Za-z0-9._+:-]{1,}

  if ($apps) {
    $json = ConvertTo-Json -InputObject @($apps) -Depth 4 -Compress
    $jsonB64 = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($json))
    $userScript = @'
$ErrorActionPreference = 'Continue'
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Write-Host 'HATA: WinGet yönetici yetkisiyle başlatıldığı için işlem durduruldu.' -ForegroundColor Red
  Read-Host 'Kapatmak için Enter'
  exit 1
}
$items = [Text.Encoding]::Unicode.GetString([Convert]::FromBase64String('__LIGHTER_JSON_B64__')) | ConvertFrom-Json
$winget = Get-Command winget.exe -ErrorAction SilentlyContinue
if (-not $winget) {
  Write-Host 'WinGet bulunamadı. Microsoft App Installer kurulumunu kontrol et.' -ForegroundColor Red
  Read-Host 'Kapatmak için Enter'
  exit 1
}
foreach ($item in $items) {
  Write-Host ''
  Write-Host "=== $($item.name) ($($item.id)) ===" -ForegroundColor Cyan
  $listOutput = & $winget.Source list --id $item.id -e --accept-source-agreements 2>&1 | Out-String
  $listExit = $LASTEXITCODE
  $installed = $listExit -eq 0 -and $listOutput.IndexOf([string]$item.id, [StringComparison]::OrdinalIgnoreCase) -ge 0
  $action = if ($item.verb -eq 'upgrade' -and $installed) { 'upgrade' } else { 'install' }
  if ($item.verb -eq 'uninstall') {
    if (-not $installed) {
      Write-Host 'Paket kurulu görünmüyor; kaldırma atlandı.' -ForegroundColor Yellow
      continue
    }
    $action = 'uninstall'
    Write-Host 'Kaldırma başlatılıyor.' -ForegroundColor Yellow
  } elseif ($item.verb -eq 'upgrade' -and -not $installed -and $item.strict) {
    Write-Host 'Paket kurulu değil; güncelleme atlandı.' -ForegroundColor Yellow
    continue
  } elseif ($item.verb -eq 'upgrade' -and -not $installed) {
    Write-Host 'Kurulu değil; yükleme başlatılıyor.' -ForegroundColor Yellow
  } elseif ($action -eq 'upgrade') {
    Write-Host 'Kurulu paket bulundu; güncelleme denetleniyor.' -ForegroundColor Green
  } else {
    Write-Host 'Kurulum başlatılıyor.' -ForegroundColor Green
  }
  if ($action -eq 'uninstall') {
    & $winget.Source $action --id $item.id -e --accept-source-agreements --disable-interactivity
  } else {
    & $winget.Source $action --id $item.id -e --accept-source-agreements --accept-package-agreements --disable-interactivity
  }
  if ($LASTEXITCODE -ne 0) {
    Write-Warning "$($item.name) işlemi hata koduyla bitti: $LASTEXITCODE"
  }
}
Write-Host ''
Write-Host 'WinGet işlemleri tamamlandı. Bu pencereyi kapatabilirsin.' -ForegroundColor Cyan
Read-Host 'Kapatmak için Enter'
Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue
'@
    $userScript = $userScript.Replace('__LIGHTER_JSON_B64__', $jsonB64)
    Start-UserPowerShell $userScript
  }

  if ($adminCmds) { Start-Process powershell.exe -ArgumentList "-NoExit -NoProfile -Command $($adminCmds -join '; ')" }
  foreach ($n in $manual) {
    $url = if ($Site.ContainsKey($n)) { $Site[$n] } else { 'https://www.bing.com/search?q=' + [uri]::EscapeDataString("$n official download") }
    Start-Process explorer.exe -ArgumentList ('"' + $url + '"')
  }

  $total = $apps.Count + $adminCmds.Count + $manual.Count
  $summary = "Toplam $total işlem başlatıldı. WinGet işlemleri normal kullanıcı yetkisiyle çalışır; güncelleme sekmesinde yalnızca kurulu ve güncelleme bulunan paketler işlenir."
  if ($manual) { $summary += [Environment]::NewLine + "WinGet kataloğunda olmayanlar için indirme sayfası açıldı: $($manual -join ', ')" }
  $summary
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
  $loc = ([string]$location).Replace('/', '\').Replace(':', '')
  if ($loc -match '^(HKCU|HKLM)\\.*\\Run$') {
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
    } catch { $skipped++ }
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

$uiPath = Join-Path $PSScriptRoot 'UI\index.html'
if (-not (Test-Path -LiteralPath $uiPath)) { throw 'Lighter UI dosyası bulunamadı: UI\index.html' }
$html = Get-Content -LiteralPath $uiPath -Raw -Encoding UTF8 = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'logolar' }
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
    elseif ($rq.HttpMethod -eq 'GET' -and $rq.Url.AbsolutePath -in @('/ui/app.js', '/ui/style.css')) {
      $assetName = if ($rq.Url.AbsolutePath -eq '/ui/app.js') { 'app.js' } else { 'style.css' }
      $assetPath = Join-Path (Join-Path $PSScriptRoot 'UI') $assetName
      if (Test-Path -LiteralPath $assetPath -PathType Leaf) {
        $asset = [IO.File]::ReadAllBytes($assetPath)
        $rs.ContentType = if ($assetName -eq 'app.js') { 'application/javascript; charset=utf-8' } else { 'text/css; charset=utf-8' }
        $rs.OutputStream.Write($asset, 0, $asset.Length)
      } else { $rs.StatusCode = 404 }
      $rs.Close(); $pending = $web.GetContextAsync(); continue
    }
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
        '/api/network' { Get-LighterNetworkDiagnostics }
        '/api/apps-state' { Get-LighterAppInventory }
        '/api/history' { @{ entries = @(Get-LighterChangeHistory -Limit 30) } }
        '/api/tweak-metadata' {
          $metadataPath = Join-Path (Join-Path $PSScriptRoot 'Data') 'tweak-metadata.json'
          if (-not (Test-Path -LiteralPath $metadataPath -PathType Leaf)) { throw 'Tweak metadata dosyası bulunamadı.' }
          Get-Content -LiteralPath $metadataPath -Raw -Encoding UTF8 | ConvertFrom-Json
        }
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
) { throw "Geçersiz WinGet paket kimliği: $itemId" }
    $apps += @{ name = $itemName; id = $itemId; verb = $itemVerb; strict = $true }
  }
  foreach ($n in @($req.names)) {
    if ($W.ContainsKey($n)) { $apps += @{ name = [string]$n; id = [string]$W[$n]; verb = $verb; strict = $false } }
    elseif ($n -eq '.NET Framework 3.5') { $adminCmds += 'dism.exe /Online /Enable-Feature /FeatureName:NetFx3 /All /NoRestart' }
    else { $manual += $n }
  }

  if ($apps) {
    $json = ConvertTo-Json -InputObject @($apps) -Depth 4 -Compress
    $jsonB64 = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($json))
    $userScript = @'
$ErrorActionPreference = 'Continue'
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Write-Host 'HATA: WinGet yönetici yetkisiyle başlatıldığı için işlem durduruldu.' -ForegroundColor Red
  Read-Host 'Kapatmak için Enter'
  exit 1
}
$items = [Text.Encoding]::Unicode.GetString([Convert]::FromBase64String('__LIGHTER_JSON_B64__')) | ConvertFrom-Json
$winget = Get-Command winget.exe -ErrorAction SilentlyContinue
if (-not $winget) {
  Write-Host 'WinGet bulunamadı. Microsoft App Installer kurulumunu kontrol et.' -ForegroundColor Red
  Read-Host 'Kapatmak için Enter'
  exit 1
}
foreach ($item in $items) {
  Write-Host ''
  Write-Host "=== $($item.name) ($($item.id)) ===" -ForegroundColor Cyan
  $listOutput = & $winget.Source list --id $item.id -e --accept-source-agreements 2>&1 | Out-String
  $listExit = $LASTEXITCODE
  $installed = $listExit -eq 0 -and $listOutput.IndexOf([string]$item.id, [StringComparison]::OrdinalIgnoreCase) -ge 0
  $action = if ($item.verb -eq 'upgrade' -and $installed) { 'upgrade' } else { 'install' }
  if ($item.verb -eq 'upgrade' -and -not $installed) {
    Write-Host 'Kurulu değil; yükleme başlatılıyor.' -ForegroundColor Yellow
  } elseif ($action -eq 'upgrade') {
    Write-Host 'Kurulu paket bulundu; güncelleme denetleniyor.' -ForegroundColor Green
  } else {
    Write-Host 'Kurulum başlatılıyor.' -ForegroundColor Green
  }
  & $winget.Source $action --id $item.id -e --accept-source-agreements --accept-package-agreements
  if ($LASTEXITCODE -ne 0) {
    Write-Warning "$($item.name) işlemi hata koduyla bitti: $LASTEXITCODE"
  }
}
Write-Host ''
Write-Host 'WinGet işlemleri tamamlandı. Bu pencereyi kapatabilirsin.' -ForegroundColor Cyan
Read-Host 'Kapatmak için Enter'
Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue
'@
    $userScript = $userScript.Replace('__LIGHTER_JSON_B64__', $jsonB64)
    Start-UserPowerShell $userScript
  }

  if ($adminCmds) { Start-Process powershell.exe -ArgumentList "-NoExit -NoProfile -Command $($adminCmds -join '; ')" }
  foreach ($n in $manual) {
    $url = if ($Site.ContainsKey($n)) { $Site[$n] } else { 'https://www.bing.com/search?q=' + [uri]::EscapeDataString("$n official download") }
    Start-Process explorer.exe -ArgumentList ('"' + $url + '"')
  }

  $total = $apps.Count + $adminCmds.Count + $manual.Count
  $summary = "Toplam $total işlem başlatıldı. WinGet normal kullanıcı yetkisiyle çalışır; Güncelle seçeneğinde kurulu olmayan uygulamalar da yüklenir."
  if ($manual) { $summary += [Environment]::NewLine + "WinGet kataloğunda olmayanlar için indirme sayfası açıldı: $($manual -join ', ')" }
  $summary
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
  $loc = ([string]$location).Replace('/', '\').Replace(':', '')
  if ($loc -match '^(HKCU|HKLM)\\.*\\Run$') {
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
    } catch { $skipped++ }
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

$uiPath = Join-Path $PSScriptRoot 'UI\index.html'
if (-not (Test-Path -LiteralPath $uiPath)) { throw 'Lighter UI dosyası bulunamadı: UI\index.html' }
$html = Get-Content -LiteralPath $uiPath -Raw -Encoding UTF8 = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'logolar' }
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
    elseif ($rq.HttpMethod -eq 'GET' -and $rq.Url.AbsolutePath -in @('/ui/app.js', '/ui/style.css')) {
      $assetName = if ($rq.Url.AbsolutePath -eq '/ui/app.js') { 'app.js' } else { 'style.css' }
      $assetPath = Join-Path (Join-Path $PSScriptRoot 'UI') $assetName
      if (Test-Path -LiteralPath $assetPath -PathType Leaf) {
        $asset = [IO.File]::ReadAllBytes($assetPath)
        $rs.ContentType = if ($assetName -eq 'app.js') { 'application/javascript; charset=utf-8' } else { 'text/css; charset=utf-8' }
        $rs.OutputStream.Write($asset, 0, $asset.Length)
      } else { $rs.StatusCode = 404 }
      $rs.Close(); $pending = $web.GetContextAsync(); continue
    }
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
        '/api/network' { Get-LighterNetworkDiagnostics }
        '/api/apps-state' { Get-LighterAppInventory }
        '/api/history' { @{ entries = @(Get-LighterChangeHistory -Limit 30) } }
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
