import Darwin
import Foundation

/// Bir şişenin kaydedilmiş hâli.
public struct Snapshot: Codable, Equatable, Identifiable, Sendable {
    /// Tarihten oluşur, örneğin 20261217-153012; sıralanabilir ve komut satırında yazılabilir.
    public let id: String
    public let created: Date
    public let label: String?
}

/// Şişeyi bir kurulumdan ya da güncellemeden önce kaydeder ve geri yükler.
///
/// Görüntüler APFS kopyalarıdır (clonefile): neredeyse anında alınır ve şişe değişene kadar yer kaplamaz. Şişenin
/// `prefix` klasörünün dışında, `Snapshots` altında durur; yalıtımlı programlar onlara yazamaz.
extension Cellar {
    private func snapshotsDir(of bottle: String) -> URL {
        bottlesDir.appending(path: bottle).appending(path: "Snapshots", directoryHint: .isDirectory)
    }

    /// En yenisi önce.
    public func snapshots(of bottleName: String) throws -> [Snapshot] {
        _ = try bottle(named: bottleName)
        let folder = snapshotsDir(of: bottleName)
        guard fm.fileExists(atPath: folder.path) else { return [] }
        return try fm.contentsOfDirectory(atPath: folder.path)
            .filter { !$0.hasPrefix(".") }
            .compactMap { id -> Snapshot? in
                // snapshot.json en son yazılır; yoksa görüntü yarım kalmıştır.
                let manifest = folder.appending(path: id).appending(path: "snapshot.json")
                guard let data = try? Data(contentsOf: manifest) else { return nil }
                return try Self.decoder.decode(Snapshot.self, from: data)
            }
            .sorted { $0.id > $1.id }
    }

    /// Şişedeki açık programları kapatır, çünkü Wine kayıt defterini ancak kapanırken diske yazar.
    @discardableResult
    public func takeSnapshot(of bottleName: String, label: String? = nil, now: Date = Date()) throws -> Snapshot {
        let bottle = try bottle(named: bottleName)
        try stop(backend(for: try engine(named: bottle.engine)), prefix: prefix(of: bottle))
        let label = label?.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = snapshotsDir(of: bottleName)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        var id = formatter.string(from: now), number = 2
        while fm.fileExists(atPath: folder.appending(path: id).path) { (id, number) = ("\(formatter.string(from: now))-\(number)", number + 1) }

        let snapshot = Snapshot(id: id, created: now, label: label?.isEmpty == false ? label : nil)
        let target = folder.appending(path: id, directoryHint: .isDirectory)
        let source = bottlesDir.appending(path: bottleName, directoryHint: .isDirectory)
        do {
            try fm.createDirectory(at: target, withIntermediateDirectories: false)
            for item in Self.savedItems where fm.fileExists(atPath: source.appending(path: item).path) {
                try clone(source.appending(path: item), to: target.appending(path: item))
            }
            try Self.encoder.encode(snapshot).write(to: target.appending(path: "snapshot.json"), options: .atomic)
        } catch {
            try? fm.removeItem(at: target)
            throw error
        }
        return snapshot
    }

    /// Şişeyi görüntüdeki hâline döndürür; görüntü silinmez. Şişenin adı korunur. Bir adım başarısız olursa şişe
    /// olduğu gibi kalır.
    public func restoreSnapshot(_ id: String, bottle bottleName: String) throws {
        let current = try bottle(named: bottleName)
        guard try snapshots(of: bottleName).contains(where: { $0.id == id }) else { throw MarascoError.notFound(id) }
        let saved = snapshotsDir(of: bottleName).appending(path: id, directoryHint: .isDirectory)
        var restored: Bottle = try JSONDecoder().decode(Bottle.self, from: Data(contentsOf: saved.appending(path: "bottle.json")))
        // Görüntüdeki motor sonradan silinmiş olabilir.
        _ = try engine(named: restored.engine)
        restored.title = current.title

        try stop(backend(for: try engine(named: current.engine)), prefix: prefix(of: current))
        let directory = bottlesDir.appending(path: bottleName, directoryHint: .isDirectory)
        let aside = directory.appending(path: ".restore-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: aside, withIntermediateDirectories: false)
        var moved: [String] = []
        do {
            for item in Self.savedItems where fm.fileExists(atPath: directory.appending(path: item).path) {
                try fm.moveItem(at: directory.appending(path: item), to: aside.appending(path: item))
                moved.append(item)
            }
            for item in Self.savedItems where item != "bottle.json" && fm.fileExists(atPath: saved.appending(path: item).path) {
                try clone(saved.appending(path: item), to: directory.appending(path: item))
            }
            try save(restored, to: directory.appending(path: "bottle.json"))
        } catch {
            for item in Self.savedItems where moved.contains(item) {
                try? fm.removeItem(at: directory.appending(path: item))
                try? fm.moveItem(at: aside.appending(path: item), to: directory.appending(path: item))
            }
            try? fm.removeItem(at: aside)
            throw error
        }
        try? fm.removeItem(at: aside)
    }

    public func deleteSnapshot(_ id: String, bottle bottleName: String) throws {
        guard try snapshots(of: bottleName).contains(where: { $0.id == id }) else { throw MarascoError.notFound(id) }
        try fm.removeItem(at: snapshotsDir(of: bottleName).appending(path: id))
    }

    /// Kaydedilen parçalar: Windows ortamı, ayarlar ve programlara verilen simgeler.
    private static let savedItems = ["prefix", "bottle.json", "Icons"]

    /// APFS'de dosyaları kopyalamadan paylaşır; desteklemeyen disklerde normal kopyalar.
    private func clone(_ source: URL, to target: URL) throws {
        if clonefile(source.path, target.path, UInt32(CLONE_NOFOLLOW)) == 0 { return }
        guard errno == ENOTSUP || errno == EXDEV else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        try fm.copyItem(at: source, to: target)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
