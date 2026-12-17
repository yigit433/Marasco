import Foundation
import Testing
@testable import MarascoCore

final class PresetTests {
    let temp: URL
    let cellar: Cellar
    let fm = FileManager.default

    init() throws {
        temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")
        cellar = Cellar(root: temp.appending(path: "home"))
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        // Sahte Wine: SteamSetup.exe çalıştırılınca Steam'i "kurar"; başka kurulum dosyaları hiçbir şey yapmaz.
        let bin = temp.appending(path: "src/Wine.app/Contents/Resources/wine/bin")
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        let script = """
            #!/bin/sh
            mkdir -p "$WINEPREFIX/dosdevices" "$WINEPREFIX/drive_c"
            case "$*" in *SteamSetup.exe*)
                mkdir -p "$WINEPREFIX/drive_c/Program Files (x86)/Steam"
                touch "$WINEPREFIX/drive_c/Program Files (x86)/Steam/Steam.exe";;
            esac
            """
        try script.write(to: bin.appending(path: "wine"), atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.path + "/wine")
        try fm.createSymbolicLink(atPath: bin.path + "/wineserver", withDestinationPath: "/usr/bin/true")
        try cellar.addEngine(from: temp.appending(path: "src"), name: "sahte")
    }

    deinit { try? FileManager.default.removeItem(at: temp) }

    func installer(_ name: String) throws -> Download {
        let source = temp.appending(path: "kaynak.exe")
        try Data("abc".utf8).write(to: source)
        return Download(name: name, version: "1", size: 3, url: source,
                        sha256: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    @Test func installsSteamAndListsIt() async throws {
        let bottle = try await cellar.createBottle(named: "Steam", engine: "sahte", preset: .steam,
                                                   installer: installer("SteamSetup.exe"), isolated: false)
        #expect(bottle.programs == ["Program Files (x86)/Steam/Steam.exe"])
        #expect(bottle.graphics == nil)
    }

    @Test func removesTheBottleWhenTheInstallerFails() async throws {
        await #expect(throws: MarascoError.componentFailed("SteamSetup.exe", 0)) {
            try await self.cellar.createBottle(named: "Steam", engine: "sahte", preset: .steam,
                                               installer: self.installer("bozuk.exe"), isolated: false)
        }
        #expect(try cellar.bottles().isEmpty)
    }
}
