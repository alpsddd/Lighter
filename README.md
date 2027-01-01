# Lighter

<div align="center">
  <img src="screenshots/afiş.png" width="100%" alt="Lighter">
  <p><strong>Windows 11 için optimizasyon, donanım analizi ve yardımcı araç merkezi.</strong></p>
  <p>Windows deneyimini yönetmek, sistemini tanımak ve bakım işlemlerini tek bir yerden gerçekleştirmek için PowerShell tabanlı yardımcı araç.</p>
</div>

> **Durum:** Geliştirme aşamasında. Farklı Windows 11 sürümlerinde ve donanımlarda test edilmelidir. Sistem ayarlarını değiştirmeden önce yapılan işlemleri okuyun ve önemli verilerinizi yedekleyin.

## Ekran Görüntüleri

<div align="center">
  <h3>Genel Bakış</h3>
  <img src="screenshots/analiz.png" width="90%" alt="Lighter sistem analizi">
</div>

<table>
  <tr>
    <td width="50%" align="center">
      <strong>Optimizasyon</strong><br>
      <img src="screenshots/tweak.png" width="100%" alt="Lighter optimizasyon ekranı">
    </td>
    <td width="50%" align="center">
      <strong>Benchmark</strong><br>
      <img src="screenshots/benchmark.png" width="100%" alt="Lighter benchmark ekranı">
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <strong>Bakım</strong><br>
      <img src="screenshots/bakım.png" width="100%" alt="Lighter bakım ekranı">
    </td>
    <td width="50%" align="center">
      <strong>Uygulamalar</strong><br>
      <img src="screenshots/uygulamalar.png" width="100%" alt="Lighter uygulamalar ekranı">
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center">
      <strong>Rehberler</strong><br>
      <img src="screenshots/rehberler.jpg" width="80%" alt="Lighter rehberler ekranı">
    </td>
  </tr>
</table>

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
├── assets/
│   └── lighter-logo.svg
├── screenshots/
│   ├── afiş.png
│   ├── analiz.png
│   ├── benchmark.png
│   ├── bakım.png
│   ├── rehberler.jpg
│   ├── tweak.png
│   └── uygulamalar.png
├── logolar/
├── DUZELTMELER.md
└── GPU_BENCHMARK_NOTES.md
```

## Lisans ve marka varlıkları

Bu depoya yazılım lisansı eklemeden önce projenin kullanım/dağıtım koşullarını belirleyin. `logolar/` içindeki üçüncü taraf ürün logoları ve markalar kendi sahiplerine aittir; bunların kullanım koşullarını ayrıca kontrol edin. Bir logonun depoda bulunması, o logonun sınırsız kullanım izni olduğu anlamına gelmez.

## Katkı ve hata bildirimi

Hata bildirirken Windows sürümünü, PowerShell sürümünü, hata mesajını ve mümkünse tekrar oluşturma adımlarını paylaşın. Kişisel bilgileri, kullanıcı adlarını, cihaz seri numaralarını ve özel dosya yollarını paylaşmadan önce temizleyin.
