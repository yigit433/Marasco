import Foundation

/// Şişenin programlara bildirdiği Windows sürümü. Ham değerler winecfg'nin sürüm adlarıdır.
public enum WindowsVersion: String, CaseIterable, Sendable {
    case win11, win10, win81, win7, winxp

    /// Ürün adları çevrilmez.
    public var title: String {
        switch self {
        case .win11: "Windows 11"
        case .win10: "Windows 10"
        case .win81: "Windows 8.1"
        case .win7: "Windows 7"
        case .winxp: "Windows XP"
        }
    }

    /// Wine'ın yazdığı ProductName motora göre değiştiği ("Windows 10 Pro", "Microsoft Windows 10") ve 10 ile 11 aynı
    /// CurrentVersion'ı taşıdığı için sürüm derleme numarasından bulunur.
    init?(build: Int) {
        switch build {
        case 22_000...: self = .win11
        case 10_240...: self = .win10
        case 9_600: self = .win81
        case 7_600, 7_601: self = .win7
        case 2_600: self = .winxp
        default: return nil
        }
    }
}

extension WinePrefix {
    /// Şişenin kayıt defterindeki sürüm; listede olmayan bir sürümse (ör. Vista) nil.
    public func windowsVersion() -> WindowsVersion? {
        guard let registry = try? Data(contentsOf: url.appending(path: "system.reg"), options: .mappedIfSafe),
              let header = registry.range(of: Data(#"[Software\\Microsoft\\Windows NT\\CurrentVersion]"#.utf8)) else { return nil }
        let rest = registry[header.upperBound...]
        let section = rest[..<(rest.range(of: Data("\n[".utf8))?.lowerBound ?? rest.endIndex)]
        let key = "\"CurrentBuild\"=\""
        return String(decoding: section, as: UTF8.self).split(whereSeparator: \.isNewline)
            .first { $0.hasPrefix(key) }
            .flatMap { Int($0.dropFirst(key.count).prefix { $0.isNumber }) }
            .flatMap(WindowsVersion.init(build:))
    }
}

extension Cellar {
    /// Şişenin Windows sürümünü değiştirir. Programlar sürümü açılışta okuduğu için açık olanlar kapatılır.
    public func setWindowsVersion(_ version: WindowsVersion, bottle name: String) throws {
        try stopPrograms(inBottle: name)
        try run(try invocation(program: "winecfg", arguments: ["/v", version.rawValue], bottleName: name))
        // wineserver kayıt defterini diske kapanırken yazar; sürüm oradan okunur.
        try stopPrograms(inBottle: name)
    }
}
