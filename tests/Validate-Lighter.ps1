$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceFiles = @('Lighter.ps1', 'install.ps1')

foreach ($relativePath in $sourceFiles) {
    $path = Join-Path $repoRoot $relativePath
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Gerekli dosya bulunamadı: $relativePath"
    }

    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile(
        $path,
        [ref]$tokens,
        [ref]$parseErrors
    ) | Out-Null

    if ($parseErrors.Count -gt 0) {
        $parseErrors | ForEach-Object { Write-Error $_.Message }
        throw "PowerShell sözdizimi hatası: $relativePath"
    }
    Write-Host "PowerShell OK: $relativePath" -ForegroundColor Green
}

$mainPath = Join-Path $repoRoot 'Lighter.ps1'
$source = Get-Content -LiteralPath $mainPath -Raw -Encoding UTF8
$scriptBlocks = [regex]::Matches($source, '(?is)<script>(.*?)</script>')
if ($scriptBlocks.Count -ne 1) {
    throw "Lighter.ps1 içinde tek bir JavaScript script bloğu bekleniyordu; bulunan: $($scriptBlocks.Count)"
}

$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) {
    throw 'Node.js bulunamadı; gömülü JavaScript kontrolü çalıştırılamadı.'
}

$jsPath = Join-Path $env:TEMP ("lighter-ui-" + [guid]::NewGuid().ToString('N') + '.js')
try {
    $utf8NoBom = New-Object -TypeName System.Text.UTF8Encoding -ArgumentList $false
    [System.IO.File]::WriteAllText($jsPath, $scriptBlocks[0].Groups[1].Value, $utf8NoBom)
    & $node.Source --check $jsPath
    if ($LASTEXITCODE -ne 0) {
        throw 'Gömülü JavaScript sözdizimi kontrolü başarısız.'
    }
    Write-Host 'JavaScript OK: Lighter.ps1 içindeki arayüz kodu' -ForegroundColor Green
}
finally {
    Remove-Item -LiteralPath $jsPath -Force -ErrorAction SilentlyContinue
}

