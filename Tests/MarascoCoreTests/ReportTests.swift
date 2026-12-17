import Foundation
import Testing
@testable import MarascoCore

final class ReportTests {
    let temp: URL
    let cellar: Cellar
    let fm = FileManager.default
    let redactor = Redactor(home: "/Users/ayse", names: ["ayse", "Ayşe Yılmaz", "a"])

    init() throws {
        temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")
        cellar = Cellar(root: temp.appending(path: "home"))
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: temp) }

    @Test func removesPersonalDataAndTokens() {
        let text = """
            /Users/ayse/Library/x C:\\users\\ayse\\AppData Ayşe Yılmaz
            mail ayse.yilmaz+test@example.com.tr
            Authorization: Bearer abcdef1234567890 token=eg1~ABC.def-123 "access_token": "xyz789"
            https://x.com/cb?code=SECRET123&state=1 password = hunter2 jwt eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig
            ErrorCode: OK, Build Stat: FailureType: NoError, AppId=5f2fcf280d11455f8eab5c1e2a4d0392
            """
        let clean = redactor.clean(text)
        for secret in ["ayse", "Ayşe", "example.com", "abcdef1234567890", "ABC.def", "xyz789", "SECRET123", "hunter2", "eyJ"] {
            #expect(!clean.contains(secret), "\(secret) kaldı: \(clean)")
        }
        #expect(clean.contains("~/Library/x"))
        #expect(clean.contains(#"C:\users\<user>\AppData"#))
        // Hata kodları ve uygulama kimlikleri sorunu bulmak için gerekir.
        #expect(clean.contains("ErrorCode: OK") && clean.contains("5f2fcf280d11455f8eab5c1e2a4d0392"))
        #expect(clean.contains("state=1"))
    }

    @Test func collectsSettingsAndRecentLogs() throws {
        let bin = temp.appending(path: "src/Wine.app/Contents/Resources/wine/bin")
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        try "#!/bin/sh\nmkdir -p \"$WINEPREFIX/dosdevices\"\n".write(to: bin.appending(path: "wine"), atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.path + "/wine")
        try fm.createSymbolicLink(atPath: bin.path + "/wineserver", withDestinationPath: "/usr/bin/true")
        try cellar.addEngine(from: temp.appending(path: "src"), name: "motor")
        let bottle = try cellar.createBottle(named: "Oyun", engine: "motor")
        let drive = cellar.prefix(of: bottle).appending(path: "drive_c")

        let program = drive.appending(path: "Oyun/oyun.exe")
        try fm.createDirectory(at: program.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("MZ".utf8).write(to: program)
        try cellar.setListedPrograms([program], bottle: "Oyun")
        let wine = cellar.logFile(for: program, bottle: "Oyun")
        try fm.createDirectory(at: wine.deletingLastPathComponent(), withIntermediateDirectories: true)
        try ("eski satır\n" + String(repeating: "x", count: 400_000) + "\nerr:module:import_dll Library d3dx9_43.dll not found\n")
            .write(to: wine, atomically: true, encoding: .utf8)
        // Programın kendi günlükleri: biri yeni ve UTF-16, biri iki gün önce.
        let local = drive.appending(path: "users/ben/AppData/Local/Oyun")
        try fm.createDirectory(at: local, withIntermediateDirectories: true)
        var utf16 = Data([0xFF, 0xFE])
        utf16.append("Fatal error: GPU crashed, token=abc123".data(using: .utf16LittleEndian)!)
        try utf16.write(to: local.appending(path: "Oyun.log"))
        try "eski hata".write(to: drive.appending(path: "Oyun/old.log"), atomically: true, encoding: .utf8)
        try fm.setAttributes([.modificationDate: Date().addingTimeInterval(-2 * 86_400)], ofItemAtPath: drive.appending(path: "Oyun/old.log").path)

        let report = try cellar.problemReport(bottle: "Oyun", appVersion: "9.9", redactor: redactor)
        #expect(report.contains("Marasco 9.9"))
        #expect(report.contains("Engine: motor") && report.contains("Isolated: yes, internet: on"))
        #expect(report.contains("Program: Oyun/oyun.exe"))
        #expect(report.contains("== Wine log: oyun.log"))
        #expect(report.contains("d3dx9_43.dll not found") && !report.contains("eski satır"))
        #expect(report.contains(#"== Program log: C:/users/ben/AppData/Local/Oyun/Oyun.log"#))
        #expect(report.contains("Fatal error: GPU crashed, token=<hidden>"))
        #expect(!report.contains("eski hata"))
    }
}
