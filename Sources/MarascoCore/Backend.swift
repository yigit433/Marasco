import Foundation

/// Windows kodunu çalıştıran katman. Rosetta'ya dayanan Wine ileride
/// başka bir çözümle (ör. ARM64 Wine + FEX) değiştirilebilsin diye ayrı tutulur.
public protocol Backend: Sendable {
    func checkRequirements() throws
    /// Wine'ın Mac dosyalarına açtığı bağlantıları kapatır; `shares` içindeki sürücüler kalır.
    func closeMacAccess(prefix: URL, shares: [String: String]) throws
    /// Motorun içinde gelen DirectX bileşeninin dosyaları.
    func bundledFiles(of graphics: Graphics) -> URL?
    /// DirectX DLL'lerini değiştirir. `files` x64 ve x32 klasörlerini içerir; nil ise Wine'ınkiler geri konur.
    func installGraphics(_ graphics: Graphics, files: URL?, prefix: URL) throws
    func invocation(program: String, arguments: [String], bottle: Bottle, prefix: URL,
                    baseEnvironment: [String: String]) -> Invocation
    /// Komutu, yalnızca şişeyi ve `shares` klasörlerini gören bir sandbox'a alır.
    /// `program` bu klasörlerin dışındaki bir dosyaysa hata verir.
    func isolate(_ invocation: Invocation, program: String, prefix: URL, shares: [String: String], offline: Bool) throws -> Invocation
    /// Şişede çalışan her şeyi kapatan komut.
    func stopInvocation(prefix: URL, baseEnvironment: [String: String]) -> Invocation
    /// Şişede çalışan her şey kapanınca biten komut.
    func waitInvocation(prefix: URL, baseEnvironment: [String: String]) -> Invocation
}

public struct WineBackend: Backend {
    public let wine: URL

    public init(wine: URL) { self.wine = wine }

    public func checkRequirements() throws {
        if Host.isAppleSilicon, try Host.isIntelOnly(wine), !Host.isRosettaInstalled {
            throw MarascoError.rosettaMissing
        }
    }

    /// wine dosyası <kök>/bin/wine konumundadır.
    private var root: URL { wine.deletingLastPathComponent().deletingLastPathComponent() }

    public func closeMacAccess(prefix: URL, shares: [String: String]) throws {
        try WinePrefix(prefix).closeMacAccess(wineRoot: root, shares: shares)
    }

    public func bundledFiles(of graphics: Graphics) -> URL? {
        let files = root.appending(path: "share").appending(path: graphics.rawValue, directoryHint: .isDirectory)
        return FileManager.default.fileExists(atPath: files.path) ? files : nil
    }

    public func installGraphics(_ graphics: Graphics, files: URL?, prefix: URL) throws {
        let windows = prefix.appending(path: "drive_c/windows")
        for (system, architecture, builtin) in [("system32", "x64", "x86_64-windows"), ("syswow64", "x32", "i386-windows")] {
            let target = windows.appending(path: system)
            guard FileManager.default.fileExists(atPath: target.path) else { continue }
            let source = files?.appending(path: architecture) ?? root.appending(path: "lib/wine/\(builtin)")
            for dll in graphics.dlls.map({ "\($0).dll" }) {
                try Data(contentsOf: source.appending(path: dll)).write(to: target.appending(path: dll), options: .atomic)
            }
        }
    }

    public func isolate(_ invocation: Invocation, program: String, prefix: URL, shares: [String: String],
                        offline: Bool) throws -> Invocation {
        let folders = shares.filter { $0.key != "z" }.sorted { $0.key < $1.key }.map { URL(fileURLWithPath: $0.value) }
        let sandbox = Sandbox(prefix: prefix, wine: root, shares: folders, offline: offline)
        let file = URL(fileURLWithPath: program)
        if FileManager.default.fileExists(atPath: file.path), !sandbox.canOpen(file) {
            throw MarascoError.outsideSandbox(file.deletingLastPathComponent().path)
        }
        return try sandbox.wrap(invocation)
    }

    public func stopInvocation(prefix: URL, baseEnvironment: [String: String]) -> Invocation {
        server("-k", prefix: prefix, baseEnvironment: baseEnvironment)
    }

    public func waitInvocation(prefix: URL, baseEnvironment: [String: String]) -> Invocation {
        server("-w", prefix: prefix, baseEnvironment: baseEnvironment)
    }

    private func server(_ option: String, prefix: URL, baseEnvironment: [String: String]) -> Invocation {
        Invocation(executable: root.appending(path: "bin/wineserver"), arguments: [option],
                   environment: baseEnvironment.merging(["WINEPREFIX": prefix.path]) { _, new in new })
    }

    public func invocation(program: String, arguments: [String], bottle: Bottle, prefix: URL,
                           baseEnvironment: [String: String]) -> Invocation {
        var env = baseEnvironment
        // Bazı geliştirici ortamları (ör. VS Code) bu değişkeni koyar; Wine bunu Windows'a geçirince
        // CreateProcessW geçerli klasördeki yardımcı programları bulamaz.
        for key in env.keys where key.caseInsensitiveCompare("NoDefaultCurrentDirectoryInExePath") == .orderedSame {
            env.removeValue(forKey: key)
        }
        // Günlükleri varsayılan olarak kıs; kullanıcı ya da şişe ayarı bunları değiştirebilir.
        if env["WINEDEBUG"] == nil { env["WINEDEBUG"] = "-all" }
        if env["MVK_CONFIG_LOG_LEVEL"] == nil { env["MVK_CONFIG_LOG_LEVEL"] = "1" }  // MoltenVK: yalnızca hatalar
        // Gösterge yalnızca Metal ile çizen programlarda (DXMT, DXVK) görünür; Wine'ın DirectX'i OpenGL kullanır.
        if bottle.showsHUD { env["MTL_HUD_ENABLED"] = "1" }
        env.merge(bottle.environment) { _, new in new }
        if let graphics = bottle.graphics {
            // Sonra gelen kazanır; kullanıcının kendi ayarı bizimkini ezebilsin.
            let ours = graphics.dlls.joined(separator: ",") + "=n,b"
            env["WINEDLLOVERRIDES"] = [ours, env["WINEDLLOVERRIDES"] ?? ""].filter { !$0.isEmpty }.joined(separator: ";")
            env.merge(graphics.environment) { old, _ in old }
        }
        env["WINEPREFIX"] = prefix.path  // Şişe ayarı başka bir prefix'e yönlendiremez.

        // Diskteki bir dosyaysa tam yolunu ver ve kendi klasöründe başlat;
        // değilse (ör. winecfg) adı Wine'ın bulmasına bırak.
        let file = URL(fileURLWithPath: program)
        let exists = FileManager.default.fileExists(atPath: file.path)
        let command = if exists, let package = InstallerPackage(file) {
            ["msiexec", package.option, Self.windowsPath(of: file)]
        } else {
            [exists ? file.path : program]
        }
        return Invocation(executable: wine,
                          arguments: command + arguments,
                          environment: env,
                          workingDirectory: exists ? file.deletingLastPathComponent() : nil)
    }

    /// Wine yalnızca programın kendi yolunu çevirir; msiexec Mac yolunu anlamaz. Bu biçim sürücü harfi
    /// gerektirmediği için klasörü şişeyle paylaşmadan da çalışır.
    static func windowsPath(of file: URL) -> String {
        #"\\?\unix"# + file.standardizedFileURL.path.replacingOccurrences(of: "/", with: #"\"#)
    }
}
