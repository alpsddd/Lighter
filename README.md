<div align="center">
  <img src="screenshots/banner.png" alt="Lighter" width="100%">
  <p><strong>Windows 11'i tanımak, düzenlemek ve kontrol etmek için tek bir yer.</strong></p>
  <p>
    Lighter; sistem analizi, kişiselleştirilebilir Windows ayarları, bakım araçları ve donanım test rehberlerini sade bir arayüzde bir araya getirir.
  </p>
  <p>
    <a href="#lighterin-yaklasimi">Yaklaşım</a> ·
    <a href="#neler-sunuyor">Özellikler</a> ·
    <a href="#ekrandan-gorunumler">Ekran görüntüleri</a> ·
    <a href="#kurulum">Kurulum</a> ·
    <a href="#surum-ve-testler">Sürüm ve testler</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Sürüm-1.1.0--dev.1-64748b?style=flat-square" alt="Sürüm 1.1.0-dev.1">
    <img src="https://img.shields.io/badge/Windows-11-0078D4?style=flat-square&logo=windows11&logoColor=white" alt="Windows 11">
    <img src="https://img.shields.io/badge/PowerShell-5.1-5391FE?style=flat-square&logo=powershell&logoColor=white" alt="PowerShell 5.1">
    <img src="https://img.shields.io/badge/Arayüz-TR%20%7C%20EN%20%7C%20RU-64748b?style=flat-square" alt="Türkçe, İngilizce ve Rusça">
    <img src="https://img.shields.io/badge/Durum-Geliştiriliyor-f59e0b?style=flat-square" alt="Geliştirme aşamasında">
  </p>
</div>

---

## Kurulum

**Lighter'ı hemen dene.** Windows PowerShell'i aç ve şu komutu çalıştır:

```powershell
irm https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1 | iex
```

<sub>Windows 11 · PowerShell 5.1 · Microsoft Edge önerilir</sub>

Komut, Lighter'ın başlatıcısını GitHub'dan indirir. Başlatıcı uygulama dosyalarını geçici bir klasörde hazırlar, Lighter'ı yönetici izniyle açar ve uygulama kapandığında bu geçici dosyaları temizler.

> **Güvenlik notu:** Bu komut internetten bir PowerShell betiği indirip çalıştırır. Çalıştırmadan önce kaynak kodu incelemek istersen aşağıdaki bölümü açabilirsin.

<details>
  <summary>Önce kurulum dosyasını incele</summary>

  ```powershell
  $url = 'https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1'
  $file = Join-Path $env:TEMP 'Lighter-install.ps1'

  Invoke-WebRequest -Uri $url -OutFile $file
  notepad $file

  # İnceledikten sonra çalıştır:
  & $file
  ```
</details>

<details>
  <summary>ZIP ile elle çalıştır</summary>

  Depoyu ZIP olarak indirip bir klasöre tamamen çıkart. Ardından `Lighter.cmd` dosyasını çalıştır. `Lighter.ps1` ile `logolar` klasörü aynı dizinde kalmalıdır.
</details>

## Lighter'ın yaklaşımı

Bir bilgisayarı optimize etmek, önüne onlarca ayar koyup hepsini tek tuşla değiştirmekten ibaret değil. Her sistemin donanımı, kullanım şekli ve ihtiyaçları farklı. Lighter'ı geliştirirken önem verdiğim şey de bu: **ne yaptığını anlayabildiğin, kontrolün sende kaldığı bir araç hazırlamak.**

Lighter, herkese aynı "mucize FPS" ayarlarını uygulamayı hedeflemiyor. Bunun yerine Windows ayarlarını açıklamalarıyla sunuyor; ihtiyacın olanları kendin seçebiliyor, daha temkinli veya daha kapsamlı ön ayarlarla başlayabiliyorsun. Geri alınması desteklenen değişikliklerde önceki değerler kaydediliyor. Uygulama sırasında geri yükleme noktası oluşturma seçeneği de bulunuyor.

Kısacası amaç, bilgisayarı ne pahasına olursa olsun değiştirmek değil; sistemini tanımana ve neyi değiştirdiğini bilerek karar vermene yardımcı olmak.

## Neler sunuyor?

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>01 · Sistem analizi</h3>
      <p>İşlemci, ekran kartı, bellek, anakart, BIOS, diskler ve ağ bağlantıları hakkında bilgileri tek ekranda gör. Secure Boot, TPM, sürücü sorunları ve gerekli çalışma bileşenlerini de kontrol et.</p>
    </td>
    <td width="50%" valign="top">
      <h3>02 · Windows ayarları</h3>
      <p>Gizlilik, görünüm, oyun, güç ve ağ gibi başlıklardaki seçenekleri tek tek incele. Minimal, Standart ve Gelişmiş ön ayarlarını başlangıç noktası olarak kullan; istemediğin ayarları seçme.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>03 · Bakım araçları</h3>
      <p>Geçici dosyaları, Windows Update indirme önbelleğini ve DNS önbelleğini yönet. Disk ve sistem dosyası kontrollerine ulaş; temizlik sonrasında kazanılan alanı takip et.</p>
    </td>
    <td width="50%" valign="top">
      <h3>04 · Benchmark rehberleri</h3>
      <p>CPU, GPU, RAM ve SSD testleri için araçları, adımları ve sonuç alanlarını bir arada bul. Girilen sonuçları yaklaşık referanslarla değerlendir; farklı test koşullarının skorları etkileyebileceğini unutma.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>05 · Uygulama kataloğu</h3>
      <p>Oyun, donanım, dosya ve günlük kullanım araçlarını kategoriler halinde keşfet. Desteklenen uygulamaları WinGet üzerinden kur veya güncelle; diğerleri için indirme sayfasına yönlendiril.</p>
    </td>
    <td width="50%" valign="top">
      <h3>06 · Başlangıç ve rehberler</h3>
      <p>Windows ile açılan uygulamaları ve başlangıç etkisini incele. Desteklenen başlangıç kayıtlarını etkinleştir veya devre dışı bırak; çalışan işlemleri durdurma ve EcoQoS seçeneklerini de kullan. Yazılı ve videolu anlatımlarla ayarları öğren.</p>
    </td>
  </tr>
