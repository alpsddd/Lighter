# Lighter GitHub başlatıcısı
# Bu dosya, GitHub'daki Lighter kaynak arşivini geçici klasöre indirir,
# Lighter.ps1'i yönetici izniyle çalıştırır ve uygulama kapandığında geçici dosyaları siler.

$ErrorActionPreference = 'Stop'

# GitHub deposunu oluşturduktan sonra yalnızca OWNER değerini kendi GitHub kullanıcı adınla değiştir.
$Owner  = 'GITHUB_KULLANICI_ADI'
$Repo   = 'Lighter'
$Branch = 'main'

if ([string]::IsNullOrWhiteSpace($Owner) -or $Owner -eq 'GITHUB_KULLANICI_ADI') {
    throw "install.ps1 içindeki `$Owner değerini GitHub kullanıcı adınla değiştir."
}

if ($env:OS -ne 'Windows_NT') {
    throw 'Lighter yalnızca Windows üzerinde çalışır.'
}

$tempRoot = Join-Path $env:TEMP ("Lighter-Launch-" + [guid]::NewGuid().ToString('N'))
$zipPath = Join-Path $tempRoot 'source.zip'
$extractPath = Join-Path $tempRoot 'source'

try {
    New-Item -Path $tempRoot -ItemType Directory -Force | Out-Null
    New-Item -Path $extractPath -ItemType Directory -Force | Out-Null

    # Windows PowerShell 5.1 ile GitHub HTTPS bağlantısı için TLS 1.2.
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    } catch { }

    $archiveUrl = "https://codeload.github.com/$Owner/$Repo/zip/refs/heads/$Branch"
    Write-Host 'Lighter kaynak dosyalari GitHub uzerinden indiriliyor...' -ForegroundColor Cyan
    Invoke-WebRequest -Uri $archiveUrl -OutFile $zipPath -UseBasicParsing

    if (-not (Test-Path $zipPath) -or (Get-Item $zipPath).Length -lt 100KB) {
        throw 'GitHub arsivi indirilemedi veya beklenenden kucuk. Depo adresini ve erisimi kontrol et.'
    }

    Write-Host 'Dosyalar hazirlaniyor...' -ForegroundColor Cyan
    Expand-Archive -LiteralPath $zipPath -DestinationPath $extractPath -Force

    $mainScript = Get-ChildItem -Path $extractPath -Filter 'Lighter.ps1' -File -Recurse |
        Where-Object { Test-Path (Join-Path $_.Directory.FullName 'logolar') } |
        Select-Object -First 1

    if (-not $mainScript) {
        throw 'Arsivde Lighter.ps1 veya logolar klasoru bulunamadi. GitHub depo yapisini kontrol et.'
    }

    $psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path $psExe)) {
        throw 'Windows PowerShell 5.1 bulunamadi.'
    }

    Write-Host 'Lighter baslatiliyor. UAC penceresinde yonetici iznini onayla.' -ForegroundColor Green
    $arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -yukseltildi' -f $mainScript.FullName

    # Lighter kendi oturumu boyunca gecici kaynak klasorune ihtiyac duyar.
    # -Wait sayesinde uygulama kapandiktan sonra finally blogu gecici dosyalari temizler.
    $process = Start-Process -FilePath $psExe -ArgumentList $arguments -Verb RunAs -PassThru -Wait
    Write-Host 'Lighter kapandi.' -ForegroundColor Green
}
catch {
    Write-Host "Lighter baslatilamadi: $($_.Exception.Message)" -ForegroundColor Red
    if ($_.Exception.Message -match 'canceled|cancelled|iptal') {
        Write-Host 'Yonetici izni verilmedigi icin islem durduruldu.' -ForegroundColor Yellow
    }
    throw
}
finally {
    if (Test-Path $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
