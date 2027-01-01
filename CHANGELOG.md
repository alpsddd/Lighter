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

### Notlar
- Bu bir geliştirme sürümüdür; gerçek Windows 11 üzerinde uçtan uca test edilmeden kararlı sürüm olarak değerlendirilmemelidir.
- Başlangıç kaydı yönetimi Windows'un StartupApproved kayıtlarını kullanır. Lighter yalnızca tanıdığı Run/Run32 ve başlangıç klasörü kaynaklarını yönetilebilir olarak sunar.