</table>

### Lighter'ı farklı kılan birkaç ayrıntı

- **Önce bilgi, sonra değişiklik:** Sistem analizi salt okunur çalışır; bilgisayarında ayar değiştirmez.
- **Tahmin yerine Windows verisi:** Başlangıç etkisi, mümkün olduğunda Windows'un kendi başlangıç ölçümlerinden alınır. Veri yoksa uydurma bir etki değeri gösterilmez.
- **Geri alma düşünülerek tasarlandı:** Geri alınabilen kayıt defteri ve servis değişikliklerinde önceki durum saklanır. Geri alınamayan işlemler ayrıca işaretlenir ve onay ister.
- **Benchmark konusunda dürüst yaklaşım:** Lighter test yükünü kendi başına çalıştırmaz. Test araçlarını ve ölçüm adımlarını düzenler; sonuçları aynı koşullarda karşılaştırmana yardımcı olur.
- **Yerel kayıtlar:** Değişiklik ve hata kayıtları bilgisayardaki Lighter klasöründe tutulur.

## Ekrandan görünümler

Arayüzün birkaç bölümüne göz at:

<div align="center">
  <img src="screenshots/analiz.png" alt="Lighter sistem analizi ekranı" width="92%">
  <p><sub>Sistemin hakkında hızlı ve ayrıntılı bir görünüm.</sub></p>
</div>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/tweak.png" alt="Windows ayarları ve optimizasyon" width="100%">
      <p><sub><strong>Windows ayarları</strong></sub></p>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/benchmark.png" alt="Benchmark bölümü" width="100%">
      <p><sub><strong>Benchmark</strong></sub></p>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/bakım.png" alt="Bakım araçları" width="100%">
      <p><sub><strong>Bakım</strong></sub></p>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="screenshots/uygulamalar.png" alt="Uygulama kataloğu" width="100%">
      <p><sub><strong>Uygulamalar</strong></sub></p>
    </td>
  </tr>
</table>

<div align="center">
  <img src="screenshots/rehberler.jpg" alt="Lighter rehberler bölümü" width="86%">
  <p><sub><strong>Rehberler</strong> · Ayarları öğrenmek ve daha bilinçli kullanmak için.</sub></p>
</div>

## Sürüm ve testler

Geliştirme sürümünü `VERSION` dosyasında takip ediyorum. Yapılan değişikliklerin geçmişi [CHANGELOG.md](CHANGELOG.md) dosyasında tutuluyor. Bir sürüm etiketi (ör. `v1.1.0`) gönderildiğinde GitHub Actions otomatik olarak bir Release oluşturur; adımlar [RELEASE.md](RELEASE.md) dosyasında.

Her push ve pull request için Windows üzerinde PowerShell sözdizimi, arayüzdeki gömülü JavaScript kodu ve kritik güvenlik regresyonlarını kontrol eden bir doğrulama iş akışı bulunur. İş akışı ilgili dalın kaynak arşivini indirerek testleri çalıştırır. Bu kontroller gerçek Windows 11 ortamında uçtan uca testin yerini tutmaz.

## Bilmen gerekenler

Lighter hâlâ geliştirme aşamasında; farklı Windows sürümlerinde ve donanımlarda test edilmesi gerekiyor. Bazı ayarlar belirli Windows özelliklerini devre dışı bırakabilir veya kullanım alışkanlığını etkileyebilir. Açıklamasını okumadan ayar uygulama. Uygulama paketi kaldırma seçenekleri mevcut kullanıcı profillerini ve yeni kullanıcılar için ayrılan paketleri etkileyebilir; onay penceresini dikkatle incele.

Geri Dönüşüm Kutusu'nu boşaltmak gibi bazı bakım işlemleri kalıcıdır. Benchmark ve stres testleri donanıma yoğun yük bindirebilir; sıcaklıkları takip et ve sorun fark edersen testi durdur. İlk değişikliklerden önce geri yükleme noktası veya uygun bir yedek oluşturmanı öneririm.

## Katkı ve geri bildirim

Lighter üzerinde çalışmaya devam ediyorum; önerilere ve hata bildirimlerine açığım. Bir sorunla karşılaşırsan Windows sürümünü, gördüğün hata mesajını ve sorunu nasıl tekrarlayabildiğini paylaşman yeterli.

Paylaşmadan önce kullanıcı adı, cihaz seri numarası ve kişisel dosya yolları gibi özel bilgileri temizlemeyi unutma. Üçüncü taraf marka varlıkları için [ASSET-LICENSING.md](ASSET-LICENSING.md) dosyasına göz atabilirsin.

## Lisans

Lighter'ın kaynak kodu [MIT License](LICENSE) ile yayımlanır. Kullanabilir, değiştirebilir ve dağıtabilirsin; lisans ve telif hakkı bildirimini koruman yeterli. Yazılım herhangi bir garanti olmadan sunulur.

`logolar/` klasöründeki üçüncü taraf marka ve uygulama görselleri bu lisansın otomatik olarak kapsamına girmez. Ayrıntılar için [ASSET-LICENSING.md](ASSET-LICENSING.md) dosyasına bak.

---

<div align="center">
  <p><strong>Lighter</strong></p>
  <sub>Windows 11 için geliştirilen bağımsız bir yardımcı araç.</sub>
</div>
