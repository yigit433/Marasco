import Foundation
import Testing
@testable import MarascoCore

@Test func downloadsOnlyExpectedFile() async throws {
    let temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: temp) }
    let source = temp.appending(path: "kaynak"), target = temp.appending(path: "hedef")
    try Data("abc".utf8).write(to: source)
    func download(_ url: URL, _ sha256: String) -> Download { Download(name: "x", version: "1", size: 3, url: url, sha256: sha256) }

    await #expect(throws: MarascoError.downloadInvalid) { try await download(source, "00").fetch(to: target) }
    await #expect(throws: MarascoError.downloadFailed) { try await download(temp.appending(path: "yok"), "00").fetch(to: target) }
    #expect(!FileManager.default.fileExists(atPath: target.path))

    try await download(source, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad").fetch(to: target)
    #expect(try Data(contentsOf: target) == Data("abc".utf8))
}
