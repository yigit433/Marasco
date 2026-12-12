import CryptoKit
import Foundation

/// GitHub'da yayınlanmış bir Marasco sürümü.
public struct Release: Equatable, Sendable {
    public let version: String
    /// Sürüm notlarının sayfası.
    public let page: URL
    let archive: URL
    /// GitHub'ın dosya için bildirdiği SHA-256.
    let sha256: String

    /// GitHub'ın `releases/latest` yanıtını okur. Güvenle kurulabilecek bir dosya yoksa hata verir.
    init(json: Data) throws {
        struct Response: Decodable {
            struct Asset: Decodable {
                let name: String
                let digest: String?
                let browser_download_url: URL
            }
            let tag_name: String
            let html_url: URL
            let assets: [Asset]
        }
        guard let response = try? JSONDecoder().decode(Response.self, from: json) else { throw MarascoError.updateCheckFailed }
        let version = response.tag_name.hasPrefix("v") ? String(response.tag_name.dropFirst()) : response.tag_name
        guard let asset = response.assets.first(where: { $0.name == "Marasco-\(version)-arm64.zip" }),
              let digest = asset.digest, digest.hasPrefix("sha256:"),
              [asset.browser_download_url, response.html_url].allSatisfy({ $0.scheme == "https" && $0.host() == "github.com" })
        else { throw MarascoError.updateCheckFailed }
        self.version = version
        page = response.html_url
        archive = asset.browser_download_url
        sha256 = String(digest.dropFirst("sha256:".count))
    }

    public func isNewer(than current: String) -> Bool {
        version.compare(current, options: .numeric) == .orderedDescending
    }
}

/// Marasco'yu GitHub'daki en yeni sürümle değiştirir.
public enum Updater {
    private static let feed = URL(string: "https://api.github.com/repos/yigit433/Marasco/releases/latest")!

    public static func latest() async throws -> Release {
        let request = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { throw MarascoError.updateCheckFailed }
        return try Release(json: data)
    }

    /// Sürümü indirir, doğrular ve `app` yerine koyar. Bir adım başarısız olursa eski uygulama yerinde kalır.
    public static func install(_ release: Release, over app: URL) async throws {
        try checkLocation(of: app)
        guard let (archive, response) = try? await URLSession.shared.download(from: release.archive),
              (response as? HTTPURLResponse)?.statusCode == 200 else { throw MarascoError.updateCheckFailed }
        defer { try? FileManager.default.removeItem(at: archive) }
        try install(archive: archive, of: release, over: app)
    }

    static func install(archive: URL, of release: Release, over app: URL) throws {
        let fm = FileManager.default
        let hash = SHA256.hash(data: try Data(contentsOf: archive)).map { String(format: "%02x", $0) }.joined()
        guard hash == release.sha256.lowercased() else { throw MarascoError.updateInvalid }

        // Aynı diskte aç ki son adım tek bir yer değiştirme olsun.
        let staging = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? fm.removeItem(at: staging) }
        let new = staging.appending(path: "Marasco.app", directoryHint: .isDirectory)
        do {
            try run("/usr/bin/ditto", ["-x", "-k", archive.path, staging.path])
            try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", new.path])
        } catch {
            throw MarascoError.updateInvalid
        }
        let plist = try? Data(contentsOf: new.appending(path: "Contents/Info.plist"))
        let info = plist.flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? [String: Any]
        guard info?["CFBundleIdentifier"] as? String == "marasco.app",
              info?["CFBundleShortVersionString"] as? String == release.version else { throw MarascoError.updateInvalid }
        _ = try fm.replaceItemAt(app, withItemAt: new)
    }

    /// İndirilip taşınmadan açılan uygulamayı macOS salt okunur, geçici bir yerden çalıştırır; orada güncellenemez.
    static func checkLocation(of app: URL) throws {
        guard !app.path.contains("/AppTranslocation/"),
              FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path),
              FileManager.default.isWritableFile(atPath: app.path) else { throw MarascoError.updateLocation }
    }

    private static func run(_ tool: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw MarascoError.updateInvalid }
    }
}
