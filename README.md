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

## Hızlı başlatma (PowerShell)

PowerShell'i açın, aşağıdaki komutu yapıştırın ve Enter'a basın:

```powershell
irm https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1 | iex
```

Komut, bu depodaki `install.ps1` başlatıcısını indirip çalıştırır. Başlatıcı GitHub'daki `main` dalının kaynak arşivini geçici klasöre indirir, Lighter'ı yönetici izniyle açar ve uygulama kapandıktan sonra geçici kaynak dosyalarını temizler.

> **Güvenlik:** `irm ... | iex` internetten indirilen PowerShell kodunu doğrudan çalıştırır. Komutu yalnızca bu depoya ve kaynağına güveniyorsanız kullanın. İsterseniz önce başlatıcıyı indirip inceleyebilirsiniz.

### Önce indirip inceleyerek çalıştırma

```powershell
$u = 'https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1'
$p = Join-Path $env:TEMP 'Lighter-install.ps1'
Invoke-WebRequest -Uri $u -OutFile $p
notepad $p
# İnceledikten sonra:
& $p
```

## Yerel çalıştırma

1. Depoyu ZIP olarak indirin ve tamamen bir klasöre çıkartın.
2. `Lighter.cmd` dosyasını çalıştırın.
3. UAC penceresi gelirse yalnızca Lighter'ı çalıştırmak istediğinizde onaylayın.

`Lighter.ps1` ile `logolar` klasörü aynı dizinde kalmalıdır.

## Güvenlik notları

- Lighter yönetici izni gerektiren işlemleri çalıştırabilir. Her işlem açıklamasını okuyun.
- Test/benchmark uygulamaları yoğun CPU/GPU yükü oluşturabilir. Üretici limitlerini dikkate alın ve sıcaklık/hata durumlarında testi durdurun.
- Harici uygulamalar kendi resmî indirme kaynaklarından edinilmelidir.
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
