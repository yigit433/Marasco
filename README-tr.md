<div align="center">

<img src="docs/images/banner-tr.jpg" alt="Marasco: Windows programları Mac'inde çalışsın. Uygulamada bir şişe ve içindeki programlar görünüyor." width="100%">

<h1>Marasco</h1>

**Windows programlarını Apple silicon Mac'lerde çalıştırmak için açık kaynaklı bir araç.**

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-74303F)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138)
![Lisans: GPL-3.0](https://img.shields.io/badge/lisans-GPL--3.0-2B1116)
![Durum: erken geliştirme](https://img.shields.io/badge/durum-erken%20geli%C5%9Ftirme-D98332)

[English](README.md) · **Türkçe**

</div>

Marasco her Windows programını kendi **şişesinde** (ayrı bir Windows ortamında) çalıştırır ve istersen onu çift
tıklanan bir Mac uygulamasına çevirir. Wine motoru ve grafik bileşenleri değiştirilebilir parçalardır; Marasco'nun
kendi kodunun tamamı bu depodadır.

## İçindekiler
- [Özellikler](#özellikler)
- [Durum](#durum)
- [Gereksinimler](#gereksinimler)
- [Kurulum](#kurulum)
- [Komut satırı](#komut-satırı)
- [Güvenlik](#güvenlik)
- [Mimari](#mimari)
- [Geliştirme](#geliştirme)
- [Yol haritası](#yol-haritası)
- [Sık sorulanlar](#sık-sorulanlar)
- [Lisans ve teşekkür](#lisans-ve-teşekkür)

## Özellikler
- **Şişeler:** Programları birbirinden ayrı ortamlarda tutar. Silinen şişe Çöp Sepeti'ne gider.
- **Kendi listen:** Şişede yalnızca senin seçtiğin programlar görünür; adlarını, simgelerini ve başlatma
  seçeneklerini değiştirebilirsin.
- **Mac klasörleri varsayılan olarak kapalı:** Yeni şişeler Masaüstü, Belgeler ve diskin kalanına bağlanmaz.
  İstediğin klasörü sen paylaşırsın.
- **Paketleyici:** Bir `.exe` dosyasını kendi simgesiyle, çift tıklanan bir `.app` haline getirir.
- **Kurulum dosyaları:** `.exe` yanında `.msi` ve `.msp` dosyalarını da açar; klasörlerini paylaşman gerekmez.
- **DirectX 10 ve 11:** DXMT bunları doğrudan Metal'e çevirir ve Marasco'nun indirdiği Wine ile birlikte gelir. Vulkan
  üzerinden çalışan DXVK de eklenebilir. Seçim şişe başına yapılır.
- **Anlık görüntüler:** Bir kurulumdan ya da güncellemeden önce şişeyi kaydedip tek adımda geri dönebilirsin. APFS
  kopyası oldukları için şişe değişene kadar neredeyse hiç zaman ve yer harcamazlar.
- **Kitaplık:** Kenar çubuğundaki **Kitaplık**, bütün şişelerin listedeki programlarını aranabilir tek bir ızgarada toplar.
- **Klavye:** Şişenin klavye bölümündeki **⌘ tuşu Ctrl gibi çalışsın**, ⌘C, ⌘V gibi kısayolları Windows programlarında
  çalıştırır.
- **Windows sürümü:** Programların Windows 11, 10, 8.1, 7 ya da XP görmesi şişe başına seçilir.
- **Performans göstergesi:** Şişenin grafik bölümündeki **Performans göstergesi**, DXMT ya da DXVK ile çizen oyunlarda
  Metal'in kare hızını ve kare sürelerini gösterir.
- **Hazır Steam ve Epic:** yeni bir şişe, Steam ya da Epic Games Launcher kurulu ve gereken ayarlarıyla gelebilir.
- **Çalışma kitaplıkları:** Visual C++ 2015–2022, DirectX (June 2010) ve .NET Framework 4.8, şişenin **Çalışma kitaplıkları** bölümünden tek
  tıkla kurulur. Dosyalar Microsoft'tan indirilir ve kodda yazan özetlerle doğrulanır.
- **Sorun raporu:** **Günlükle Çalıştır** Wine'ın hatalarını kaydeder, **Sorun Raporu Oluştur…** şişenin ayarlarını ve
  son günlükleri tek bir metin dosyasında toplar. Kullanıcı adın, e-postalar ve erişim anahtarları silinir.
- **Sekiz dil:** Türkçe, İngilizce, Almanca, Arnavutça, Azerice, İspanyolca, İtalyanca ve Rusça. Uygulama Mac'in
  dilini izler; **Ayarlar**'dan (⌘,) başka bir dil seçebilirsin. Komut satırı aracı da aynı dili kullanır.
- **Arayüz ve komut satırı:** İkisi de aynı çekirdeği kullanır.

## Durum
Proje erken geliştirme aşamasındadır ve her Windows programı çalışmaz. M4 Pro, macOS 26.6 ve Wine 11.23 (Intel) ile elde edilen sonuçlar:

| Alan | Durum |
|---|---|
| 64 bit programlar | Çalışıyor |
| 32 bit programlar | Basit bir konsol programı çalıştı |
| 32 bit `.NET` programları | Marasco'nun indirdiği Wine ile çalışıyor; başka derlemelerde takılabilir |
| Video (MP4, WMV, AVI, MPEG) | Kısa deneme videolarıyla doğrulandı, oyunlarla denenmedi |
| Oyun kolları | Wine'ın içinde var, gerçek bir kolla denenmedi |
| DirectX 11, 32 ve 64 bit (DXMT) | Küçük bir deneme programıyla doğrulandı, oyunlarla denenmedi |
| DirectX 11, 64 bit (DXVK) | Küçük bir deneme programıyla doğrulandı, oyunlarla denenmedi |
| DirectX 10 ve 32 bit DXVK | Denenmedi |
| DirectX 9 ve öncesi | Wine'ın kendi desteği kullanılır, denenmedi |
| DirectX 12 | Desteklenmiyor |
| `.msi` kurulum dosyaları | Küçük 64 bit deneme paketleriyle (sessiz kurulum) doğrulandı. SPSS Statistics 27'nin sihirbazı takıldı; paket elle düzenlenince kuruldu |
| `.msp` yamaları | Denenmedi |

## Gereksinimler
- macOS 14 veya üzeri
- Swift 6 (yalnızca kaynaktan derlemek için; Xcode Command Line Tools yeterli)
- Intel Wine motorları için Rosetta 2:
  ```bash
  softwareupdate --install-rosetta
  ```
- Wine: Marasco senin için indirebilir; istersen başka bir derleme de ekleyebilirsin. İndirirken dağıtımcıyı seçersin:
  Marasco'nun kendi derlemesi (önerilen) ya da DXMT ve Marasco'nun düzeltmeleri olmayan
  [Gcenx'inki](https://github.com/Gcenx/macOS_Wine_builds/releases)
- İsteğe bağlı: [DXVK-macOS](https://github.com/Gcenx/DXVK-macOS/releases), adında `builtin` **olmayan** arşiv

Marasco'nun içinde Wine ya da DXVK bulunmaz. Wine'ı kurmayı seçersen, seçtiğin dağıtımcının derlemesi GitHub'dan indirilir
ve kaynak koddaki SHA-256 ile karşılaştırılır. Varsayılan, Marasco için kaynaktan derlenen
[marasco-wine](https://github.com/yigit433/marasco-wine)'dır.

## Kurulum
### İndirme
[Releases](https://github.com/yigit433/Marasco/releases) sayfasından `.zip` dosyasını indir, aç ve Marasco'yu Uygulamalar
klasörüne taşı. Yalnızca Apple silicon Mac'lerde çalışır.

Uygulama Apple'ın onayından geçmediği için macOS ilk açılışta engeller. Güveniyorsan **Sistem Ayarları → Gizlilik ve
Güvenlik**'te **Yine de Aç**'ı seç. İndirilen Marasco ile paketlediğin uygulamalar da aynı adımı isteyebilir.

### Güncellemeler
Marasco günde en fazla bir kez GitHub'da yeni sürüm arar ve kurmadan önce sorar. Bunu **Ayarlar**'dan kapatabilir ya da
**Marasco → Güncellemeleri Denetle…** ile kendin bakabilirsin. 0.3.0'dan eski sürümleri bir kez elle güncellemek gerekir.

### Kaynaktan derleme
Depo klasöründe:

```bash
./scripts/build-app.sh
open build/Marasco.app
```

### İlk adımlar
1. Açılış ekranında **Wine İndir ve Kur**'u seç. Kendi derlemeni kullanacaksan sağ üstteki **Bileşenler**'den ekle.
2. **+** ile bir şişe oluştur.
3. DirectX 10/11 gerekiyorsa şişe sayfasındaki **Grafik** bölümünden DXMT'yi seç.
4. **Dosyadan Çalıştır…** ile bir kurulum dosyası (`.exe`, `.msi`, `.msp`) ya da program seç.
5. **Program Ekle…** ile kurulan programlardan listede görmek istediklerini seç. Kartındaki **⋯** menüsünden **Mac Uygulaması Yap…** ile çift tıklanan uygulamaya çevirebilirsin.

Kurulum gerektirmeyen programlar da eklenebilir: **Program Ekle…** > **Klasörden Ekle…** ile programın klasörünü seç, Marasco onu şişeye kopyalar.

Şişeyi silmek için kenar çubuğunda sağ tıkla ya da Delete tuşuna bas.

## Komut satırı
Araç, uygulama paketinin içindedir:

```bash
alias marasco="$PWD/build/Marasco.app/Contents/Helpers/marasco"
```

Baştan sona bir örnek:

```bash
marasco doctor
marasco engine install
marasco graphics add dxvk ~/Downloads/dxvk-macOS-async.tar.gz
marasco bottle create oyunlar wine-11.23-5
marasco bottle graphics oyunlar dxvk
marasco bottle share oyunlar ~/Downloads/Kurulum
marasco run oyunlar ~/Downloads/Kurulum/kurulum.exe
marasco run oyunlar ~/Downloads/Kurulum/kurulum.msi
marasco bottle share oyunlar ~/Oyunlar
marasco app create "Oyunum" oyunlar ~/Oyunlar/oyun.exe
```

| Komut | İşlevi |
|---|---|
| `doctor` | Sistemi denetler |
| `engine install [marasco\|gcenx]` | Denenmiş bir Wine derlemesini indirir ve kurar; varsayılan Marasco'nunki |
| `engine add <ad> <klasör\|arşiv>` | Wine motoru ekler |
| `engine list` | Motorları listeler |
| `graphics add dxvk <klasör\|arşiv>` | DXVK'yi ekler |
| `bottle create <ad> <motor>` | Şişe oluşturur |
| `bottle create <ad> <motor> steam\|epic` | Steam ya da Epic Games Launcher kurulu getiren şişe oluşturur |
| `bottle list` | Şişeleri listeler |
| `bottle graphics <ad> dxmt\|dxvk\|wine` | DirectX bileşenini seçer |
| `bottle command-key <şişe> ctrl\|mac` | ⌘ tuşu Windows programlarında Ctrl gibi çalışır ya da Mac'teki gibi kalır |
| `bottle hud <şişe> on\|off` | Metal'in kare hızı göstergesini açar ya da kapatır |
| `bottle isolate <şişe> on\|off` | Programların Mac dosyalarına erişimini kapatır ya da açar |
| `bottle network <şişe> on\|off` | Yalıtımlı şişenin internetini açar ya da kapatır |
| `bottle share <ad> <klasör>` | Mac klasörünü şişeyle paylaşır |
| `bottle drives <ad>` | Şişenin gördüğü klasörleri listeler |
| `bottle unshare <ad> <harf>` | Paylaşımı kaldırır |
| `bottle rename <şişe> <ad>` | Şişeyi yeniden adlandırır; paketlenmiş uygulamalar çalışmaya devam eder |
| `bottle engine <şişe> <motor>` | Şişeyi başka bir Wine motoruna geçirir |
| `bottle import <şişe> <klasör>` | Kurulum gerektirmeyen bir programın klasörünü şişeye kopyalar |
| `bottle snapshot <şişe> [ad]` | Şişeyi şimdiki hâliyle kaydeder; açık programlar kapatılır |
| `bottle snapshots <şişe>` | Şişenin anlık görüntülerini listeler |
| `bottle restore <şişe> <görüntü>` | Şişeyi görüntüdeki hâline döndürür; görüntü silinmez |
| `bottle delete-snapshot <şişe> <görüntü>` | Anlık görüntüyü siler |
| `bottle install <şişe> vcredist\|directx\|dotnet48` | Microsoft'un çalışma kitaplığını indirir ve şişeye kurar |
| `bottle report <şişe> [dosya]` | Sorun raporu yazar; kişisel bilgiler silinir |
| `bottle trash <ad>` | Şişeyi Çöp Sepeti'ne taşır |
| `run <şişe> <program> [args…]` | Programı ya da kurulum dosyasını çalıştırır; `.msi` ve `.msp` için ek seçenekler `msiexec`'e gider (ör. `/qn`) |
| `app create <ad> <şişe> <exe> [args…]` | `.app` oluşturur |

| Ortam değişkeni | Varsayılan |
|---|---|
| `MARASCO_HOME` | `~/Library/Application Support/Marasco` |
| `MARASCO_APPS` (yalnızca komut satırı) | `~/Applications` |
| `MARASCO_LANG` (yalnızca komut satırı): `tr`, `en`, `de`, `sq`, `az`, `es`, `it` ya da `ru` | Uygulamanın dili |

Wine ve DXVK'nin kendi değişkenleri de (`WINEDEBUG`, `WINEDLLOVERRIDES`, `DXVK_LOG_LEVEL`…) geçerlidir.

Eski adıyla (Mahzen) kullanılmış Mac'lerde `~/Library/Application Support/Mahzen` klasörü yerinde kullanılmaya devam eder.

## Güvenlik
Yeni şişeler yalıtılmıştır: programları macOS sandbox'ında çalışır, yalnızca şişeyi ve onunla paylaştığın klasörleri açabilir.
Ev klasörün, diğer diskler ve diğer şişeler kapalıdır; programlar Mac uygulaması da başlatamaz. Şişenin dışındaki bir program,
ancak klasörünü paylaşınca açılır.

Bu özellikten önce oluşturulan şişeler, şişedeki **Yalıtım** ayarını açana ya da `marasco bottle isolate <şişe> on` komutunu
çalıştırana kadar yalıtılmaz. Daha önce paketlenen uygulamalar eski başlatıcıyı taşır ve bu ayarı bilmez; yeniden paketle.

Yalıtımlı bir şişenin interneti ve yerel ağı da kapatılabilir: şişedeki **İnternete erişebilsin** ayarını kapat ya da
`marasco bottle network <şişe> off` komutunu çalıştır. Hesap ya da çevrim içi güncelleme isteyen programlar o zaman çalışmaz.

**Yalıtım, zararlı yazılımı güvenli yapmaz.** Programlar, sen kapatmadıkça internete çıkabilir, panoyu okuyabilir, paylaştığın klasörleri
değiştirebilir ve komut satırından açılırsa terminalin ortam değişkenlerini okuyabilir. Güvenmediğin programları çalıştırma.

## Mimari
```mermaid
flowchart TD
    App["marasco-app<br/>SwiftUI arayüzü"] --> Core
    CLI["marasco-cli<br/>komut satırı"] --> Core
    Launcher["marasco-launcher<br/>paketlenen .app'in başlatıcısı"] --> Core
    Core["MarascoCore<br/>motorlar, şişeler, paketleme"] --> Backend{{"Backend protokolü"}}
    Backend --> Wine["WineBackend<br/>Wine + Rosetta 2"]
    Backend -.-> Future["İleride: ARM64 Wine"]
```

Tasarım kararları ve grafik notları: [docs/DESIGN.md](docs/DESIGN.md) (İngilizce)

```text
Sources/MarascoCore       Çekirdek kitaplık
Sources/marasco-app       SwiftUI arayüzü
Sources/marasco-cli       Komut satırı aracı
Sources/marasco-launcher  Paketlenen uygulamaların başlatıcısı
Tests                     Birim testleri ve elle çalıştırılan DirectX denemesi
scripts                   Test, paketleme ve simge betikleri
```

## Geliştirme
```bash
swift build
./scripts/test.sh
```

Testler gerçek Wine'a ihtiyaç duymaz. Ayrıntılar ve commit kuralları: [CONTRIBUTING-tr.md](CONTRIBUTING-tr.md)

## Yol haritası
- [x] Wine motoru ve şişe yönetimi
- [x] `.app` paketleyici
- [x] DXVK desteği
- [x] SwiftUI arayüzü
- [x] `.msi` desteği
- [x] Marasco'nun kendi yamalarıyla kaynaktan derlenen Wine ([marasco-wine](https://github.com/yigit433/marasco-wine))
- [x] Marasco'nun Wine'ıyla gelen DXMT
- [x] macOS sandbox'ı ile gerçek yalıtım
- [x] Anlık görüntüler, internet anahtarı ve sorun raporu
- [x] Microsoft'tan Visual C++, DirectX ve .NET Framework
- [x] Steam ya da Epic Games Launcher kurulu gelen şişeler
- [x] Performans göstergesi, Ctrl gibi çalışan ⌘ ve bütün şişelerin programlarını toplayan kitaplık
- [ ] GOG Galaxy kurulu gelen şişeler (hizmeti henüz Wine'da başlamıyor)
- [ ] Wine'ı içeren, başka Mac'lerle paylaşılabilen paket
- [ ] Rosetta sonrası: ARM64 Wine

## Sık sorulanlar
**macOS "Wine Devel gelecekte çalışmayacak" diyor. Ne yapmalıyım?**
Şimdilik bir şey yapman gerekmez. Wine motoru Intel için derlenmiştir ve Rosetta 2 kullanır.
[Apple'a göre](https://support.apple.com/en-us/102527) Rosetta macOS 27'ye kadar kullanılabilir, macOS 28'den itibaren
yalnızca bazı eski oyunlar için kalır. Bu motorla çalışıyorsan macOS 28'e geçmeden önce projenin durumuna bak.

**Paketlediğim uygulamayı başkasına gönderebilir miyim?**
Henüz hayır. Uygulama, bu Mac'teki şişeyi, motoru ve `.exe` dosyasını kullanır.

**Kurulum dosyasını paketleyebilir miyim?**
Önce çalıştırıp programı kur, sonra kurulan programı paketle.

**Neden D3DMetal yok?**
Apple'ın bileşeni kapalı kaynaktır ve lisansı kısıtlayıcıdır. Marasco onu dağıtmaz.

## Lisans ve teşekkür
Marasco [GPL-3.0](LICENSE) ile lisanslanmıştır. Ayrı indirilen bileşenler kendi lisanslarına tabidir:
[Wine](https://www.winehq.org) (LGPL-2.1+), [DXMT](https://github.com/3Shain/dxmt) (LGPL-2.1+), [DXVK](https://github.com/doitsujin/dxvk) (zlib),
[MoltenVK](https://github.com/KhronosGroup/MoltenVK) (Apache-2.0).

macOS derlemeleri için [Gcenx](https://github.com/Gcenx)'e teşekkürler. Marasco,
[Sikarugir](https://github.com/Sikarugir-App/Sikarugir) ve Wineskin'in açtığı yoldan ilham alır; onlarla bir bağı
yoktur ve kodlarını içermez.
