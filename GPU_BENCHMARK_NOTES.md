# GPU benchmark düzeni

- **FurMark 2** ana yük/termal davranış testidir. Varsayılan ayarlarla, GPU'ya uygun standart test seçilir ve kullanıcı test boyunca bilgisayarın başında kalır.
- **3DMark Demo** isteğe bağlı grafik performansı benchmarkıdır. Steam'deki ücretsiz Demo sürümünde erişilebilen testlerden uygun olanı seçilir. Time Spy/Fire Strike gibi testlerde GPU karşılaştırması için Graphics Score girilir; genel 3DMark puanı GPU puanı ile karıştırılmaz.
- **HWiNFO** sensör takibi için kullanılır; GPU Core, Hot Spot ve varsa VRAM sıcaklığı ayrı kaydedilir.
- FurMark süresi/puanı yalnızca aynı GPU modeli, sürüm, mod, çözünürlük ve ayarlarla karşılaştırılmalıdır. 3DMark sonuçları da yalnızca aynı benchmark testi ve koşullarıyla kıyaslanmalıdır.
- **Superposition** GPU benchmark akışından ve uygulama kataloğundan çıkarılmıştır.
- 3DMark Demo, Lighter içinden otomatik kurulmaz; uygulama kataloğundan seçilirse resmî Steam Demo sayfası açılır.

- GPU model selection includes Intel Arc A-series/B-series discrete GPUs and Intel integrated graphics families (UHD Graphics, Iris Xe and Arc Graphics). Integrated GPU entries are model selectors; FurMark/3DMark availability and comparable performance depend on the exact device and supported test.
