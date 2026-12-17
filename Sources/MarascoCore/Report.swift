import Foundation

/// Paylaşılacak metinden kişisel bilgileri ve erişim anahtarlarını siler.
public struct Redactor: Sendable {
    let home: String
    let names: [String]

    public init(home: String = NSHomeDirectory(), names: [String] = [NSUserName(), NSFullUserName()]) {
        self.home = home
        // Çok kısa adlar sıradan sözcüklerin içinde de geçer.
        self.names = names.filter { $0.count >= 3 }
    }

    private static let rules: [(NSRegularExpression, String)] = [
        // JSON Web Token ve Epic'in "eg1~" anahtarları.
        (#"eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*"#, "<token>"),
        (#"eg1~[^\s"'&,;]+"#, "<token>"),
        (#"(?i)\b(bearer|basic)\s+[A-Za-z0-9._~+/=-]{8,}"#, "$1 <token>"),
        // anahtar=değer, "anahtar": "değer" ve adres parametreleri.
        (#"(?i)(\b(?:access_?token|refresh_?token|id_?token|token|password|passwd|pwd|secret|client_?secret|api_?key|apikey|authorization|cookie|session_?id|exchange_?code|auth_?code|code)\b["']?\s*[:=]\s*["']?)[^\s"'&,;]+"#, "$1<hidden>"),
        (#"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#, "<e-mail>"),
    ].map { (try! NSRegularExpression(pattern: $0.0), $0.1) }

    public func clean(_ text: String) -> String {
        var result = home.count > 1 ? text.replacingOccurrences(of: home, with: "~") : text
        for (rule, template) in Self.rules {
            result = rule.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: template)
        }
        for name in names {
            result = result.replacingOccurrences(of: name, with: "<user>", options: .caseInsensitive)
        }
        return result
    }
}

/// Sorun raporu: sistem, şişe ve son günlükler tek metinde. Rapor geliştiriciler için hep İngilizcedir.
extension Cellar {
    /// "Günlükle Çalıştır"da Wine'ın yazdıkları: hatalar, yakalanan istisnalar ve yüklenen DLL'ler.
    public static let loggingDebug = "err+all,warn+seh,+loaddll"

    /// Programın son günlüklü çalışmasının çıktısı. Şişenin dışında durur; yalıtımlı programlar onu değiştiremez.
    public func logFile(for program: URL, bottle name: String) -> URL {
        bottlesDir.appending(path: name).appending(path: "Logs", directoryHint: .isDirectory)
            .appending(path: program.deletingPathExtension().lastPathComponent + ".log")
    }

    public func problemReport(bottle name: String, appVersion: String, now: Date = Date(),
                              redactor: Redactor = Redactor()) throws -> String {
        let bottle = try bottle(named: name)
        let prefix = prefix(of: bottle)
        let system = ProcessInfo.processInfo.operatingSystemVersion
        var lines = [
            "Marasco problem report, \(now.ISO8601Format())",
            "Marasco \(appVersion)",
            "macOS \(system.majorVersion).\(system.minorVersion).\(system.patchVersion), "
                + (Host.isAppleSilicon ? "Apple silicon, Rosetta \(Host.isRosettaInstalled ? "installed" : "missing")" : "Intel"),
            "",
            "Bottle: \(bottle.displayName)",
            "Engine: \(bottle.engine)" + ((try? engine(named: bottle.engine)) == nil ? " (missing)" : ""),
            "Graphics: \(bottle.graphics?.rawValue ?? "wine")",
            "Isolated: \(bottle.isIsolated ? "yes" : "no"), internet: \(bottle.isOffline ? "off" : "on")",
        ]
        lines += bottle.environment.sorted { $0.key < $1.key }.map { "Environment: \($0.key)=\($0.value)" }
        lines += (try? WinePrefix(prefix).drives())?.sorted { $0.key < $1.key }.map { "Drive \($0.key.uppercased()): \($0.value)" } ?? []
        lines += (bottle.programs ?? []).map { "Program: \($0)" }

        let logs = bottlesDir.appending(path: name).appending(path: "Logs", directoryHint: .isDirectory)
        for file in recentFiles(in: [logs], extensions: ["log"], since: .distantPast, limit: 5) {
            lines += ["", "== Wine log: \(file.lastPathComponent), \(modified(file).ISO8601Format())", tail(of: file, bytes: 300_000)]
        }
        // Programların kendi günlükleri, son bir günde değişenlerden.
        let drive = prefix.appending(path: "drive_c", directoryHint: .isDirectory).resolvingSymlinksInPath()
        let users = (try? fm.contentsOfDirectory(at: drive.appending(path: "users"), includingPropertiesForKeys: nil)) ?? []
        var places = [drive.appending(path: "ProgramData")]
        for user in users {
            for folder in ["AppData/Local", "AppData/Roaming", "AppData/LocalLow"] { places.append(user.appending(path: folder)) }
        }
        // Şişenin dışındaki programların klasörleri, örneğin İndirilenler, taranmaz.
        places += listedPrograms(of: bottle).map { $0.url.deletingLastPathComponent() }
            .filter { $0.resolvingSymlinksInPath().path.hasPrefix(drive.path + "/") }
        for file in recentFiles(in: places, extensions: ["log", "txt"], since: now.addingTimeInterval(-86_400), limit: 10) {
            let real = file.resolvingSymlinksInPath().path
            let path = real.hasPrefix(drive.path + "/") ? "C:" + real.dropFirst(drive.path.count) : real
            lines += ["", "== Program log: \(path), \(modified(file).ISO8601Format())", tail(of: file, bytes: 100_000)]
        }
        return redactor.clean(lines.joined(separator: "\n")) + "\n"
    }

    private func modified(_ file: URL) -> Date {
        (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    /// En yenisi önce. Klasörlerin içine de bakar.
    private func recentFiles(in folders: [URL], extensions: Set<String>, since: Date, limit: Int) -> [URL] {
        var found: [URL: Date] = [:]
        for folder in folders {
            let items = fm.enumerator(at: folder, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey],
                                      options: [.skipsHiddenFiles])
            while let file = items?.nextObject() as? URL {
                guard extensions.contains(file.pathExtension.lowercased()),
                      let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]),
                      values.isRegularFile == true, (values.fileSize ?? 0) > 0,
                      let date = values.contentModificationDate, date >= since else { continue }
                found[file.resolvingSymlinksInPath()] = date
            }
        }
        return found.sorted { $0.value > $1.value }.prefix(limit).map(\.key)
    }

    /// Dosyanın son kısmı. Windows günlükleri UTF-16 da olabilir.
    private func tail(of file: URL, bytes: Int) -> String {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return "(cannot be read)" }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let start = size > UInt64(bytes) ? size - UInt64(bytes) : 0
        var head = Data()
        if start > 0 { try? handle.seek(toOffset: 0); head = (try? handle.read(upToCount: 2)) ?? Data() }
        try? handle.seek(toOffset: start)
        var data = (try? handle.readToEnd()) ?? Data()
        if start == 0 { head = data.prefix(2) }
        let utf16 = head.starts(with: [0xFF, 0xFE])
        if utf16 && start % 2 == 1 { data = data.dropFirst() }
        var text = (utf16 ? String(data: data, encoding: .utf16LittleEndian) : nil) ?? String(decoding: data, as: UTF8.self)
        if start > 0, let newline = text.firstIndex(of: "\n") { text = "…" + text[text.index(after: newline)...] }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
