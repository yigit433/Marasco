# Katkı rehberi

[English](CONTRIBUTING.md) · **Türkçe**

## Başlangıç
```bash
swift build
./scripts/test.sh
./scripts/build-app.sh
```
Tam Xcode gerekmez. `test.sh`, yalnızca Command Line Tools kuruluysa Testing kütüphanesinin yolunu kendisi verir.

Gerçek verilerine dokunmadan denemek için ayrı bir depo kullan:
```bash
export MARASCO_HOME=/tmp/marasco-deneme
```

## İlkeler
- **Temiz geliştirme:** Kapalı kaynaklı programlar (Sikarugir Creator ve Launcher dahil) tersine mühendislikle
  incelenmez, kodları kopyalanmaz.
- **Katmanlar:** İş mantığı `MarascoCore`'da durur. Arayüz ve komut satırı yalnızca onu çağırır.
- **Wine'a özgü kod** `Backend` protokolünün arkasında kalır.
- **Dosyalar güvenilmezdir:** `.exe` okuyan her kod sınır denetimi yapar.
- Yeni davranış için test eklenir. Denenmemiş bir özellik belgelerde "çalışıyor" diye yazılmaz.

## Çeviriler
Koddaki Türkçe metin anahtardır; çeviriler `Resources/<dil>.lproj/Localizable.strings` dosyalarındadır. Arayüze metin
ekleyince ya da değiştirince bütün dilleri güncelle ve şununla denetle:
```bash
./scripts/check-strings.sh
```

## Commit kuralları
[Conventional Commits](https://www.conventionalcommits.org/tr/v1.0.0/) kullanılır: `tür(kapsam): açıklama`. Mesajlar
İngilizce yazılır.

| Tür | Kullanım |
|---|---|
| `feat` | Yeni özellik |
| `fix` | Hata düzeltmesi |
| `refactor` | Davranışı değiştirmeyen düzenleme |
| `test` | Testler |
| `docs` | Belgeler |
| `build`, `ci` | Derleme ve otomasyon |
| `chore` | Diğer bakım işleri |

Kapsamlar: `core`, `cli`, `launcher`, `app`. Her commit derlenmeli ve testleri geçmelidir.

## Elle DirectX denemesi
`Tests/Manual/dx11.cs`, bir üçgen çizip iki pikselin rengini yazdırır. Wine'ın Mono'sundaki `mcs.exe` ile
derlenir. Beklenen çıktı: `kose=ff800000 orta=ff0080ff`.

## Elle kurulum denemesi
`Tests/Manual/msi.cs`, aynı `mcs.exe` ile derlenir ve bulunduğu klasöre iki paket yazar: `gomulu.msi` ve dosyası
`Yanda/` klasöründe duran `yanda.msi`. İkisini de şişeyle paylaşılmamış bir klasörden yalıtımı kapalı bir şişeye `/qn` ile kur; `Program Files`
içinde `Gomulu/program.exe` ve `Yanda/program.exe` oluşmalıdır.

## Simge denemesi
Simge okuyucuyu gerçek bir dosyayla ve bozulmuş kopyalarıyla sınamak için:
```bash
MARASCO_TEST_EXE=/yol/notepad.exe ./scripts/test.sh
```

## Sürüm yayınlama
Uygulama kendini GitHub Releases üzerinden günceller. Etiket `v<sürüm>`, dosya `Marasco-<sürüm>-arm64.zip` olmalı ve sürüm
**Latest** olarak işaretlenmelidir; yoksa kurulu uygulamalar yeni sürümü görmez.
