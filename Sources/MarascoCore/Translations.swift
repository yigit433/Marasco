import Foundation

/// Çevirilerin bulunduğu paket. Uygulamada ve paketlenen .app'lerde bu, programın kendi paketidir. Komut satırı aracı
/// Marasco.app içinde ama ayrı bir klasörde durduğu için macOS onun dilini seçmez; seçimi burada yaparız.
public enum Translations {
    /// Kullanılan dilin .lproj klasörü. Araç paketin dışında çalışıyorsa nil; o zaman metinler Türkçe kalır.
    public static let folder: URL? = {
        if let language = Bundle.main.preferredLocalizations.first,
           let own = Bundle.main.url(forResource: language, withExtension: "lproj") {
            return own
        }
        guard let tool = Bundle.main.executableURL?.resolvingSymlinksInPath() else { return nil }
        let resources = tool.deletingLastPathComponent().deletingLastPathComponent().appending(path: "Resources")
        return pick(in: resources, preferences: preferences)
    }()

    public static let bundle = folder.flatMap { Bundle(url: $0) } ?? .main

    /// Önce `MARASCO_LANG`, sonra uygulamanın ayarlarında seçilen dil, yoksa Mac'in dilleri.
    private static var preferences: [String] {
        let chosen = ProcessInfo.processInfo.environment["MARASCO_LANG"].map { [$0] } ?? []
        let system = CFPreferencesCopyAppValue("AppleLanguages" as CFString, "marasco.app" as CFString) as? [String]
        return chosen + (system ?? [])
    }

    /// Tercihlerin hiçbiri yoksa İngilizce.
    static func pick(in resources: URL, preferences: [String]) -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: resources, includingPropertiesForKeys: nil)) ?? []
        let languages = files.filter { $0.pathExtension == "lproj" }.map { $0.deletingPathExtension().lastPathComponent }
        guard languages.contains("en") else { return nil }
        // Eşleşme yoksa listenin ilki döner.
        let ordered = ["en"] + languages.filter { $0 != "en" }.sorted()
        let language = Bundle.preferredLocalizations(from: ordered, forPreferences: preferences).first ?? "en"
        return resources.appending(path: "\(language).lproj", directoryHint: .isDirectory)
    }
}
