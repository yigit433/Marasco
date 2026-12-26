import Foundation
import Testing
@testable import MarascoCore

final class WindowsVersionTests {
    let temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")
    let fm = FileManager.default

    init() throws { try fm.createDirectory(at: temp, withIntermediateDirectories: true) }

    deinit { try? fm.removeItem(at: temp) }

    private func version(build: String) throws -> WindowsVersion? {
        // Alt anahtarın ve 32 bit bölümün değerleri asıl bölümle karışmamalı.
        let text = #"""
            WINE REGISTRY Version 2

            [Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts] 1
            "CurrentBuild"="1"

            [Software\\Microsoft\\Windows NT\\CurrentVersion] 1798274013
            #time=1dd0000
            "CurrentBuildNumber"="2"
            "CurrentBuild"="\#(build)"

            [Software\\Wow6432Node\\Microsoft\\Windows NT\\CurrentVersion] 1
            "CurrentBuild"="3"
            """#
        try text.write(to: temp.appending(path: "system.reg"), atomically: true, encoding: .utf8)
        return WinePrefix(temp).windowsVersion()
    }

    @Test func readsTheVersionFromTheRegistry() throws {
        #expect(WinePrefix(temp).windowsVersion() == nil)
        // Wine 11.23'ün yazdığı numaralar.
        let builds: [(String, WindowsVersion)] = [("22000", .win11), ("19045", .win10), ("9600", .win81), ("7601", .win7), ("2600", .winxp)]
        for (build, expected) in builds { #expect(try version(build: build) == expected) }
        #expect(try version(build: "6002") == nil)  // Vista
        #expect(try version(build: "") == nil)
    }

    @Test func waitsForEveryProgramInTheBottle() throws {
        let wine = temp.appending(path: "wine/bin/wine")
        let wait = WineBackend(wine: wine).waitInvocation(prefix: temp, baseEnvironment: ["WINEPREFIX": "/other", "A": "b"])
        #expect(wait.executable.path == temp.appending(path: "wine/bin/wineserver").path)
        #expect(wait.arguments == ["-w"])
        #expect(wait.environment == ["WINEPREFIX": temp.path, "A": "b"])
    }

    @Test func setsTheVersionWithWinecfgBetweenStops() throws {
        let bin = temp.appending(path: "src/Wine.app/Contents/Resources/wine/bin")
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        for (name, line) in [("wine", #"echo "$@""#), ("wineserver", "echo stop")] {
            let script = "#!/bin/sh\nmkdir -p \"$WINEPREFIX/dosdevices\"\n\(line) >> \"$WINEPREFIX/log\"\ncase \"$*\" in *winxp*) exit 1;; esac\n"
            try script.write(to: bin.appending(path: name), atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.appending(path: name).path)
        }
        let cellar = Cellar(root: temp.appending(path: "home"))
        try cellar.addEngine(from: temp.appending(path: "src"), name: "test")
        let bottle = try cellar.createBottle(named: "b", engine: "test")
        try cellar.setIsolated(false, bottle: "b")  // Sahte wine bir betik; sandbox /bin/sh'ı çalıştırmaz.
        let log = cellar.prefix(of: bottle).appending(path: "log")
        try fm.removeItem(at: log)
        try cellar.setWindowsVersion(.win7, bottle: "b")
        #expect(try String(contentsOf: log, encoding: .utf8) == "stop\nwinecfg /v win7\nstop\n")
        #expect(throws: MarascoError.commandFailed("wine", 1)) { try cellar.setWindowsVersion(.winxp, bottle: "b") }
    }
}
