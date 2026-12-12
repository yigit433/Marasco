# Değişiklikler

Biçim [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) düzenini izler.

## [Yayımlanmadı]
### Değişti
- Uygulamanın adı Mahzen'den Marasco'ya çevrildi: komut `marasco`, ortam değişkenleri `MARASCO_HOME` ve
  `MARASCO_APPS`. Var olan `Application Support/Mahzen` klasörü kullanılmaya devam eder.
- Arayüz ve simge vişne çürüğü renge geçti
- Şişede kurulu programlar kendiliğinden listelenmez; görünecekleri kullanıcı **Program Ekle…** ile seçer
- Şişeler kenar çubuğundan da (sağ tık ya da Delete tuşu) Çöp Sepeti'ne taşınabilir

### Eklendi
- Programların adını, simgesini ve başlatma seçeneklerini düzenleme; paketlenen uygulamalar da bunları kullanır
- Wine motoru ve şişe yönetimi
- Yeni şişelerde Mac klasörlerinin varsayılan olarak kapalı olması ve klasör paylaşımı
- `.exe` dosyalarını simgeleriyle `.app` haline getiren paketleyici
- `.msi` ve `.msp` kurulum dosyalarını açma
- Şişe başına DXVK desteği
- SwiftUI arayüzü ve `marasco` komut satırı aracı