$version = (Get-Content -LiteralPath (Join-Path $repoRoot 'VERSION') -Raw -Encoding UTF8).Trim()
$expectedVersionLine = '$script:LighterVersion = ''' + $version + ''''
if (-not $source.Contains($expectedVersionLine)) {
    throw "VERSION ($version) ile Lighter.ps1 sürümü eşleşmiyor."
}

$requiredMarkers = @(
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
    'const IRR =',
    'IRR.includes(p[0])',
    'function Invoke-Care'
)
foreach ($marker in $requiredMarkers) {
    if (-not $source.Contains($marker)) {
        throw "Beklenen özellik işareti bulunamadı: $marker"
    }
}

$forbiddenMarkers = @(
    'Get-ChildItem $env:TEMP -Force | Remove-Item',
    "cleanmgr.exe '/verylowdisk'",
    'X "Store arama önerileri"',
    '$storeDb =',
    '$service.StartType',
    'Microsoft.MicrosoftOfficeHub',
    'Edge’i kaldır|Remove Edge'
)
foreach ($marker in $forbiddenMarkers) {
    if ($source.Contains($marker)) {
        throw "Güvenli olmayan veya desteklenmeyen kod bulundu: $marker"
    }
}

if ([regex]::Matches($source, 'const G = \[').Count -ne 1) {
    throw 'Tweak kataloğunda tam olarak bir G dizisi bulunmalı.'
}
if ($source -match "const MIN = '[^']*Geçici dosyaları sil") {
    throw 'Geçici dosya temizliği Minimal ön ayarından çıkarılmalı.'
}
if ($source -match "const STD = .*?(Disk temizleme|Geçici dosyaları sil|Store arama önerileri)") {
    throw "Disk/Temp temizliği ve kaldırılan Store tweak'i Standart ön ayarda bulunmamalı."
}
if ($source -notmatch "const IRR = \[[^\r\n]*'Disk temizleme'") {
    throw 'Disk Temizleme geri alınamaz işlemler uyarısında işaretlenmeli.'
}
if (-not $source.Contains('Get-AppxPackage -AllUsers -Name $n') -or
    -not $source.Contains("Get-AppxProvisionedPackage -Online")) {
    throw 'Uygulama kaldırma akışı tüm kullanıcı ve yeni profil paketlerini doğrulamalı.'
}
if (-not $source.Contains('if ($restoreWarnings)')) {
    throw 'Geri yükleme noktası uyarısı ayar uygulanmadan önce ele alınmalı.'
}


if (-not $source.Contains('function Start-UserPowerShell')) {
    throw 'WinGet işlemleri normal kullanıcı oturumunda başlatılmalı.'
}
if (-not $source.Contains('Start-Process explorer.exe -ArgumentList')) {
    throw 'WinGet için Explorer üzerinden normal kullanıcı kısayolu açılmalı.'
}
if (-not $source.Contains('list --id')) {
    throw 'Uygulama kurulu durumu WinGet listesiyle denetlenmeli.'
}
if (-not $source.Contains("'upgrade' } else { 'install' }")) {
    throw 'Güncelleme seçeneği kurulu olmayan uygulamaları yüklemeye yönlendirmeli.'
}
if (-not $source.Contains('elseif ($n -eq ''.NET Framework 3.5'')')) {
    throw '.NET Framework 3.5 kurulumu yönetici yetkisiyle çalışmalı.'
}


$dynamicScriptMatch = [regex]::Match(
    $source,
    '(?s)\$userScript\s*=\s*@''\r?\n(?<body>.*?)\r?\n''@'
)
if (-not $dynamicScriptMatch.Success) {
    throw 'WinGet yardımcı betiğinin tek tırnaklı here-string şablonu bulunamadı.'
}
if (-not $source.Contains("__LIGHTER_JSON_B64__")) {
    throw 'WinGet yardımcı betiğinde JSON yükü yer tutucusu bulunamadı.'
}
$samplePayload = ConvertTo-Json -InputObject @(@{ name = 'Prime95'; id = 'mersenne.prime95'; verb = 'install' }) -Compress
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

if (-not $source.Contains('$shortcut.Arguments =')) {
    throw 'WinGet başlatıcısının kısayol argümanları tanımlanmalı.'
}
if (-not $source.Contains('-File ')) {
    throw 'WinGet yardımcı betiği PowerShell -File parametresiyle açılmalı.'
}
if ($source.Contains('-EncodedCommand')) {
    throw 'WinGet başlatıcısı -EncodedCommand kullanmamalı.'
}
if (-not $source.Contains('[System.IO.File]::WriteAllText($scriptPath, $scriptText, $utf8Bom)')) {
    throw 'WinGet yardımcı betiği diske UTF-8 BOM ile yazılmalı.'
}
if (-not $source.Contains('Remove-Item -LiteralPath $PSCommandPath')) {
    throw 'WinGet yardımcı betiği çalıştıktan sonra kendini temizlemeli.'
}

Write-Host 'PowerShell OK: Dinamik WinGet yardımcı betiği' -ForegroundColor Green


if (-not $source.Contains('const VID_TITLES =')) {
    throw 'Video guide titles must have language-specific translations.'
}
if (-not $source.Contains('VID_TITLES[VID[s.vid][0]]')) {
    throw 'The selected video title must follow the current interface language.'
}
if (-not $source.Contains('INFO_LABELS[s.lang]')) {
    throw 'Video guide section headings must follow the current interface language.'
}


if (-not $source.Contains("state = { lang:'en'")) {
    throw 'The interface must default to English.'
}
if (-not $source.Contains("lighter-language-default") -or -not $source.Contains("prefs.lang='en'")) {
    throw 'Existing installations must migrate to English once while keeping later language choices.'
}
if (-not $source.Contains('function showRenderError(error)') -or -not $source.Contains("window.addEventListener('error'")) {
    throw 'A visible startup error panel must prevent silent blank-screen failures.'
}
if (-not $source.Contains('document.documentElement.lang=s.lang')) {
    throw 'The document language must follow the selected interface language.'
}

Write-Host "Sürüm eşleşmesi OK: $version" -ForegroundColor Green
Write-Host 'Tüm statik doğrulamalar tamamlandı.' -ForegroundColor Green
