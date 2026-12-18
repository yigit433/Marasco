import Foundation
import Testing
@testable import MarascoCore

final class SnapshotTests {
    let temp: URL
    let cellar: Cellar
    let fm = FileManager.default

    init() throws {
        temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")
        cellar = Cellar(root: temp.appending(path: "home"))
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: temp) }

    /// Kurulumu yapmayan, yalnızca prefix'i oluşturan sahte Wine.
    func addEngine(_ name: String) throws {
        let bin = temp.appending(path: "src-\(name)/Wine.app/Contents/Resources/wine/bin")
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        try "#!/bin/sh\nmkdir -p \"$WINEPREFIX/dosdevices\"\n".write(to: bin.appending(path: "wine"), atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.path + "/wine")
        try fm.createSymbolicLink(atPath: bin.path + "/wineserver", withDestinationPath: "/usr/bin/true")
        try cellar.addEngine(from: temp.appending(path: "src-\(name)"), name: name)
    }

    func file(_ bottle: Bottle, _ name: String) -> URL {
        cellar.prefix(of: bottle).appending(path: "drive_c/\(name)")
    }

    @Test func restoresTheSavedBottle() throws {
        try addEngine("eski")
        try addEngine("yeni")
        let bottle = try cellar.createBottle(named: "Oyun", engine: "eski")
        try fm.createDirectory(at: file(bottle, ""), withIntermediateDirectories: true)
        try "önce".write(to: file(bottle, "kayit.txt"), atomically: true, encoding: .utf8)

        let snapshot = try cellar.takeSnapshot(of: "Oyun", label: "  Kurulumdan önce ", now: Date(timeIntervalSince1970: 0))
        #expect(snapshot.label == "Kurulumdan önce")
        #expect(try cellar.snapshots(of: "Oyun") == [snapshot])

        // Kurulum şişeyi değiştirir, kullanıcı da şişeyi yeniden adlandırır.
        try "sonra".write(to: file(bottle, "kayit.txt"), atomically: true, encoding: .utf8)
        try "yeni".write(to: file(bottle, "kurulan.exe"), atomically: true, encoding: .utf8)
        try cellar.setGraphics(nil, bottle: "Oyun")
        var changed = try cellar.bottle(named: "Oyun")
        changed.engine = "yeni"
        try cellar.save(changed, to: cellar.bottlesDir.appending(path: "Oyun/bottle.json"))
        try cellar.renameBottle(named: "Oyun", to: "Oyunlarım")

        try cellar.restoreSnapshot(snapshot.id, bottle: "Oyun")
        #expect(try String(contentsOf: file(bottle, "kayit.txt"), encoding: .utf8) == "önce")
        #expect(!fm.fileExists(atPath: file(bottle, "kurulan.exe").path))
        let restored = try cellar.bottle(named: "Oyun")
        #expect(restored.engine == "eski")
        #expect(restored.displayName == "Oyunlarım")
        // Görüntü yerinde kalır ve sonraki değişiklikler onu etkilemez.
        try "üçüncü".write(to: file(bottle, "kayit.txt"), atomically: true, encoding: .utf8)
        try cellar.restoreSnapshot(snapshot.id, bottle: "Oyun")
        #expect(try String(contentsOf: file(bottle, "kayit.txt"), encoding: .utf8) == "önce")
        #expect(try fm.contentsOfDirectory(atPath: cellar.bottlesDir.appending(path: "Oyun").path).sorted() == ["Snapshots", "bottle.json", "prefix"])
    }

    @Test func listsNewestFirstAndDeletes() throws {
        try addEngine("motor")
        try cellar.createBottle(named: "b", engine: "motor")
        let first = try cellar.takeSnapshot(of: "b", now: Date(timeIntervalSince1970: 0))
        let same = try cellar.takeSnapshot(of: "b", label: " ", now: Date(timeIntervalSince1970: 0))
        let later = try cellar.takeSnapshot(of: "b", now: Date(timeIntervalSince1970: 60))
        #expect(same.id == first.id + "-2" && same.label == nil)
        #expect(try cellar.snapshots(of: "b").map(\.id) == [later.id, same.id, first.id])

        try cellar.deleteSnapshot(same.id, bottle: "b")
        #expect(try cellar.snapshots(of: "b").map(\.id) == [later.id, first.id])
        #expect(throws: MarascoError.notFound(same.id)) { try cellar.deleteSnapshot(same.id, bottle: "b") }
        #expect(throws: MarascoError.notFound("yok")) { try cellar.restoreSnapshot("yok", bottle: "b") }
        // Yol olarak yorumlanabilecek bir ad başka bir klasöre ulaşamaz.
        #expect(throws: MarascoError.notFound("../b")) { try cellar.deleteSnapshot("../b", bottle: "b") }
    }

    @Test func keepsTheBottleWhenTheEngineIsGone() throws {
        try addEngine("eski")
        try addEngine("yeni")
        let bottle = try cellar.createBottle(named: "b", engine: "eski")
        try cellar.setIsolated(false, bottle: "b")  // Sahte wine bir betik; sandbox /bin/sh'ı çalıştırmaz.
        let snapshot = try cellar.takeSnapshot(of: "b")
        try cellar.setEngine("yeni", bottle: "b")
        try fm.removeItem(at: cellar.root.appending(path: "Engines/eski"))
        try fm.createDirectory(at: file(bottle, ""), withIntermediateDirectories: true)
        try "şimdi".write(to: file(bottle, "kayit.txt"), atomically: true, encoding: .utf8)

        #expect(throws: MarascoError.notFound("eski")) { try cellar.restoreSnapshot(snapshot.id, bottle: "b") }
        #expect(try cellar.bottle(named: "b").engine == "yeni")
        #expect(try String(contentsOf: file(bottle, "kayit.txt"), encoding: .utf8) == "şimdi")
    }
}
