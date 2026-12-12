# Tasarım

## İlkeler
- **Her parça açık.** Marasco'nun dağıttığı her şeyin kaynağı ve derleme tarifi yayımlanır.
- **Temiz geliştirme.** Sikarugir'in kapalı parçaları (Creator, Launcher) açılıp incelenmez, kopyalanmaz.
  LGPL kaynaklarından kod alınırsa lisans ve atıf korunur.
- **D3DMetal dağıtılmaz.** Apple'ın lisansı kısıtlayıcı; isteyen kullanıcı kendisi ekler.
- **Çalıştırma katmanı değiştirilebilir.** Apple, Rosetta 2'yi macOS 28'den itibaren büyük ölçüde
  kaldırmayı planlıyor. Wine'a özgü kod bu yüzden `Backend` protokolünün arkasında durur.

## Parçalar
- `MarascoCore`: motorlar, şişeler, çalıştırma. Arayüz ve komut satırı bunu kullanır.
- `marasco-launcher`: paketlenen her `.app`'in içine kopyalanan başlatıcı.
- `marasco-app`: SwiftUI arayüzü. `scripts/build-app.sh`, `build/Marasco.app` paketini oluşturur; komut satırı aracı ve
  başlatıcı paketin `Contents/Helpers` klasöründedir.
- `marasco-cli`: komut satırı aracı (`marasco`).

## Şişe ve Mac dosyaları
Wine varsayılan olarak `z:` ile tüm diski, kullanıcı klasörlerindeki bağlantılarla da Masaüstü, Belgeler gibi
klasörleri gösterir. Marasco, şişeyi oluşturduktan sonra bunları kapatır:
- Kullanıcı klasöründeki dış bağlantıların yerine şişe içinde gerçek klasörler konur.
- `z:` yalnızca Wine'ın kendi klasörünü gösterir. Tamamen silinirse Wine, Mono'yu bulamaz: `.NET` programları
  açılmaz ve `wineboot -u`, görünmeyen bir kurulum penceresinde takılır.
- Wine, `\\?\unix\` yollarıyla diske yine ulaşabilir. Bu yüzden şişe bir güvenlik sınırı sayılmaz.

## Kurulum dosyaları
`.msi` (`/i`) ve `.msp` (`/p`) dosyaları `msiexec` ile açılır. Wine yalnızca başlattığı programın Mac yolunu çevirir,
argümanları olduğu gibi geçirir; Wine 11.23'te `msiexec`, `/Users/...` biçimindeki yolla çöküyor. Bu yüzden yol
`\\?\unix\Users\...` biçimine çevrilir. Sürücü harfi gerekmediğinden kurulum klasörü şişeyle paylaşılmaz ve paketin
yanındaki dosyalar da bulunur. Kurulum dosyası `.app` olarak paketlenemez; kurulan program paketlenir.

## Rosetta sonrası
Wine 11.23, macOS'ta ARM64 desteği ekledi. Haberlere göre macOS 27 ve özel bir Apple izni gerektiriyor; burada
denenmedi. Intel Windows programları için ayrıca bir çevirici (ör. FEX) gerekir.

## Grafik notları
DXMT 0.81 (LGPL-2.1+), pencereye çizmek için Wine'ın `winemac.so` dosyasında `macdrv_functions` ya da
`get_win_data`, `macdrv_view_create_metal_view` gibi işlevlerin dışa açık olmasını ister
(`src/winemetal/unix/winemetal_unix.c`). Gcenx'in Wine 11.23 derlemesinde bunlar kapalıdır; `nm -gU` yalnızca
iki genel Wine sembolü gösterir. Bu yüzden DXMT, yamalı bir Wine gerektirir.

DXVK-macOS 1.10.3 (zlib) değiştirilmemiş Wine ile çalışır. DLL'ler şişenin `system32` ve `syswow64` klasörlerine
kopyalanır, `WINEDLLOVERRIDES` ile öncelik verilir. Kapatınca motordaki özgün DLL'ler geri konur. Arşivin
`builtin` sürümü kullanılmaz: dayandığı `WINEDLLPATH_PREPEND`, Wine 11.23'te yok.

Denenen arşiv: `dxvk-macOS-async-v1.10.3-20230507-repack.tar.gz`
SHA-256: `acd1520ad105d8ef124a09c8e11a259a5dc8bdc565ad18e0e52693f9807b2477` (indirilen dosyadan hesaplandı;
yayıncı bu dosya için özet yayımlamıyor).
