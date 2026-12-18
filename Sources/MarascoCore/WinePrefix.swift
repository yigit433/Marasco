import Foundation

/// Bir Wine prefix'inin Mac dosyalarına açılan bağlantılarını yönetir.
public struct WinePrefix {
    public let url: URL
    private let fm = FileManager.default

    public init(_ url: URL) { self.url = url }

    private var devices: URL { url.appending(path: "dosdevices", directoryHint: .isDirectory) }

    private func device(_ letter: String) -> URL { devices.appending(path: "\(letter):") }

    /// Wine'ın varsayılan olarak açtığı Mac bağlantılarını kapatır.
    ///
    /// Z: tamamen silinmez, yalnızca Wine'ın kendi klasörünü gösterir. Wine, Mono'yu (.NET)
    /// bir sürücü üzerinden bulamazsa kurulum penceresi açıp bekliyor.
    /// `shares`, kullanıcının paylaştığı klasörlerdir; bunlar açık kalır.
    func closeMacAccess(wineRoot: URL, shares: [String: String] = [:]) throws {
        for letter in try drives().keys { try fm.removeItem(at: device(letter)) }
        for letter in try diskLetters() { try fm.removeItem(at: devices.appending(path: "\(letter)::")) }
        try fm.createSymbolicLink(at: device("z"), withDestinationURL: wineRoot)
        for (letter, path) in shares where letter != "z" {
            try fm.createSymbolicLink(atPath: device(letter).path, withDestinationPath: path)
        }

        // Masaüstü, Belgeler vb. bağlantıların yerine şişenin içinde gerçek klasör koy.
        let users = url.appending(path: "drive_c/users", directoryHint: .isDirectory)
        let items = fm.enumerator(at: users, includingPropertiesForKeys: [.isSymbolicLinkKey])
        let links = try (items?.compactMap { $0 as? URL } ?? []).filter {
            try $0.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == true
        }
        let inside = url.resolvingSymlinksInPath().path + "/"
        for link in links where !link.resolvingSymlinksInPath().path.hasPrefix(inside) {
            try fm.removeItem(at: link)
            try fm.createDirectory(at: link, withIntermediateDirectories: false)
        }
    }

    /// C: dışındaki sürücüler ve gösterdikleri klasörler.
    public func drives() throws -> [String: String] {
        guard fm.fileExists(atPath: devices.path) else { return [:] }
        var result: [String: String] = [:]
        for name in try fm.contentsOfDirectory(atPath: devices.path)
        where name.count == 2 && name.hasSuffix(":") && name.lowercased() != "c:" {
            result[String(name.prefix(1))] = try fm.destinationOfSymbolicLink(atPath: devices.appending(path: name).path)
        }
        return result
    }

    /// Kullanıcının paylaştığı klasörler. Z: ve Wine'ın kendi bağladığı Mac diskleri bunlara girmez.
    public func shares() throws -> [String: String] {
        let disks = Set(try diskLetters())
        return try drives().filter { $0.key != "z" && !disks.contains($0.key) }
    }

    /// Yalıtım kapalıyken Wine, Mac'e takılı diskleri sürücü olarak ekler ve yanına "d::" gibi bir aygıt bağlantısı
    /// koyar. Kullanıcının paylaştığı klasörlerde bu bağlantı yoktur.
    private func diskLetters() throws -> [String] {
        guard fm.fileExists(atPath: devices.path) else { return [] }
        return try fm.contentsOfDirectory(atPath: devices.path)
            .filter { $0.count == 3 && $0.hasSuffix("::") && $0.lowercased() != "c::" }
            .map { String($0.prefix(1)) }
    }

    /// Klasörü boştaki ilk sürücü harfiyle paylaşır ve harfi döndürür.
    @discardableResult
    public func share(_ folder: URL) throws -> String {
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw MarascoError.notFound(folder.path)
        }
        let path = folder.standardizedFileURL.path
        let current = try drives()
        if let existing = current.first(where: { $0.value == path })?.key { return existing }
        guard let letter = "defghijklmnopqrstuvwxy".map(String.init).first(where: { current[$0] == nil }) else {
            throw MarascoError.noFreeDrive
        }
        try fm.createSymbolicLink(atPath: device(letter).path, withDestinationPath: path)
        return letter
    }

    /// Paylaşımı kaldırır; Mac'teki klasöre dokunmaz. C: ve Z: Wine'a aittir.
    public func unshare(_ letter: String) throws {
        let letter = letter.lowercased().replacingOccurrences(of: ":", with: "")
        guard letter != "z", try drives()[letter] != nil else { throw MarascoError.notFound(letter) }
        try fm.removeItem(at: device(letter))
    }
}
