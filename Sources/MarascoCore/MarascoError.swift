import Foundation

public enum MarascoError: LocalizedError, Equatable {
    case invalidName(String)
    case alreadyExists(String)
    case notFound(String)
    case noWineBinary(String)
    case rosettaMissing
    case graphicsNotInstalled(String)
    case invalidGraphics(String)
    case noFreeDrive
    case notAProgram(String)
    case notRunnable(String)
    case commandFailed(String, Int32)

    public var errorDescription: String? {
        switch self {
        case .invalidName(let n):
            String(localized: "Geçersiz ad: '\(n)'. Ad boş olamaz, '.' ya da '-' ile başlayamaz, '/' veya ':' içeremez.")
        case .alreadyExists(let n): String(localized: "'\(n)' zaten var.")
        case .notFound(let n): String(localized: "'\(n)' bulunamadı.")
        case .noWineBinary(let p): String(localized: "Bu konumda bin/wine bulunamadı: \(p)")
        case .rosettaMissing:
            String(localized: "Bu motor Intel (x86_64) için derlenmiş ama Rosetta 2 kurulu değil. Kurmak için: softwareupdate --install-rosetta")
        case .graphicsNotInstalled(let n): String(localized: "\(n) kurulu değil. Önce: marasco graphics add \(n) <arşiv>")
        case .invalidGraphics(let p): String(localized: "Beklenen x64 ve x32 DLL dosyaları bulunamadı: \(p)")
        case .notAProgram(let n): String(localized: "'\(n)' bir Windows programı (.exe) değil.")
        case .notRunnable(let n): String(localized: "'\(n)' açılamıyor. Desteklenen türler: .exe, .msi ve .msp.")
        case .noFreeDrive: String(localized: "Boşta sürücü harfi kalmadı.")
        case .commandFailed(let c, let s): String(localized: "\(c) başarısız oldu (çıkış kodu \(s)).")
        }
    }
}
