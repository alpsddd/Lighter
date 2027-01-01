# Lighter

**Windows 11 için Türkçe optimizasyon, donanım analizi ve yardımcı araç merkezi.**

Lighter; Windows ayarlarını yönetmek, donanım/benchmark sonuçlarını incelemek, bakım işlemlerini çalıştırmak ve yararlı uygulamalara ulaşmak için geliştirilen PowerShell tabanlı bir araçtır.

> **Durum:** Geliştirme aşamasında. Farklı Windows 11 sürümlerinde ve donanımlarda test edilmelidir. Sistem ayarlarını değiştirmeden önce ne yaptığını okuyun ve önemli verilerinizi yedekleyin.

## Özellikler

- Windows optimizasyon ayarları (tweak'ler)
- Sistem ve donanım bilgileri
- CPU, GPU, RAM ve SSD benchmark rehberleri/sonuç girişi
- FurMark ve 3DMark Demo gibi harici test araçlarına yönlendirme
- Windows bakım işlemleri
- Başlangıç uygulamalarını görüntüleme ve yönetme
- Önerilen uygulamalar kataloğu
- Video ve yazılı rehberler
- Türkçe, İngilizce ve Rusça arayüz
- Açık/koyu görünüm
- Değişiklik geçmişi ve geri alma için yerel kayıtlar

## Gereksinimler

- Windows 11
- Windows PowerShell 5.1
- Microsoft Edge (uygulama penceresi görünümü için önerilir)
- Yönetici izni gerektiren işlemler için UAC onayı
- Uygulama indirme ve bazı içerikler için internet bağlantısı

## Yerel çalıştırma

1. Depoyu ZIP olarak indirin ve tamamen bir klasöre çıkartın.
2. `Lighter.cmd` dosyasını çalıştırın.
3. UAC penceresi gelirse yalnızca Lighter'ı çalıştırmak istediğinizde onaylayın.

`Lighter.ps1` ile `logolar` klasörü aynı dizinde kalmalıdır.

## PowerShell üzerinden çalıştırma

Aşağıdaki komut, `install.ps1` başlatıcısını GitHub'dan indirip çalıştırır. Önce `install.ps1` içindeki `$Owner` değerini GitHub kullanıcı adınızla güncelleyin.

```powershell
irm https://raw.githubusercontent.com/GITHUB_KULLANICI_ADI/Lighter/main/install.ps1 | iex
```

Başlatıcı, deponun `main` dalındaki kaynak ZIP'ini geçici klasöre indirir; Lighter'ı yönetici izniyle açar ve uygulama kapandıktan sonra indirdiği geçici kaynak klasörünü temizler. Kullanıcı ayarları/işlem kayıtları Lighter'ın kendi yerel veri konumunda kalabilir.

### Daha güvenli, önce inceleyerek çalıştırma

`irm ... | iex` uzaktaki kodu doğrudan çalıştırır. Komutu yalnızca kendi kontrol ettiğiniz ve güvendiğiniz depoda kullanın. Önce başlatıcıyı dosyaya indirip incelemek için:

```powershell
$u = 'https://raw.githubusercontent.com/GITHUB_KULLANICI_ADI/Lighter/main/install.ps1'
$p = Join-Path $env:TEMP 'Lighter-install.ps1'
Invoke-WebRequest -Uri $u -OutFile $p
notepad $p
# İnceledikten sonra çalıştırın:
& $p
```

## Güvenlik notları

- Lighter yönetici izni gerektiren işlemleri çalıştırabilir. Her işlem açıklamasını okuyun.
- Test/benchmark uygulamaları yoğun CPU/GPU yükü oluşturabilir. Üretici limitlerini dikkate alın ve sıcaklık/hata durumlarında testi durdurun.
- Harici uygulamalar kendi resmî indirme kaynaklarından edinilmelidir.
- `irm ... | iex` komutu uzaktaki PowerShell kodunu doğrudan çalıştırır. Kaynağı kontrol etmeden çalıştırmayın.
- Gerçek sistemde kullanmadan önce sanal makinede veya geri yükleme noktası/uygun yedek aldıktan sonra test edin.

## Proje yapısı

```text
Lighter/
├── Lighter.ps1
├── Lighter.cmd
├── install.ps1
├── logolar/
├── DUZELTMELER.md
└── GPU_BENCHMARK_NOTES.md
```

## Lisans ve marka varlıkları

Bu depoya yazılım lisansı eklemeden önce projenin kullanım/dağıtım koşullarını belirleyin. `logolar/` içindeki üçüncü taraf ürün logoları ve markalar kendi sahiplerine aittir; bunların kullanım koşullarını ayrıca kontrol edin. Bir logonun depoda bulunması, o logonun sınırsız kullanım izni olduğu anlamına gelmez.

## Katkı ve hata bildirimi

Hata bildirirken Windows sürümünü, PowerShell sürümünü, hata mesajını ve mümkünse tekrar oluşturma adımlarını paylaşın. Kişisel bilgileri, kullanıcı adlarını, cihaz seri numaralarını ve özel dosya yollarını paylaşmadan önce temizleyin.
