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

    @Test func closesTheNetworkWhenOffline() throws {
        // Bu Mac'te dinleyen bir TCP soketi; internete çıkmadan bağlantıyı dener.
        let server = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(server) }
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var size = socklen_t(MemoryLayout<sockaddr_in>.size)
        try withUnsafeMutablePointer(to: &address) { pointer in
            try pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                guard bind(server, $0, size) == 0, listen(server, 4) == 0, getsockname(server, $0, &size) == 0 else {
                    throw POSIXError(.EADDRNOTAVAIL)
                }
            }
        }
        let port = String(UInt16(bigEndian: address.sin_port))

        func connects(offline: Bool) throws -> Bool {
            let sandbox = Sandbox(prefix: temp.appending(path: "prefix"), wine: URL(fileURLWithPath: "/usr/bin"), shares: [],
                                  offline: offline)
            let plain = Invocation(executable: URL(fileURLWithPath: "/usr/bin/nc"), arguments: ["-z", "-w", "2", "127.0.0.1", port],
                                   environment: [:])
            do { try Cellar(root: temp).run(sandbox.wrap(plain), quiet: true) } catch MarascoError.commandFailed { return false }
            return true
        }
        #expect(try connects(offline: false))
        #expect(try !connects(offline: true))
    }

    @Test func knowsWhichProgramsCanBeOpened() {
        #expect(sandbox.canOpen(temp.appending(path: "prefix/a")))
        #expect(sandbox.canOpen(temp.appending(path: "pay \"laş/a")))
        #expect(!sandbox.canOpen(temp.appending(path: "gizli/a")))
        #expect(!sandbox.canOpen(temp.appending(path: "prefix/../gizli/a")))
    }
}
