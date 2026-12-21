import Foundation
import Testing
@testable import MarascoCore

final class ComponentTests {
    let temp: URL
    let cellar: Cellar
    let fm = FileManager.default

    init() throws {
        temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")
        cellar = Cellar(root: temp.appending(path: "home"))
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: temp) }

    /// Şişeyi oluşturan, ama verilen kurulum dosyasını çalıştırınca C:'ye yarım bir dosya bırakıp hata veren sahte Wine.
    func addFailingEngine() throws {
        let bin = temp.appending(path: "src/Wine.app/Contents/Resources/wine/bin")
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        let script = """
            #!/bin/sh
            mkdir -p "$WINEPREFIX/dosdevices" "$WINEPREFIX/drive_c"
            case "$*" in *kurulum.exe*) echo yarım > "$WINEPREFIX/drive_c/yarim.dll"; exit 5;; esac
            """
        try script.write(to: bin.appending(path: "wine"), atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.path + "/wine")
        try fm.createSymbolicLink(atPath: bin.path + "/wineserver", withDestinationPath: "/usr/bin/true")
        try cellar.addEngine(from: temp.appending(path: "src"), name: "sahte")
    }

    @Test func undoesAFailedInstall() async throws {
        try addFailingEngine()
        let bottle = try cellar.createBottle(named: "Oyun", engine: "sahte")
        try cellar.setIsolated(false, bottle: "Oyun")  // Sahte wine bir betik; sandbox /bin/sh'ı çalıştırmaz.
        let source = temp.appending(path: "kaynak.exe")
        try Data("abc".utf8).write(to: source)
        let download = Download(name: "kurulum.exe", version: "1", size: 3, url: source,
                                sha256: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        // Önbellekte bozuk bir kopya varsa yeniden indirilir.
        try fm.createDirectory(at: cellar.componentCache, withIntermediateDirectories: true)
        try Data("bozuk".utf8).write(to: cellar.componentCache.appending(path: "kurulum.exe"))

        await #expect(throws: MarascoError.componentFailed("kurulum.exe", 5)) {
            try await self.cellar.installComponent(.directx, bottle: "Oyun", downloads: [download])
        }
        #expect(!fm.fileExists(atPath: cellar.prefix(of: bottle).appending(path: "drive_c/yarim.dll").path))
        #expect(try cellar.snapshots(of: "Oyun").isEmpty)
        #expect(try cellar.bottle(named: "Oyun").components == nil)
        #expect(try Data(contentsOf: cellar.componentCache.appending(path: "kurulum.exe")) == Data("abc".utf8))
    }

    @Test func findsWineMonoInTheUninstallerList() {
        let list = """
            {844FFFE4-801E-5614-B230-1A47C6191569}|||Wine Mono Windows Support
            {11111111-2222-3333-4444-555555555555}|||Wine Mono Runtime
            {844FFFE4-801E-5614-B230-1A47C6191569}|||Wine Mono
            {AAAAAAAA-2222-3333-4444-555555555555}|||Microsoft Visual C++ 2022 X64 Minimum Runtime
            """
        #expect(ComponentSession.monoInstallers(in: list)
                == ["{844FFFE4-801E-5614-B230-1A47C6191569}", "{11111111-2222-3333-4444-555555555555}"])
    }

    @Test func pinsEveryWineDistributor() {
        for distributor in WineDistributor.allCases {
            let download = distributor.download
            #expect(download.sha256.count == 64 && download.sha256.allSatisfy(\.isHexDigit))
            #expect(download.url.scheme == "https" && download.url.host() == "github.com")
            #expect(download.size > 0)
        }
        #expect(WineDistributor.recommended == .marasco)
    }

    @Test func recognisesAWineAddedFromItsArchive() {
        let added = [Engine(name: "marasco-wine-\(WineDistributor.marasco.download.version)-x86_64", winePath: "wine/bin/wine")]
        #expect(WineDistributor.marasco.isInstalled(in: added))
        #expect(!WineDistributor.gcenx.isInstalled(in: added))
        #expect(WineDistributor.gcenx.isInstalled(in: [Engine(name: "wine-11.23", winePath: "wine/bin/wine")]))
    }

    @Test func pinsEveryDownload() {
        for component in Component.allCases {
            #expect(!component.downloads.isEmpty)
            for download in component.downloads {
                #expect(download.sha256.count == 64)
                #expect(download.url.scheme == "https")
                #expect(["download.microsoft.com", "download.visualstudio.microsoft.com"].contains(download.url.host()))
            }
        }
    }
}
