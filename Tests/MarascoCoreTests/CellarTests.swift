import Foundation
import Testing
@testable import MarascoCore

/// Gerçek Wine yerine aldığı argümanları prefix'e yazan bir betik kullanır.
final class CellarTests {
    let temp: URL
    let cellar: Cellar

    init() throws {
        temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")
        cellar = Cellar(root: temp.appending(path: "home"))
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: temp) }

    func fakeEngine(exitCode: Int = 0) throws -> URL {
        let source = temp.appending(path: "src-\(UUID().uuidString)")
        let bin = source.appending(path: "Wine.app/Contents/Resources/wine/bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let wine = bin.appending(path: "wine")
        try "#!/bin/sh\nmkdir -p \"$WINEPREFIX/dosdevices\"\necho \"$@\" > \"$WINEPREFIX/log\"\nexit \(exitCode)\n".write(to: wine, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: wine.path)
        try FileManager.default.createSymbolicLink(atPath: bin.path + "/wineserver", withDestinationPath: "/usr/bin/true")
        return source
    }

    @Test func keepsUsingLegacyFolder() throws {
        let fm = FileManager.default
        func root() -> String { Cellar.standard(environment: [:], support: temp).root.lastPathComponent }
        #expect(root() == "Marasco")
        try fm.createDirectory(at: temp.appending(path: "Mahzen"), withIntermediateDirectories: true)
        #expect(root() == "Mahzen")
        try fm.createDirectory(at: temp.appending(path: "Marasco"), withIntermediateDirectories: true)
        #expect(root() == "Marasco")
    }

    @Test func listsTheOtherBottlesWhenOneCannotBeRead() throws {
        let fm = FileManager.default
        try cellar.addEngine(from: fakeEngine(), name: "test")
        try cellar.createBottle(named: "iyi", engine: "test")
        let other = cellar.root.appending(path: "Bottles/yeni")
        try fm.createDirectory(at: other, withIntermediateDirectories: true)
        // Daha yeni bir sürümün yazdığı, bu sürümün tanımadığı bir değer.
        let text = #"{"name": "yeni", "engine": "test", "environment": {}, "graphics": "gelecek"}"#
        try text.write(to: other.appending(path: "bottle.json"), atomically: true, encoding: .utf8)
        #expect(try cellar.bottles().map(\.name) == ["iyi"])
        #expect(try String(contentsOf: other.appending(path: "bottle.json"), encoding: .utf8) == text)
    }

    @Test func createsBottleFromFolderEngine() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        let bottle = try cellar.createBottle(named: "Oyun Şişesi", engine: "test")
        #expect(try cellar.bottles() == [bottle])
        let log = try String(contentsOf: cellar.prefix(of: bottle).appending(path: "log"), encoding: .utf8)
        #expect(log == "wineboot --init\n")
    }

    @Test func isolatesNewBottles() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        let bottle = try cellar.createBottle(named: "b", engine: "test")
        let prefix = WinePrefix(cellar.prefix(of: bottle))
        func executable() throws -> String {
            try cellar.invocation(program: "winecfg", arguments: [], bottleName: "b").executable.lastPathComponent
        }
        #expect(bottle.isIsolated)
        #expect(try executable() == "sandbox-exec")
        try cellar.setIsolated(false, bottle: "b")
        #expect(try executable() == "wine")

        // Bütün diski gösteren bağlantılar yalıtım açılınca kalkar, paylaşılan klasör kalır.
        try prefix.share(temp)
        try prefix.share(URL(fileURLWithPath: "/"))
        try cellar.setIsolated(true, bottle: "b")
        #expect(try prefix.drives().filter { $0.key != "z" } == ["d": temp.path])

        // Ayarı bilmeyen sürümlerin şişeleri olduğu gibi çalışmaya devam eder.
        let old = try JSONDecoder().decode(Bottle.self, from: Data(#"{"name":"b","engine":"e","environment":{}}"#.utf8))
        #expect(!old.isIsolated)
    }

    @Test func renamesWithoutMovingTheBottle() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        let old = try cellar.createBottle(named: "Eski", engine: "test")
        try cellar.renameBottle(named: "Eski", to: " Yeni ")
        let renamed = try cellar.bottle(titled: "Yeni")
        #expect(renamed.displayName == "Yeni")
        #expect(cellar.prefix(of: renamed) == cellar.prefix(of: old))
        #expect(try cellar.invocation(program: "a.exe", arguments: [], bottleName: "Eski").arguments.last == "a.exe")

        // Boşalan ad yeni bir şişeye verilebilir; klasörler karışmaz.
        let second = try cellar.createBottle(named: "Eski", engine: "test")
        #expect(second.name == "Eski 2" && second.displayName == "Eski")
        #expect(try cellar.bottle(titled: "Eski").name == "Eski 2")
        #expect(throws: MarascoError.alreadyExists("Yeni")) { try cellar.renameBottle(named: "Eski 2", to: "Yeni") }
        #expect(throws: MarascoError.alreadyExists("Yeni")) { try cellar.createBottle(named: "Yeni", engine: "test") }
        #expect(throws: MarascoError.invalidName("")) { try cellar.renameBottle(named: "Eski", to: "  ") }
    }

    @Test func switchesEngineAndKeepsShares() throws {
        let fm = FileManager.default
        try cellar.addEngine(from: fakeEngine(), name: "eski")
        try cellar.addEngine(from: fakeEngine(), name: "yeni")
        let bottle = try cellar.createBottle(named: "b", engine: "eski")
        try cellar.setIsolated(false, bottle: "b")  // Sahte wine bir betik; sandbox /bin/sh'ı çalıştırmaz.
        let url = cellar.prefix(of: bottle), prefix = WinePrefix(url)
        let shared = temp.appending(path: "ortak")
        try fm.createDirectory(at: shared, withIntermediateDirectories: true)
        try prefix.share(shared)
        // Wine'ın güncellemede yeniden açabileceği bağlantı.
        let user = url.appending(path: "drive_c/users/ben")
        try fm.createDirectory(at: user, withIntermediateDirectories: true)
        try fm.createSymbolicLink(at: user.appending(path: "Documents"), withDestinationURL: shared)

        try cellar.setEngine("yeni", bottle: "b")
        #expect(try cellar.bottle(named: "b").engine == "yeni")
        // --restart olmadan Wine, şişenin "Run" kayıtlarındaki programları da başlatır.
        #expect(try String(contentsOf: url.appending(path: "log"), encoding: .utf8) == "wineboot --update --restart\n")
        let drives = try prefix.drives()
        #expect(drives["d"] == shared.standardizedFileURL.path)
        #expect(drives["z"]?.contains("/Engines/yeni/") == true)
        #expect(throws: (any Error).self) { try fm.destinationOfSymbolicLink(atPath: user.path + "/Documents") }
        #expect(try fm.contentsOfDirectory(atPath: url.deletingLastPathComponent().path).sorted() == ["bottle.json", "prefix"])
    }

    @Test func isolationKeepsOnlyUserShares() throws {
        let fm = FileManager.default
        try cellar.addEngine(from: fakeEngine(), name: "motor")
        let bottle = try cellar.createBottle(named: "b", engine: "motor")
        try cellar.setIsolated(false, bottle: "b")
        let url = cellar.prefix(of: bottle), prefix = WinePrefix(url)
        let shared = temp.appending(path: "ortak")
        try fm.createDirectory(at: shared, withIntermediateDirectories: true)
        try prefix.share(shared)
        // Yalıtım kapalıyken Wine'ın bağladığı bir Mac diski.
        try fm.createSymbolicLink(atPath: url.path + "/dosdevices/e:", withDestinationPath: "/Volumes/Disk")
        try fm.createSymbolicLink(atPath: url.path + "/dosdevices/e::", withDestinationPath: "/dev/rdisk9s1")
        #expect(try prefix.shares() == ["d": shared.standardizedFileURL.path])

        try cellar.setIsolated(true, bottle: "b")
        #expect(try prefix.drives().filter { $0.key != "z" } == ["d": shared.standardizedFileURL.path])
        #expect((try? fm.destinationOfSymbolicLink(atPath: url.path + "/dosdevices/e::")) == nil)
    }

    @Test func turnsTheInternetOffOnlyWhenIsolated() throws {
        try cellar.addEngine(from: fakeEngine(), name: "motor")
        try cellar.createBottle(named: "b", engine: "motor")
        try cellar.setOnline(false, bottle: "b")
        #expect(try cellar.bottle(named: "b").isOffline)
        try cellar.setIsolated(false, bottle: "b")
        #expect(try !cellar.bottle(named: "b").isOffline)
        #expect(throws: MarascoError.needsIsolation("b")) { try cellar.setOnline(false, bottle: "b") }
        try cellar.setIsolated(true, bottle: "b")
        try cellar.setOnline(true, bottle: "b")
        #expect(try !cellar.bottle(named: "b").isOffline)
        #expect(try cellar.bottle(named: "b").offline == nil)
    }

    @Test func restoresBottleWhenSwitchingFails() throws {
        try cellar.addEngine(from: fakeEngine(), name: "eski")
        try cellar.addEngine(from: fakeEngine(exitCode: 3), name: "bozuk")
        let bottle = try cellar.createBottle(named: "b", engine: "eski")
        let url = cellar.prefix(of: bottle)
        try cellar.setIsolated(false, bottle: "b")  // Sahte wine bir betik; sandbox /bin/sh'ı çalıştırmaz.
        let before = try WinePrefix(url).drives()
        #expect(throws: MarascoError.commandFailed("wine", 3)) { try cellar.setEngine("bozuk", bottle: "b") }
        #expect(throws: MarascoError.notFound("yok")) { try cellar.setEngine("yok", bottle: "b") }
        #expect(try cellar.bottle(named: "b").engine == bottle.engine)
        #expect(try WinePrefix(url).drives() == before)
        #expect(try String(contentsOf: url.appending(path: "log"), encoding: .utf8) == "wineboot --init\n")
        #expect(try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path).sorted() == ["bottle.json", "prefix"])
    }

    @Test func copiesProgramFolder() throws {
        let fm = FileManager.default
        try cellar.addEngine(from: fakeEngine(), name: "test")
        try cellar.createBottle(named: "b", engine: "test")
        let source = temp.appending(path: "Defter")
        try fm.createDirectory(at: source.appending(path: "veri"), withIntermediateDirectories: true)
        #expect(throws: MarascoError.noProgramInFolder("Defter")) { try cellar.addProgramFolder(source, bottle: "b") }
        try "MZ".write(to: source.appending(path: "defter.exe"), atomically: true, encoding: .utf8)
        try "x".write(to: source.appending(path: "veri/a.txt"), atomically: true, encoding: .utf8)

        let added = try cellar.addProgramFolder(source, bottle: "b")
        #expect(added.map(\.lastPathComponent) == ["defter.exe"])
        let files = cellar.prefix(of: try cellar.bottle(named: "b")).appending(path: "drive_c/Program Files")
        #expect(fm.fileExists(atPath: files.appending(path: "Defter/veri/a.txt").path))
        #expect(try fm.contentsOfDirectory(atPath: files.path) == ["Defter"])
        #expect(try cellar.programs(inBottle: "b").map(\.lastPathComponent) == ["defter.exe"])
        #expect(fm.fileExists(atPath: source.path))
        #expect(throws: MarascoError.alreadyExists("Defter")) { try cellar.addProgramFolder(source, bottle: "b") }
        // Şişeyi içeren klasör kendi içine kopyalanmaz.
        #expect(throws: MarascoError.self) { try cellar.addProgramFolder(temp, bottle: "b") }
    }

    @Test func closesMacAccessAndSharesOnRequest() throws {
        let fm = FileManager.default
        let mac = temp.appending(path: "mac")
        let url = temp.appending(path: "prefix")
        let user = url.appending(path: "drive_c/users/ben")
        try fm.createDirectory(at: mac, withIntermediateDirectories: true)
        try "x".write(to: mac.appending(path: "dosya"), atomically: true, encoding: .utf8)
        try fm.createDirectory(at: url.appending(path: "dosdevices"), withIntermediateDirectories: true)
        try fm.createDirectory(at: user, withIntermediateDirectories: true)
        try fm.createSymbolicLink(atPath: url.path + "/dosdevices/c:", withDestinationPath: "../drive_c")
        try fm.createSymbolicLink(atPath: url.path + "/dosdevices/z:", withDestinationPath: "/")
        try fm.createSymbolicLink(at: user.appending(path: "Documents"), withDestinationURL: mac)
        try fm.createSymbolicLink(atPath: user.path + "/ic", withDestinationPath: "../ben")

        let prefix = WinePrefix(url)
        try prefix.closeMacAccess(wineRoot: URL(fileURLWithPath: "/motor"))
        #expect(try prefix.drives() == ["z": "/motor"])
        #expect(try fm.contentsOfDirectory(atPath: user.path + "/Documents").isEmpty)
        #expect(try fm.destinationOfSymbolicLink(atPath: user.path + "/ic") == "../ben")  // iç bağlantı kalır
        #expect(try fm.destinationOfSymbolicLink(atPath: url.path + "/dosdevices/c:") == "../drive_c")

        #expect(try prefix.share(mac) == "d")
        #expect(try prefix.share(mac) == "d")
        #expect(throws: MarascoError.notFound("z")) { try prefix.unshare("Z:") }
        try prefix.unshare("D:")
        #expect(try prefix.drives() == ["z": "/motor"])
        #expect(fm.fileExists(atPath: mac.path + "/dosya"))  // Mac dosyaları silinmez
    }

    @Test func usesBundledGraphicsOnlyWithItsEngine() throws {
        let fm = FileManager.default
        func engine(_ name: String, dxmt: Bool) throws {
            let source = try fakeEngine(), root = source.appending(path: "Wine.app/Contents/Resources/wine")
            let folders = ["lib/wine/x86_64-windows", "lib/wine/i386-windows"] + (dxmt ? ["share/dxmt/x64", "share/dxmt/x32"] : [])
            for folder in folders {
                try fm.createDirectory(at: root.appending(path: folder), withIntermediateDirectories: true)
                for dll in Graphics.dxmt.dlls {
                    try Data((folder.hasPrefix("share") ? "dxmt" : name).utf8).write(to: root.appending(path: "\(folder)/\(dll).dll"))
                }
            }
            try cellar.addEngine(from: source, name: name)
        }
        try engine("yeni", dxmt: true)
        try engine("eski", dxmt: false)
        let bottle = try cellar.createBottle(named: "b", engine: "yeni")
        let system = cellar.prefix(of: bottle).appending(path: "drive_c/windows/system32")
        try fm.createDirectory(at: system, withIntermediateDirectories: true)
        func installed() throws -> String { try String(contentsOf: system.appending(path: "dxgi.dll"), encoding: .utf8) }

        try cellar.setIsolated(false, bottle: "b")  // Sahte wine bir betik; sandbox /bin/sh'ı çalıştırmaz.
        #expect(cellar.availableGraphics(for: bottle) == [.dxmt])
        try cellar.setGraphics(.dxmt, bottle: "b")
        #expect(try installed() == "dxmt")
        let env = try cellar.invocation(program: "x", arguments: [], bottleName: "b", baseEnvironment: ["DXMT_LOG_PATH": "/günlük"]).environment
        #expect(env["WINEDLLOVERRIDES"] == "d3d11,d3d10core,dxgi=n,b")
        #expect(env["DXMT_LOG_PATH"] == "/günlük")

        try cellar.setEngine("eski", bottle: "b")
        #expect(try installed() == "eski")
        #expect(try cellar.bottle(named: "b").graphics == nil)
        #expect(throws: MarascoError.engineWithoutDXMT("eski")) { try cellar.setGraphics(.dxmt, bottle: "b") }
    }

    @Test func switchesGraphicsAndRestoresWine() throws {
        let fm = FileManager.default
        func write(_ text: String, _ url: URL) throws {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
        }
        let source = try fakeEngine()
        let dxvk = temp.appending(path: "dxvk")
        for dll in Graphics.dxvk.dlls {
            for arch in ["x86_64", "i386"] {
                try write("wine", source.appending(path: "Wine.app/Contents/Resources/wine/lib/wine/\(arch)-windows/\(dll).dll"))
            }
            for arch in ["x64", "x32"] { try write("dxvk-\(arch)", dxvk.appending(path: "dxvk-1/\(arch)/\(dll).dll")) }
        }
        try cellar.addEngine(from: source, name: "test")
        let bottle = try cellar.createBottle(named: "b", engine: "test")
        let windows = cellar.prefix(of: bottle).appending(path: "drive_c/windows")
        for folder in ["system32", "syswow64"] { try write("wine", windows.appending(path: "\(folder)/d3d11.dll")) }
        func installed(_ folder: String) throws -> String {
            try String(contentsOf: windows.appending(path: "\(folder)/d3d11.dll"), encoding: .utf8)
        }

        #expect(throws: MarascoError.graphicsNotInstalled("dxvk")) { try cellar.setGraphics(.dxvk, bottle: "b") }
        #expect(throws: MarascoError.invalidGraphics(source.path)) { try cellar.addGraphics(.dxvk, from: source) }
        try cellar.addGraphics(.dxvk, from: dxvk)

        try cellar.setGraphics(.dxvk, bottle: "b")
        #expect(try installed("system32") == "dxvk-x64")
        #expect(try installed("syswow64") == "dxvk-x32")
        let env = try cellar.invocation(program: "x", arguments: [], bottleName: "b",
                                        baseEnvironment: ["WINEDLLOVERRIDES": "d3d11=b"]).environment
        #expect(env["WINEDLLOVERRIDES"] == "d3d11,d3d10core=n,b;d3d11=b")

        try cellar.setGraphics(nil, bottle: "b")
        #expect(try installed("system32") == "wine")
        #expect(try installed("syswow64") == "wine")
        #expect(try cellar.bottle(named: "b").graphics == nil)
    }

    @Test func listsInstalledPrograms() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        let bottle = try cellar.createBottle(named: "b", engine: "test")
        let drive = cellar.prefix(of: bottle).appending(path: "drive_c")
        let builtin = Data(count: 0x40) + Data("Wine builtin DLL".utf8) + Data(count: 32)
        let files = ["Program Files/Oyun/oyun.EXE": Data("MZ".utf8), "GOG Games/B/a.exe": Data("MZ".utf8),
                     "windows/x.exe": Data("MZ".utf8), "Program Files/IE/iexplore.exe": builtin,
                     "Program Files/Oyun/veri.dll": Data("MZ".utf8)]
        for (path, data) in files {
            let url = drive.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
        }
        #expect(try cellar.programs(inBottle: "b").map(\.lastPathComponent) == ["a.exe", "oyun.EXE"])
    }

    @Test func listsOnlyChosenPrograms() throws {
        let fm = FileManager.default
        try cellar.addEngine(from: fakeEngine(), name: "test")
        let inside = cellar.prefix(of: try cellar.createBottle(named: "b", engine: "test")).appending(path: "drive_c/Oyun/a.exe")
        let outside = temp.appending(path: "dis.exe")
        try fm.createDirectory(at: inside.deletingLastPathComponent(), withIntermediateDirectories: true)
        for file in [inside, outside] { try Data("MZ".utf8).write(to: file) }
        func listed() throws -> [String] { cellar.listedPrograms(of: try cellar.bottle(named: "b")).map(\.url.lastPathComponent) }

        #expect(try listed().isEmpty)  // Kurulu olsa da seçilmeden görünmez.
        try cellar.setListedPrograms([inside, outside, inside], bottle: "b")
        #expect(try cellar.bottle(named: "b").programs?.first == "Oyun/a.exe")
        #expect(try listed() == ["a.exe", "dis.exe"])
        try fm.removeItem(at: outside)
        #expect(try listed() == ["a.exe"])
        try cellar.setListedPrograms([], bottle: "b")
        #expect(try listed().isEmpty)
        #expect(fm.fileExists(atPath: inside.path))
    }

    @Test func savesProgramSettings() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        let bottle = try cellar.createBottle(named: "b", engine: "test")
        let exe = cellar.prefix(of: bottle).appending(path: "drive_c/stats.exe")
        try FileManager.default.createDirectory(at: exe.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("MZ".utf8).write(to: exe)
        try cellar.setListedPrograms([exe], bottle: "b")
        func listed() throws -> ListedProgram { try #require(cellar.listedPrograms(of: try cellar.bottle(named: "b")).first) }
        func icons() throws -> Int {
            try FileManager.default.contentsOfDirectory(atPath: cellar.root.appending(path: "Bottles/b/Icons").path).count
        }
        #expect(try listed().name == "stats")

        var program = try listed()
        (program.name, program.icon, program.arguments) = (" SPSS ", Data("1".utf8), ["-a", "b c"])
        try cellar.saveSettings(of: program, bottle: "b")
        #expect(try listed() == ListedProgram(url: try listed().url, name: "SPSS", icon: Data("1".utf8), arguments: ["-a", "b c"]))
        program.icon = Data("2".utf8)
        try cellar.saveSettings(of: program, bottle: "b")
        #expect(try icons() == 1)  // Eski simge dosyası kalmaz.

        try cellar.saveSettings(of: ListedProgram(url: exe), bottle: "b")
        #expect(try listed().name == "stats" && listed().icon == nil && icons() == 0)
    }

    @Test func parsesArgumentLine() {
        #expect(ArgumentLine.split(#"  -w  "C:\Veri Dosyam\a.sav" "" --x="1 2" "#) == ["-w", #"C:\Veri Dosyam\a.sav"#, "", "--x=1 2"])
        #expect(ArgumentLine.split(" ").isEmpty)
        for arguments in [["-a", "b c", ""], []] { #expect(ArgumentLine.split(ArgumentLine.join(arguments)) == arguments) }
    }

    @Test func createsSignedApp() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        try cellar.createBottle(named: "b", engine: "test")
        let exe = temp.appending(path: "oyun.exe")
        try Data("MZ bozuk".utf8).write(to: exe)  // Simgesi okunamayan dosya da paketlenebilmeli.
        // Yalıtılmış şişe dışarıdaki programı açamaz.
        #expect(throws: MarascoError.outsideSandbox(temp.path)) { try create() }
        try cellar.setIsolated(false, bottle: "b")
        func create() throws -> URL {
            try cellar.createApp(named: "Oyun & Co", bottle: "b", program: exe, arguments: ["-w"],
                                 launcher: URL(fileURLWithPath: "/usr/bin/true"), in: temp.appending(path: "apps"))
        }
        let app = try create()
        let bundle = try #require(Bundle(url: app))
        #expect(bundle.infoDictionary?["CFBundleName"] as? String == "Oyun & Co")
        #expect(bundle.infoDictionary?["CFBundleIconFile"] == nil)
        let config = try AppConfig.load(from: bundle)
        #expect(config == AppConfig(home: cellar.root.path, bottle: "b", program: exe.path, arguments: ["-w"]))
        #expect(try config.invocation().arguments == [exe.path, "-w"])
        try cellar.run(Invocation(executable: URL(fileURLWithPath: "/usr/bin/codesign"),
                                  arguments: ["--verify", "--strict", app.path], environment: [:]))
        #expect(throws: MarascoError.alreadyExists(app.path)) { try create() }
    }

    /// Gerçek bir .exe verilirse simgeyi ve bozulmuş kopyalarda çökmemeyi sınar:
    /// MARASCO_TEST_EXE=/yol/notepad.exe ./scripts/test.sh
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MARASCO_TEST_EXE"] != nil))
    func readsIconAndSurvivesCorruption() throws {
        let original = try Data(contentsOf: URL(fileURLWithPath: ProcessInfo.processInfo.environment["MARASCO_TEST_EXE"]!))
        let file = temp.appending(path: "p.exe")
        try original.write(to: file)
        #expect(ProgramIcon.icns(fromProgram: file)?.prefix(4) == Data("icns".utf8))
        for _ in 0..<300 {
            var broken = original
            for _ in 0..<40 { broken[Int.random(in: 0..<min(1024, broken.count))] = .random(in: 0...255) }
            try broken.prefix(Int.random(in: 0...broken.count)).write(to: file)
            _ = ProgramIcon.icns(fromProgram: file)
        }
    }

    @Test func importsTarArchive() throws {
        let archive = temp.appending(path: "engine.tar.xz")
        let tar = try Process.run(URL(fileURLWithPath: "/usr/bin/tar"),
                                  arguments: ["-cJf", archive.path, "-C", fakeEngine().path, "."])
        tar.waitUntilExit()
        let engine = try cellar.addEngine(from: archive, name: "arsiv")
        #expect(engine.winePath.hasSuffix("bin/wine"))
    }

    @Test func failedBottleLeavesNothingBehind() throws {
        try cellar.addEngine(from: fakeEngine(exitCode: 3), name: "bozuk")
        #expect(throws: MarascoError.commandFailed("wine", 3)) { try cellar.createBottle(named: "a", engine: "bozuk") }
        #expect(try cellar.bottles().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: cellar.root.appending(path: "Bottles/a").path))
    }

    @Test func rejectsEngineWithoutWine() throws {
        let empty = temp.appending(path: "empty")
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        #expect(throws: MarascoError.noWineBinary(empty.path)) { try cellar.addEngine(from: empty, name: "x") }
        #expect(try cellar.engines().isEmpty)
    }

    @Test(arguments: ["", "..", "../x", "a/b", "-x", "a:b"])
    func rejectsUnsafeNames(_ name: String) {
        #expect(throws: MarascoError.invalidName(name)) { try cellar.bottle(named: name) }
    }

    @Test func invocationUsesProgramFolderAndProtectsPrefix() throws {
        let exe = temp.appending(path: "oyun.exe")
        try Data().write(to: exe)
        let bottle = Bottle(name: "b", engine: "e", environment: ["WINEPREFIX": "/baska", "X": "1"])
        let backend = WineBackend(wine: URL(fileURLWithPath: "/wine"))
        let prefix = URL(fileURLWithPath: "/p")

        let file = backend.invocation(program: exe.path, arguments: ["-w"], bottle: bottle, prefix: prefix, baseEnvironment: [:])
        #expect(file.arguments == [exe.path, "-w"])
        #expect(file.workingDirectory?.path == temp.path)
        #expect(file.environment == ["WINEPREFIX": "/p", "X": "1", "WINEDEBUG": "-all", "MVK_CONFIG_LOG_LEVEL": "1"])

        let builtin = backend.invocation(program: "winecfg", arguments: [], bottle: bottle, prefix: prefix, baseEnvironment: [:])
        #expect(builtin.arguments == ["winecfg"])
        #expect(builtin.workingDirectory == nil)

        let stripped = backend.invocation(
            program: "winecfg", arguments: [], bottle: Bottle(name: "b", engine: "e"), prefix: prefix,
            baseEnvironment: ["NoDefaultCurrentDirectoryInExePath": "1", "nodefaultcurrentdirectoryinexepath": "1"]
        )
        #expect(stripped.environment["NoDefaultCurrentDirectoryInExePath"] == nil)
        #expect(stripped.environment["nodefaultcurrentdirectoryinexepath"] == nil)
    }

    @Test func showsTheMetalHUDOnlyWhenAsked() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        try cellar.createBottle(named: "b", engine: "test")
        func hud() throws -> String? {
            try cellar.invocation(program: "winecfg", arguments: [], bottleName: "b", baseEnvironment: [:])
                .environment["MTL_HUD_ENABLED"]
        }
        #expect(try hud() == nil)
        try cellar.setHUD(true, bottle: "b")
        #expect(try hud() == "1")
        try cellar.setHUD(false, bottle: "b")
        #expect(try hud() == nil)
        #expect(try cellar.bottle(named: "b").hud == nil)
    }

    @Test func sendsCommandAsControlThroughTheRegistry() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        let bottle = try cellar.createBottle(named: "b", engine: "test")
        try cellar.setIsolated(false, bottle: "b")  // Sahte wine bir betik; sandbox /bin/sh'ı çalıştırmaz.
        let prefix = cellar.prefix(of: bottle)
        try cellar.setCommandAsControl(true, bottle: "b")
        // Sahte wine'ın echo'su ters eğik çizgileri yorumlar; yalnızca komut ve dosya adı karşılaştırılır.
        let log = try String(contentsOf: prefix.appending(path: "log"), encoding: .utf8)
        #expect(log.hasPrefix("regedit /S C:") && log.contains("marasco-keyboard-"))
        #expect(try cellar.bottle(named: "b").usesCommandAsControl)
        // Kayıt dosyası şişede kalmaz.
        #expect(try FileManager.default.contentsOfDirectory(atPath: prefix.appending(path: "drive_c/windows/temp").path).isEmpty)
        try cellar.setCommandAsControl(false, bottle: "b")
        #expect(try cellar.bottle(named: "b").commandIsControl == nil)
    }

    @Test func opensInstallerPackagesWithMsiexec() throws {
        let folder = temp.appending(path: "Kurulum ığ")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let backend = WineBackend(wine: URL(fileURLWithPath: "/wine"))
        func invocation(_ program: String) -> Invocation {
            backend.invocation(program: program, arguments: ["/qn"], bottle: Bottle(name: "b", engine: "e"),
                               prefix: URL(fileURLWithPath: "/p"), baseEnvironment: [:])
        }
        for (name, option) in [("a.MSI", "/i"), ("b.msp", "/p")] {
            let file = folder.appending(path: name)
            try Data().write(to: file)
            let path = #"\\?\unix"# + file.path.replacingOccurrences(of: "/", with: #"\"#)
            #expect(invocation(file.path).arguments == ["msiexec", option, path, "/qn"])
            #expect(invocation(file.path).workingDirectory?.path == folder.path)
        }
        #expect(invocation("yok.msi").arguments == ["yok.msi", "/qn"])
    }

    @Test func refusesToPackageInstallers() throws {
        try cellar.addEngine(from: fakeEngine(), name: "test")
        try cellar.createBottle(named: "b", engine: "test")
        let file = temp.appending(path: "kurulum.msi")
        try Data().write(to: file)
        #expect(throws: MarascoError.notAProgram("kurulum.msi")) {
            try cellar.createApp(named: "K", bottle: "b", program: file,
                                 launcher: URL(fileURLWithPath: "/usr/bin/true"), in: temp.appending(path: "apps"))
        }
    }

    @Test func removesAbandonedEngines() throws {
        let fm = FileManager.default
        let engines = cellar.root.appending(path: "Engines")
        let old = engines.appending(path: ".\(UUID().uuidString)"), recent = engines.appending(path: ".\(UUID().uuidString)")
        for folder in [old, recent] { try fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        try fm.setAttributes([.creationDate: Date(timeIntervalSinceNow: -7200)], ofItemAtPath: old.path)
        try cellar.addEngine(from: fakeEngine(), name: "w")
        #expect(!fm.fileExists(atPath: old.path) && fm.fileExists(atPath: recent.path))
    }

    @Test func detectsArchitecture() throws {
        let intel = temp.appending(path: "intel")
        try Data([0xCF, 0xFA, 0xED, 0xFE, 0x07, 0, 0, 0x01]).write(to: intel)
        #expect(try Host.isIntelOnly(intel))
        #expect(try !Host.isIntelOnly(URL(fileURLWithPath: "/bin/ls")))  // universal
    }
}
