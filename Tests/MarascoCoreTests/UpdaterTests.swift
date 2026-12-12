import CryptoKit
import Foundation
import Testing
@testable import MarascoCore

final class UpdaterTests {
    let temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")

    init() throws { try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: temp) }

    func json(tag: String = "v0.10.0", name: String = "Marasco-0.10.0-arm64.zip", digest: String? = "sha256:ab",
              host: String = "github.com") throws -> Data {
        let asset: [String: Any] = ["name": name, "digest": digest ?? NSNull(), "browser_download_url": "https://\(host)/a.zip"]
        return try JSONSerialization.data(withJSONObject: ["tag_name": tag, "html_url": "https://github.com/r", "assets": [asset]])
    }

    @Test func readsRelease() throws {
        let release = try Release(json: json())
        #expect(release.version == "0.10.0" && release.sha256 == "ab")
        #expect(release.isNewer(than: "0.9.1"))
        #expect(!release.isNewer(than: "0.10.0"))
        #expect(!release.isNewer(than: "1.0.0"))
    }

    @Test func rejectsUnsafeRelease() throws {
        for data in [try json(digest: nil), try json(name: "baska.zip"), try json(host: "example.com"), Data()] {
            #expect(throws: MarascoError.updateCheckFailed) { try Release(json: data) }
        }
    }

    func makeApp(_ name: String, version: String, id: String = "marasco.app") throws -> URL {
        let app = temp.appending(path: "\(name)/Marasco.app", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: app.appending(path: "Contents/MacOS"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(atPath: "/usr/bin/true", toPath: app.appending(path: "Contents/MacOS/Marasco").path)
        let info = ["CFBundleIdentifier": id, "CFBundleShortVersionString": version, "CFBundleExecutable": "Marasco"]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: app.appending(path: "Contents/Info.plist"))
        try tool("/usr/bin/codesign", "--force", "--sign", "-", app.path)
        return app
    }

    func tool(_ path: String, _ arguments: String...) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
    }

    func version(of app: URL) throws -> String? {
        let data = try Data(contentsOf: app.appending(path: "Contents/Info.plist"))
        return (try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])?["CFBundleShortVersionString"] as? String
    }

    func pack(_ app: URL) throws -> (archive: URL, release: Release) {
        let archive = temp.appending(path: "\(UUID().uuidString).zip")
        try tool("/usr/bin/ditto", "-c", "-k", "--keepParent", app.path, archive.path)
        let hash = SHA256.hash(data: try Data(contentsOf: archive)).map { String(format: "%02x", $0) }.joined()
        return (archive, try Release(json: json(digest: "sha256:\(hash)")))
    }

    @Test func replacesApp() throws {
        let old = try makeApp("old", version: "0.1.0")
        let (archive, release) = try pack(makeApp("new", version: "0.10.0"))
        try Updater.install(archive: archive, of: release, over: old)
        #expect(try version(of: old) == "0.10.0")
    }

    @Test func keepsOldAppWhenUpdateIsInvalid() throws {
        let old = try makeApp("old", version: "0.1.0")
        func refuses(_ archive: URL, _ release: Release) throws {
            #expect(throws: MarascoError.updateInvalid) { try Updater.install(archive: archive, of: release, over: old) }
            #expect(try version(of: old) == "0.1.0")
        }
        let (archive, _) = try pack(makeApp("new", version: "0.10.0"))
        try refuses(archive, Release(json: json()))  // SHA-256 tutmuyor
        let wrongVersion = try pack(makeApp("version", version: "0.2.0"))
        try refuses(wrongVersion.archive, wrongVersion.release)
        let wrongApp = try pack(makeApp("id", version: "0.10.0", id: "baska.app"))
        try refuses(wrongApp.archive, wrongApp.release)
        let tampered = try makeApp("tampered", version: "0.10.0")
        try FileManager.default.createDirectory(at: tampered.appending(path: "Contents/Resources"), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: tampered.appending(path: "Contents/Resources/ek"))  // imzadan sonra eklendi
        let broken = try pack(tampered)
        try refuses(broken.archive, broken.release)
    }

    @Test func refusesTemporaryLocation() {
        #expect(throws: MarascoError.updateLocation) {
            try Updater.checkLocation(of: URL(fileURLWithPath: "/private/var/folders/x/AppTranslocation/y/d/Marasco.app"))
        }
    }
}
