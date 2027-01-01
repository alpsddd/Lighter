# Değişiklik günlüğü

Lighter'daki önemli değişiklikler burada tutulur.

## 1.1.0-dev.1 — 2027-01-01

### Eklenenler
- Bakım merkezindeki geçici dosya açıklamaları ve temizlik onayları daha anlaşılır hâle getirildi; Belgeler, Masaüstü ve İndirilenler klasörlerine dokunulmadığı açıkça belirtiliyor.
- Başlangıç yöneticisine desteklenen Windows başlangıç kayıtlarını etkinleştirme ve devre dışı bırakma eklendi.
- Başlangıç kaydı değişikliği için onay ve bir sonraki oturum açılışında geçerli olacağı bilgisi eklendi.
- Bakım merkezinde Temp, Windows Update önbelleği ve Geri Dönüşüm Kutusu işlemlerine daha belirgin silme uyarıları eklendi.
- Geri alınamayan tweak seçeneklerinin uyarı listesi genişletildi.
- PowerShell ve gömülü JavaScript sözdizimi için CI doğrulama iş akışı eklendi.
- Git tag'i gönderildiğinde GitHub Release oluşturan iş akışı eklendi.

### Düzeltilenler
- Disk Temizleme işlemi kullanıcı kategori seçimiyle açılır; Standart ön ayara dahil değildir ve geri alınamaz işlem olarak uyarı gösterir.
- Geçici dosya temizliği, hem tweak hem Bakım Merkezi için ortak kurala bağlandı: yalnızca Windows ve uygulama Temp klasörlerindeki 1 günden eski dosyalar hedeflenir; kullanımda olanlar atlanır. Temizlik artık Minimal/Standart ön ayarlarına dahil değil.
- Disk Temizleme artık otomatik ve sessiz modda çalıştırılmaz; Windows'un kategori seçimi ekranı açılır.
- Servis başlangıç türü ve gecikmeli başlatma bilgisi doğru kaydedilir; geri alma eski çalışma durumunu da geri yüklemeye çalışır.
- Klasik sağ tık değişikliğinde mevcut CLSID kayıt ağacı dışa aktarılır ve geri almadan önce yedek dosyasının varlığı doğrulanır.
- Geri yükleme noktası oluşturulamazsa hiçbir tweak uygulanmaz ve anlaşılır hata döndürülür.
- Copilot kaldırma işlemi Office Hub paketini artık hedeflemez; Appx kaldırma sonrasında tüm kullanıcı profilleri ve yeni profil paketleri kontrol edilir.
- Windows Store ACL tweak'i güvenli ACL yedeği bulunana kadar kaldırıldı; karşılığı olmayan Edge kaldırma seçeneği de arayüzden çıkarıldı.
- Telemetri ayarı, Home/Pro'da desteklenmeyen Security seviyesini istemek yerine desteklenen minimum tanılama düzeyini kullanır.
- Doğrulama iş akışı artık pull request'lerde de çalışır ve test edilen commit'i doğrudan checkout eder.

### Notlar
- Bu bir geliştirme sürümüdür; gerçek Windows 11 üzerinde uçtan uca test edilmeden kararlı sürüm olarak değerlendirilmemelidir.
- Başlangıç kaydı yönetimi Windows'un StartupApproved kayıtlarını kullanır. Lighter yalnızca tanıdığı Run/Run32 ve başlangıç klasörü kaynaklarını yönetilebilir olarak sunar.
