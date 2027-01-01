# Sürüm yayımlama

Lighter'ın sürüm numarası `VERSION` dosyasında ve `Lighter.ps1` içindeki `$script:LighterVersion` değişkeninde aynı tutulur.

## Yeni sürüm hazırlama

1. `VERSION` ve `Lighter.ps1` içindeki sürüm numarasını güncelle.
2. `CHANGELOG.md` dosyasına sürümün yeniliklerini ve düzeltmelerini ekle.
3. Değişiklikleri `main` dalına gönder ve **Validate** iş akışının başarılı olduğunu kontrol et.
4. GitHub'da aynı numarayla bir etiket oluşturup gönder. Örneğin:

   ```bash
   git tag v1.1.0
   git push origin v1.1.0
   ```

5. `.github/workflows/release.yml` bu etiketi gördüğünde GitHub Release'i otomatik oluşturur.

Geliştirme sürümleri için `1.1.0-dev.1` gibi son ekler kullanılabilir. Kullanıcılara kararlı sürüm duyurulmadan önce ilgili Windows sürümleri ve donanımlarda manuel test yapılmalıdır.
