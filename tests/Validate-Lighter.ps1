$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceFiles = @(
    'Lighter.ps1',
    'install.ps1',
    'Core/Storage.psm1',
    'Core/Diagnostics.psm1',
    'Core/SystemAnalysis.psm1',
    'Core/Network.psm1',
    'Core/ChangeHistory.psm1',
    'tests/Validate-Lighter.ps1'
)

foreach ($relativePath in $sourceFiles) {
    $path = Join-Path $repoRoot $relativePath
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Gerekli dosya bulunamadı: $relativePath"
    }

    $sourceText = [System.IO.File]::ReadAllText($path)
    if ($sourceText.IndexOf([char]0x2018) -ge 0 -or $sourceText.IndexOf([char]0x2019) -ge 0) {
        throw "PowerShell dosyalarında tipografik tek tırnak kullanılamaz: $relativePath"
    }

    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile(
        $path,
        [ref]$tokens,
        [ref]$parseErrors
    ) | Out-Null

    if ($parseErrors.Count -gt 0) {
        foreach ($parseError in $parseErrors) {
            Write-Host ("Parse error in {0} at line {1}, column {2}: {3}" -f $relativePath, $parseError.Extent.StartLineNumber, $parseError.Extent.StartColumnNumber, $parseError.Message) -ForegroundColor Red
            if ($parseError.Extent.Text) { Write-Host ("  Code: " + $parseError.Extent.Text) -ForegroundColor Yellow }
        }
        throw "PowerShell sözdizimi hatası: $relativePath"
    }
    Write-Host "PowerShell OK: $relativePath" -ForegroundColor Green
}

$readmePath = Join-Path $repoRoot 'README.md'
$readmeText = Get-Content -LiteralPath $readmePath -Raw -Encoding UTF8
if ($readmeText -match '(?im)lighter-9me\.pages\.dev|irm\s+https?://[^\r\n]+\|\s*iex' -or $readmeText.Contains('Lighter Doctor')) {
    throw 'README eski kurulum komutunu veya kaldirilmasi istenen Doctor markalamasini icermemeli.'
}
if (-not $readmeText.Contains('curl.exe -fL https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1') -or -not $readmeText.Contains('powershell.exe -NoProfile -ExecutionPolicy Bypass -File')) {
    throw 'README tek satırlık kurulum yönergesi curl.exe ile indirme ve ayrı PowerShell sürecinde çalıştırma yöntemini kullanmalı.'
}

$mainPath = Join-Path $repoRoot 'Lighter.ps1'
$source = Get-Content -LiteralPath $mainPath -Raw -Encoding UTF8
$uiPath = Join-Path $repoRoot 'UI/app.js'
$htmlPath = Join-Path $repoRoot 'UI/index.html'
$cssPath = Join-Path $repoRoot 'UI/style.css'
$uiScript = Get-Content -LiteralPath $uiPath -Raw -Encoding UTF8
$html = Get-Content -LiteralPath $htmlPath -Raw -Encoding UTF8
$css = Get-Content -LiteralPath $cssPath -Raw -Encoding UTF8

foreach ($path in @($uiPath, $htmlPath, $cssPath)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Arayüz dosyası bulunamadı: $path"
    }
}
if ([string]::IsNullOrWhiteSpace($css)) { throw 'UI/style.css boş olamaz.' }
if (-not $html.Contains('<script src="/ui/app.js"></script>')) { throw 'HTML ayrı UI/app.js dosyasını yüklemeli.' }
if (-not $html.Contains('data-if="{{isDoctor}}"') -or -not $html.Contains('data-if="{{historyOpen}}"')) { throw 'Onarım sayfası ve değişiklik geçmişi çekmecesi arayüze bağlanmalı.' }
if ($html.Contains('{{doctorStats}}')) { throw 'Onarım ekranı gereksiz teknik sayaçlarla kalabalıklaştırılmamalı.' }
if ($html.Contains('data-if="{{isNetwork}}"') -or $html.Contains('onClick="{{goNetwork}}"')) { throw 'Ağ kategorisi arayüzden kaldırılmış olmalı.' }
if (-not $html.Contains('class="repair-scan"') -or -not $html.Contains('repair-ring')) { throw 'Onarım tarama animasyonu bulunmalı.' }
if (-not $html.Contains('data-alt="{{r.alt}}"') -or ([regex]::Matches($html,'src="{{r.icon}}"').Count -ne 1)) { throw 'Tek uygulama kataloğu logo kaynağı ve yedek baş harf göstermeli.' }
if ($html -match '\{\{!') { throw 'UI template koşulları özel ifadeler içermemeli; açık boolean alanlar kullanın.' }
if (-not $html.Contains('href="/ui/style.css"')) { throw 'HTML ayrı UI/style.css dosyasını yüklemeli.' }
if ($source -match '(?is)<script>.*?</script>') { throw 'JavaScript Lighter.ps1 içine yeniden gömülmemeli.' }

