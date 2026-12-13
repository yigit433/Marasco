import Foundation
import Testing
@testable import MarascoCore

/// Kuralları gerçek sandbox-exec ile dener; Motor klasörünün yerine /bin, Wine'ın yerine cat ve cp geçer.
final class SandboxTests {
    let temp: URL
    let sandbox: Sandbox
    private let fm = FileManager.default

    init() throws {
        temp = FileManager.default.temporaryDirectory.appending(path: "marasco-\(UUID().uuidString)")
        sandbox = Sandbox(prefix: temp.appending(path: "prefix"), wine: URL(fileURLWithPath: "/bin"),
                          shares: [temp.appending(path: "pay \"laş")])
        for folder in ["prefix", "prefix/dosdevices", "pay \"laş", "gizli"] {
            try fm.createDirectory(at: temp.appending(path: folder), withIntermediateDirectories: true)
            try "x".write(to: temp.appending(path: "\(folder)/a"), atomically: true, encoding: .utf8)
        }
    }

    deinit { try? FileManager.default.removeItem(at: temp) }

    private func succeeds(_ tool: String, _ arguments: String...) throws -> Bool {
        let plain = Invocation(executable: URL(fileURLWithPath: tool), arguments: arguments, environment: [:])
        do { try Cellar(root: temp).run(sandbox.wrap(plain), quiet: true) } catch MarascoError.commandFailed { return false }
        return true
    }

    private func path(_ name: String) -> String { Sandbox.realPath(temp) + "/" + name }

    @Test func opensOnlyTheBottleAndSharedFolders() throws {
        for folder in ["prefix", "pay \"laş"] {
            #expect(try succeeds("/bin/cat", path("\(folder)/a")))
            #expect(try succeeds("/bin/cp", path("prefix/a"), path("\(folder)/b")))
        }
        #expect(try !succeeds("/bin/cat", path("gizli/a")))
        for folder in ["gizli", "prefix/dosdevices"] {
            #expect(try !succeeds("/bin/cp", path("prefix/a"), path("\(folder)/b")))
        }
        // Şişenin içinden dışarıyı gösteren bağlantı da işe yaramaz.
        try fm.createSymbolicLink(atPath: path("prefix/link"), withDestinationPath: path("gizli"))
        #expect(try !succeeds("/bin/cat", path("prefix/link/a")))
    }

    @Test func runsOnlyTheEnginesPrograms() throws {
        #expect(try succeeds("/bin/cat", "/dev/null"))
        #expect(try !succeeds("/usr/bin/true"))
    }

    @Test func knowsWhichProgramsCanBeOpened() {
        #expect(sandbox.canOpen(temp.appending(path: "prefix/a")))
        #expect(sandbox.canOpen(temp.appending(path: "pay \"laş/a")))
        #expect(!sandbox.canOpen(temp.appending(path: "gizli/a")))
        #expect(!sandbox.canOpen(temp.appending(path: "prefix/../gizli/a")))
    }
}
