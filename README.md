# Lighter

<div align="center">
  <img src="screenshots/banner.png" alt="Lighter" width="100%">
  <p><em>Windows 11 için küçük ama işlevli bir yardımcı araç.</em></p>
  <p>
    <a href="#neler-var">Neler var?</a> ·
    <a href="#ekrandan-görünümler">Ekran görüntüleri</a> ·
    <a href="#kurulum">Kurulum</a>
  </p>
</div>

Lighter; Windows 11 ayarlarını düzenlemek, donanımını tanımak ve günlük bakım işlerini tek bir yerde toplamak için geliştirdiğim PowerShell tabanlı bir araç. Amacı, farklı yardımcı programlar arasında dolaşmadan ihtiyaç duyulan temel araçlara ve bilgilere kolayca ulaşabilmek.

> **Not:** Lighter hâlâ geliştirme aşamasında. Her sistem yapılandırması farklı olabilir; bir ayarı değiştirmeden önce açıklamasını okumak ve önemli verileri yedeklemek iyi bir fikirdir.

## Ekrandan görünümler

Arayüzün farklı bölümlerinden birkaç görüntü:

<div align="center">
  <img src="screenshots/analiz.png" alt="Sistem analizi" width="88%">
  <p><sub>Sistem analizi</sub></p>
</div>

<table>
  <tr>
    <td width="50%" align="center">
      <img src="screenshots/tweak.png" alt="Windows optimizasyon ayarları" width="100%">
      <sub>Optimizasyon</sub>
    </td>
    <td width="50%" align="center">
      <img src="screenshots/benchmark.png" alt="Benchmark bölümü" width="100%">
      <sub>Benchmark</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="screenshots/bakım.png" alt="Bakım araçları" width="100%">
      <sub>Bakım</sub>
    </td>
    <td width="50%" align="center">
      <img src="screenshots/uygulamalar.png" alt="Uygulama kataloğu" width="100%">
      <sub>Uygulamalar</sub>
    </td>
  </tr>
</table>

<div align="center">
  <img src="screenshots/rehberler.jpg" alt="Yardım ve rehberler" width="82%">
  <p><sub>Rehberler</sub></p>
</div>

## Neler var?

- **Optimizasyon:** Windows ayarlarını ve çeşitli tweak seçeneklerini tek yerden yönetme.
- **Sistem analizi:** Donanım ve sistem bilgilerine hızlıca göz atma.
- **Benchmark:** CPU, GPU, RAM ve SSD testleri için rehberler ve sonuç alanları. FurMark ve 3DMark Demo gibi harici araçlara yönlendirme.
- **Bakım:** Windows bakım işlemlerine ve başlangıç uygulamalarına erişim.
- **Uygulamalar ve rehberler:** Yararlı uygulamaları, video ve yazılı anlatımları bir arada bulma.

Arayüz Türkçe, İngilizce ve Rusça dillerini; açık ve koyu görünümü destekler. Yapılan bazı değişiklikler için yerel kayıt ve geri alma bilgileri de tutulur.

## Kurulum

**Gerekenler:** Windows 11, Windows PowerShell 5.1 ve uygulama penceresi için Microsoft Edge. Bazı işlemler yönetici izni ister; uygulama indirme ve çevrimiçi içerikler için internet bağlantısı gerekir.

PowerShell'i açıp şu komutu çalıştır:

```powershell
irm https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1 | iex
```

Komut, GitHub'daki başlatıcıyı indirip çalıştırır. Başlatıcı kaynak dosyalarını geçici klasöre alır, Lighter'ı yönetici izniyle açar ve uygulama kapandığında geçici dosyaları temizler.

### Önce incelemek istersen

İnternetten indirilen bir PowerShell betiğini doğrudan çalıştırmak yerine önce dosyayı indirip Not Defteri'nde inceleyebilirsin:

```powershell
$url = 'https://raw.githubusercontent.com/alpsddd/Lighter/main/install.ps1'
$file = Join-Path $env:TEMP 'Lighter-install.ps1'

Invoke-WebRequest -Uri $url -OutFile $file
notepad $file

# İnceledikten sonra çalıştır:
& $file
```

### Kaynak koddan çalıştırma

Depoyu ZIP olarak indirip tamamen çıkart. Ardından `Lighter.cmd` dosyasını çalıştır. `Lighter.ps1` ile `logolar` klasörünün aynı dizinde kalması gerekir.

## Küçük bir güvenlik hatırlatması

Lighter bazı sistem ayarlarını değiştirebilir ve yönetici izni gerektiren işlemler sunar. Ne yaptığını bilmediğin bir ayarı etkinleştirme; özellikle bakım ve benchmark işlemlerinde açıklamaları oku. Yoğun testler sırasında sıcaklıkları takip et ve sorun fark edersen testi durdur. İlk kullanım öncesinde geri yükleme noktası veya uygun bir yedek oluşturmanı öneririm.

## Katkı ve geri bildirim

Bir hata ile karşılaşırsan Windows sürümünü, hata mesajını ve sorunu tekrar oluşturma adımlarını paylaşman yeterli. Kullanıcı adı, seri numarası veya kişisel dosya yolları gibi bilgileri göndermeden önce gizlemeyi unutma.

---

<div align="center">
  <sub>Lighter · Windows 11 için geliştiriliyor.</sub>
</div>
