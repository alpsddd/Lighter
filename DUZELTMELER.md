# Lighter — Düzenlenmiş sürüm

Bu paket, kullanıcının gönderdiği Lighter(2).7z arşivindeki proje üzerine yapılan düzeltmeleri içerir.

## Yapılan düzenlemeler

- EcoQoS artık işlem önceliğini `Idle` seviyesine zorlamıyor; güç tasarrufu ipucu ile işlem önceliği birbirinden ayrıldı.
- Başlangıç uygulamalarında durdurma işlemi ile başlangıç kaydını devre dışı bırakmanın farklı olduğu arayüz metninde açıklandı.
- Başlangıç etki özeti artık RAM miktarı yerine Windows'un sağladığı başlangıç etki sınıflandırmasını kullanıyor; ölçüm yoksa bunu açıkça belirtiyor.
- Servis tweak'lerinde önceki başlangıç türü ve çalışıyor/durmuş durumu birlikte kaydedilip geri yükleniyor.
- Windows Update indirme önbelleği temizlenirken `wuauserv` servisinin önceki çalışma durumu korunuyor.
- Geri Dönüşüm Kutusu boşaltma önizlemesinde kalıcı silme uyarısı belirginleştirildi.
- Visual C++ x86/x64 ve .NET Desktop Runtime tespiti geliştirildi; durum kartının adı ve açıklaması buna göre güncellendi.
- Benchmark sayı alanları Türkçe/İngilizce ondalık ve binlik ayırıcılarını daha doğru ayrıştırıyor (ör. `23.500` → `23500`, `83,5` → `83.5`).
- CPU/GPU sıcaklık analizlerinde bütün donanımlara uygulanan sabit eşikler kaldırıldı. HWiNFO Thermal Throttling bilgisi ve üreticiye özgü limitler esas alınıyor.
- GPU tarafında Superposition performans skoru ile FurMark yük/kararlılık kontrolü birbirinden ayrıldı.
- RAM tarafında AIDA64 Read/Write/Copy/Latency ölçümleri, Prime95 Blend kararlılık kontrolünden ayrıldı.
- SSD SMART durumu, sağlık yüzdesi ve sıcaklık değerleri genel eşiklerle arıza olarak sınıflandırılmıyor.
- Yazılı rehberleri gizleyen satır kaldırıldı.
- Arayüz kapandığında yerel sunucunun kapanması için heartbeat ve çıkış bildirimi iyileştirildi.

## Çalıştırma

Arşivi bir klasöre çıkarıp `Lighter.cmd` dosyasını çalıştırın.

## Doğrulama notu

Gömülü JavaScript kodu `node --check` ile sözdizimi kontrolünden geçirildi ve benchmark analiz fonksiyonu örnek Türkçe sayı girişleriyle çalıştırıldı. Bu ortamda Windows PowerShell/Windows 11 bulunmadığından PowerShell komutları, servis işlemleri, EcoQoS API çağrısı ve Edge uygulama modu gerçek Windows üzerinde uçtan uca çalıştırılamadı. Yayınlamadan önce bir test bilgisayarında veya sanal makinede doğrulayın.