$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) {
    throw 'Node.js bulunamadı; UI JavaScript sözdizimi kontrol edilemedi.'
}

$jsPath = Join-Path $env:TEMP ("lighter-ui-" + [guid]::NewGuid().ToString('N') + '.js')
try {
    $utf8NoBom = New-Object -TypeName System.Text.UTF8Encoding -ArgumentList $false
    [System.IO.File]::WriteAllText($jsPath, $uiScript, $utf8NoBom)
    & $node.Source --check $jsPath
    if ($LASTEXITCODE -ne 0) { throw 'UI JavaScript sözdizimi kontrolü başarısız.' }
    Write-Host 'JavaScript OK: UI/app.js' -ForegroundColor Green
}
finally {
    Remove-Item -LiteralPath $jsPath -Force -ErrorAction SilentlyContinue
}

$version = (Get-Content -LiteralPath (Join-Path $repoRoot 'VERSION') -Raw -Encoding UTF8).Trim()
$expectedVersionLine = '$script:LighterVersion = ''' + $version + ''''
if (-not $source.Contains($expectedVersionLine)) {
    throw "VERSION ($version) ile Lighter.ps1 sürümü eşleşmiyor."
}

$requiredMainMarkers = @(
    'function Get-StartupApprovalPath',
    'function Get-StartupEnabled',
    'startup-disable',
    'startup-enable',
    'StartupApproved',
    'function Get-ServiceStartupState',
    'function Set-ServiceStartupState',
    'function Save-RegTree',
    'function Restore-RegTree',
    'function Get-TempFiles',
    'function Clear-TempFiles',
    'Start-Process cleanmgr.exe',
    'function Invoke-Care',
    'function Start-UserPowerShell',
    'Start-Process explorer.exe -ArgumentList',
    'list --id',
    'function Invoke-Apps',
    'Get-LighterSystemAnalysis',
    'Get-LighterNetworkDiagnostics',
    'Get-LighterDoctor',
    'Get-LighterChangeHistory',
    '/api/network',
    '/api/doctor',
    '/api/tweak-metadata',
    '/api/history'
)
foreach ($marker in $requiredMainMarkers) {
    if (-not $source.Contains($marker)) { throw "Beklenen ana özellik işareti bulunamadı: $marker" }
}

$requiredUiMarkers = @(
    'const IRR =',
    'IRR.includes(p[0])',
    'const G = [',
    "const MIN = '",
    'const STD =',
    'const VID_TITLES =',
    'VID_TITLES[VID[s.vid][0]]',
    'INFO_LABELS[s.lang]',
    "state = { lang:'en'",
    'lighter-language-default',
    "prefs.lang='en'",
    'function showRenderError(error)',
    "window.addEventListener('error'",
    'document.documentElement.lang=s.lang',
    'appGroups:',
    "v.doInstall=pkg('upgrade')",
    "install:['Yükle / Güncelle','Install / update','Установить / обновить'][li]",
    'loadNetwork',
    'loadDoctor',
    'loadHistory',
    'doctorTitle',
    'repairScanTitle',
    'doctorSummaryText',
    'doctorGuide',
    'docActionTitle',
    'historyOpen',
    'toggleHistory',
    'tweakMetadata',
    'historyTitle',
    'networkTitle'
)
foreach ($marker in $requiredUiMarkers) {
    if (-not $uiScript.Contains($marker)) { throw "Beklenen UI özellik işareti bulunamadı: $marker" }
}

if ($source.Contains('Get-LighterAppInventory') -or $source.Contains('/api/apps-state')) {
    throw 'Uygulamalar sayfası tam envanter taraması başlatmamalı.'
}
if ($uiScript -match 'appInventory|loadAppInventory|appTabInstalled|appTabUpdates|resolveAppLogoDomain') {
    throw 'Uygulamalar tek katalog üzerinden kurulmalı/güncellenmeli; envanter sekmeleri kullanılmamalı.'
}
if (-not $html.Contains('data-for="{{appGroups}}"')) { throw 'Tek uygulama kataloğu görünümü bulunamadı.' }
if ([regex]::Matches($source, '\$logoIndex\s*=\s*@\{').Count -ne 2 -or $source.Contains('Get-ChildItem $logoDir -File | Where-Object')) {
    throw 'Logo dosyaları sunucu başlarken bir kez indekslenmeli; her istek klasörü yeniden taramamalı.'
}
if (-not $html.Contains('loading="lazy"') -or -not $html.Contains('decoding="async"')) {
    throw 'Uygulama logoları lazy loading ve async decoding kullanmalı.'
}
if ($uiScript.Contains("T('Doctor") -or -not $uiScript.Contains("T('Onarım','Repair','Восстановление')") -or -not $html.Contains('{{x.explanation}}') -or -not $html.Contains('{{x.action}}') -or -not $html.Contains('docMeaningTitle') -or -not $html.Contains('docActionTitle') -or -not $html.Contains('<summary')) {
    throw 'Onarım ekranı marka adını göstermemeli; sorunun olası nedeni ve çözümü sade dille açıklanmalı.'
}

$forbiddenMarkers = @(
    'Get-ChildItem $env:TEMP -Force | Remove-Item',
    "cleanmgr.exe '/verylowdisk'",
    'X "Store arama önerileri"',
    '$storeDb =',
    '$service.StartType',
    'Microsoft.MicrosoftOfficeHub',
    ('Edge' + [char]0x2019 + 'i kaldır|Remove Edge')
)
foreach ($marker in $forbiddenMarkers) {
    if ($source.Contains($marker)) { throw "Güvenli olmayan veya desteklenmeyen kod bulundu: $marker" }
}

if ([regex]::Matches($uiScript, 'const G = \[').Count -ne 1) {
    throw 'Tweak kataloğunda tam olarak bir G dizisi bulunmalı.'
}
if ($uiScript -match "const MIN = '[^']*Geçici dosyaları sil") {
    throw 'Geçici dosya temizliği Minimal ön ayarından çıkarılmalı.'
}
if ($uiScript -match "const STD = .*?(Disk temizleme|Geçici dosyaları sil|Store arama önerileri)") {
    throw 'Disk/Temp temizliği ve kaldırılan Store tweak Standart ön ayarda bulunmamalı.'
}
if ($uiScript -notmatch "const IRR = \[[^\r\n]*'Disk temizleme'") {
    throw 'Disk Temizleme geri alınamaz işlemler uyarısında işaretlenmeli.'
}
if (-not $source.Contains('Get-AppxPackage -AllUsers -Name $n') -or
    -not $source.Contains('Get-AppxProvisionedPackage -Online')) {
    throw 'Uygulama kaldırma akışı tüm kullanıcı ve yeni profil paketlerini doğrulamalı.'
}
if (-not $source.Contains('if ($restoreWarnings)')) {
    throw 'Geri yükleme noktası uyarısı ayar uygulanmadan önce ele alınmalı.'
}

if (-not $source.Contains("'upgrade' } else { 'install' }")) {
    throw 'Eski katalogdan gelen yükseltme isteğinin kurulu olmayan paket davranışı korunmalı.'
}
if (-not $source.Contains("'uninstall'")) {
    throw 'WinGet kaldırma işlemi desteklenmeli.'
}
if (-not $source.Contains('if ($action -eq ''uninstall'')')) {
    throw 'WinGet kaldırmada kurulum argümanları kullanılmamalı.'
}

$dynamicScriptMatch = [regex]::Match(
    $source,
    '(?s)\$userScript\s*=\s*@''\r?\n(?<body>.*?)\r?\n''@'
)
if (-not $dynamicScriptMatch.Success) {
    throw 'WinGet yardımcı betiğinin tek tırnaklı here-string şablonu bulunamadı.'
}
if (-not $source.Contains('__LIGHTER_JSON_B64__')) {
    throw 'WinGet yardımcı betiğinde JSON yükü yer tutucusu bulunamadı.'
}
$samplePayload = ConvertTo-Json -InputObject @(@{ name = 'Prime95'; id = 'mersenne.prime95'; verb = 'install'; strict = $false }) -Compress
$samplePayloadB64 = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($samplePayload))
$dynamicScript = $dynamicScriptMatch.Groups['body'].Value.Replace('__LIGHTER_JSON_B64__', $samplePayloadB64)
$dynamicTokens = $null
$dynamicParseErrors = $null
[System.Management.Automation.Language.Parser]::ParseInput(
    $dynamicScript,
    [ref]$dynamicTokens,
    [ref]$dynamicParseErrors
) | Out-Null
if ($dynamicParseErrors.Count -gt 0) {
    $dynamicParseErrors | ForEach-Object { Write-Error $_.Message }
    throw 'WinGet yardımcı betiğinin dinamik PowerShell metni ayrıştırılamadı.'
}
if (-not $source.Contains('$shortcut.Arguments =')) { throw 'WinGet başlatıcısının kısayol argümanları tanımlanmalı.' }
if (-not $source.Contains('-File ')) { throw 'WinGet yardımcı betiği PowerShell -File parametresiyle açılmalı.' }
if ($source.Contains('-EncodedCommand')) { throw 'WinGet başlatıcısı -EncodedCommand kullanmamalı.' }
if (-not $source.Contains('[System.IO.File]::WriteAllText($scriptPath, $scriptText, $utf8Bom)')) {
    throw 'WinGet yardımcı betiği diske UTF-8 BOM ile yazılmalı.'
}
if (-not $source.Contains('Remove-Item -LiteralPath $PSCommandPath')) {
    throw 'WinGet yardımcı betiği çalıştıktan sonra kendini temizlemeli.'
}

$metadataPath = Join-Path $repoRoot 'Data/tweak-metadata.json'
if (-not (Test-Path -LiteralPath $metadataPath -PathType Leaf)) { throw 'Tweak metadata JSON dosyası bulunamadı.' }
$metadata = Get-Content -LiteralPath $metadataPath -Raw -Encoding UTF8 | ConvertFrom-Json
$tweakMetadataCount = @($metadata.tweaks.PSObject.Properties).Count
Write-Host ("Metadata schema: {0}; tweak records: {1}" -f $metadata.schemaVersion, $tweakMetadataCount)
if ($metadata.schemaVersion -ne 1) {
    throw 'Tweak metadata schema version is invalid.'
}
if ($tweakMetadataCount -lt 50) {
    throw "Tweak metadata record count is unexpectedly low: $tweakMetadataCount"
}
foreach ($property in $metadata.tweaks.PSObject.Properties) {
    $entry = $property.Value
    foreach ($field in @('effectArea','restartRequired','verification','description','risk')) {
        if (-not $entry.PSObject.Properties[$field]) { throw "Tweak metadata alanı eksik: $($property.Name) / $field" }
    }
}

$storageModule = Get-Content -LiteralPath (Join-Path $repoRoot 'Core/Storage.psm1') -Raw -Encoding UTF8
$doctorModule = Get-Content -LiteralPath (Join-Path $repoRoot 'Core/Diagnostics.psm1') -Raw -Encoding UTF8
$networkModule = Get-Content -LiteralPath (Join-Path $repoRoot 'Core/Network.psm1') -Raw -Encoding UTF8
$historyModule = Get-Content -LiteralPath (Join-Path $repoRoot 'Core/ChangeHistory.psm1') -Raw -Encoding UTF8
if (-not $storageModule.Contains('Get-StorageReliabilityCounter')) { throw 'Disk sağlık modülü Windows reliability sayaçlarını kullanmalı.' }
if (-not $doctorModule.Contains('Get-WinEvent') -or -not $doctorModule.Contains('Get-LighterDiskHealth') -or -not $doctorModule.Contains('Get-MpComputerStatus') -or -not $doctorModule.Contains('DriverIssues') -or -not $doctorModule.Contains('LookbackDays=7')) { throw 'Lighter Doctor olay kayıtlarını, sürücüleri, diskleri ve güvenlik durumunu yedi günlük aralıkta incelemeli.' }
if (-not $networkModule.Contains('PacketLossPercent') -or -not $networkModule.Contains('JitterMs') -or -not $networkModule.Contains('Get-DnsClientServerAddress') -or -not $networkModule.Contains('Test-LighterTcpConnection') -or -not $networkModule.Contains('ConnectivityTests') -or -not $networkModule.Contains('FirewallProfiles')) {
    throw 'Ağ modülünde ping kaybı, jitter ve DNS/bağdaştırıcı bilgileri bulunmalı.'
}
if (-not $historyModule.Contains('change-history.json')) { throw 'Değişiklik geçmişi yerel dosyaya kaydedilmeli.' }

if (-not $source.Contains('const VID_TITLES =') -and -not $uiScript.Contains('const VID_TITLES =')) {
    throw 'Video guide titles must have language-specific translations.'
}
if (-not $uiScript.Contains('VID_TITLES[VID[s.vid][0]]')) {
    throw 'The selected video title must follow the current interface language.'
}
if (-not $uiScript.Contains('INFO_LABELS[s.lang]')) {
    throw 'Video guide section headings must follow the current interface language.'
}
if (-not $uiScript.Contains("state = { lang:'en'")) { throw 'The interface must default to English.' }
if (-not $uiScript.Contains('function showRenderError(error)') -or -not $uiScript.Contains("window.addEventListener('error'")) {
    throw 'A visible startup error panel must prevent silent blank-screen failures.'
}
if (-not $uiScript.Contains('document.documentElement.lang=s.lang')) {
    throw 'The document language must follow the selected interface language.'
}

# Deterministic functional checks for modules that do not need hardware access.
Import-Module (Join-Path $repoRoot 'Core/ChangeHistory.psm1') -Force -ErrorAction Stop
$oldLocalAppData = $env:LOCALAPPDATA
$testLocalAppData = Join-Path $env:TEMP ("lighter-history-test-" + [guid]::NewGuid().ToString('N'))
try {
    $env:LOCALAPPDATA = $testLocalAppData
    Add-LighterChangeHistory -Name 'Validation test' -Action 'applied' -Reversible $true
    $testHistory = @(Get-LighterChangeHistory -Limit 5)
    if ($testHistory.Count -ne 1 -or $testHistory[0].Name -ne 'Validation test' -or $testHistory[0].Action -ne 'applied') {
        throw 'Değişiklik geçmişi dosyaya yazılıp geri okunamadı.'
    }
    Write-Host 'Functional OK: change history write/read' -ForegroundColor Green
}
finally {
    $env:LOCALAPPDATA = $oldLocalAppData
    if (Test-Path -LiteralPath $testLocalAppData) {
        Remove-Item -LiteralPath $testLocalAppData -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Import-Module (Join-Path $repoRoot 'Core/Storage.psm1') -Force -ErrorAction Stop
Import-Module (Join-Path $repoRoot 'Core/SystemAnalysis.psm1') -Force -ErrorAction Stop
Import-Module (Join-Path $repoRoot 'Core/Network.psm1') -Force -ErrorAction Stop
Import-Module (Join-Path $repoRoot 'Core/Diagnostics.psm1') -Force -ErrorAction Stop
foreach ($commandName in @('Get-LighterSystemAnalysis','Get-LighterNetworkDiagnostics','Get-LighterDoctor','Get-LighterDiskHealth')) {
    if (-not (Get-Command $commandName -ErrorAction SilentlyContinue)) {
        throw "Modül dışa aktarma işlevi bulunamadı: $commandName"
    }
}
Write-Host 'Module exports OK' -ForegroundColor Green

Write-Host "Sürüm eşleşmesi OK: $version" -ForegroundColor Green
Write-Host 'Modül, arayüz, metadata ve WinGet statik doğrulamaları tamamlandı.' -ForegroundColor Green
