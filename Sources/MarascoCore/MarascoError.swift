import Foundation

public enum MarascoError: LocalizedError, Equatable {
    case invalidName(String)
    case alreadyExists(String)
    case notFound(String)
    case noWineBinary(String)
    case rosettaMissing
    case graphicsNotInstalled(String)
    case engineWithoutDXMT(String)
    case invalidGraphics(String)
    case noFreeDrive
    case outsideSandbox(String)
    case needsIsolation(String)
    case componentFailed(String, Int32)
    case notAProgram(String)
    case notRunnable(String)
    case noProgramInFolder(String)
    case commandFailed(String, Int32)
    case downloadFailed
    case downloadInvalid
    case updateCheckFailed
    case updateInvalid
    case updateLocation

    public var errorDescription: String? {
        switch self {
        case .invalidName(let n):
            String(localized: "Geçersiz ad: '\(n)'. Ad boş olamaz, '.' ya da '-' ile başlayamaz, '/' veya ':' içeremez.", bundle: Translations.bundle)
        case .alreadyExists(let n): String(localized: "'\(n)' zaten var.", bundle: Translations.bundle)
        case .notFound(let n): String(localized: "'\(n)' bulunamadı.", bundle: Translations.bundle)
        case .noWineBinary(let p): String(localized: "Bu konumda bin/wine bulunamadı: \(p)", bundle: Translations.bundle)
        case .rosettaMissing:
            String(localized: "Bu motor Intel (x86_64) için derlenmiş ama Rosetta 2 kurulu değil. Kurmak için: softwareupdate --install-rosetta", bundle: Translations.bundle)
        case .graphicsNotInstalled(let n): String(localized: "\(n) kurulu değil. Önce: marasco graphics add \(n) <arşiv>", bundle: Translations.bundle)
        case .engineWithoutDXMT(let n): String(localized: "“\(n)” motorunda DXMT yok. Marasco'nun indirdiği Wine'a geç.", bundle: Translations.bundle)
        case .invalidGraphics(let p): String(localized: "Beklenen x64 ve x32 DLL dosyaları bulunamadı: \(p)", bundle: Translations.bundle)
        case .notAProgram(let n): String(localized: "'\(n)' bir Windows programı (.exe) değil.", bundle: Translations.bundle)
        case .notRunnable(let n): String(localized: "'\(n)' açılamıyor. Desteklenen türler: .exe, .msi ve .msp.", bundle: Translations.bundle)
        case .noProgramInFolder(let n): String(localized: "'\(n)' klasöründe eklenecek bir Windows programı (.exe) yok.", bundle: Translations.bundle)
        case .noFreeDrive: String(localized: "Boşta sürücü harfi kalmadı.", bundle: Translations.bundle)
        case .componentFailed(let n, let c): String(localized: "Bileşen kurulamadı: \(n) (\(c))", bundle: Translations.bundle)
        case .needsIsolation(let n): String(localized: "Önce “\(n)” şişesinin yalıtımını aç; internet ancak yalıtımlı şişede kapatılabilir.", bundle: Translations.bundle)
        case .outsideSandbox(let p):
            String(localized: "Bu şişe yalıtılmış ve “\(p)” klasörünü göremiyor. Önce klasörü şişeyle paylaş.", bundle: Translations.bundle)
        case .commandFailed(let c, let s): String(localized: "\(c) başarısız oldu (çıkış kodu \(s)).", bundle: Translations.bundle)
        case .downloadFailed: String(localized: "İndirilemedi. İnternet bağlantını denetleyip yeniden dene.", bundle: Translations.bundle)
        case .downloadInvalid: String(localized: "İndirilen dosya doğrulanamadığı için kurulmadı.", bundle: Translations.bundle)
        case .updateCheckFailed:
            String(localized: "Güncelleme alınamadı. İnternet bağlantını denetleyip daha sonra yeniden dene.", bundle: Translations.bundle)
        case .updateInvalid: String(localized: "İndirilen güncelleme doğrulanamadığı için kurulmadı.", bundle: Translations.bundle)
        case .updateLocation:
            String(localized: "Marasco bulunduğu yerde güncellenemiyor. Uygulamalar klasörüne taşıyıp yeniden dene.", bundle: Translations.bundle)
        }
    }
}
