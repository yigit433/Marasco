import Foundation

/// Microsoft'un çalışma kitaplıkları. Dosyalar Microsoft'un kendi adreslerinden indirilir ve özetleri koddadır.
public enum Component: String, CaseIterable, Codable, Sendable {
    case vcredist, directx, dotnet48

    /// Ürün adları çevrilmez.
    public var title: String {
        switch self {
        case .vcredist: "Visual C++ 2015–2022"
        case .directx: "DirectX (June 2010)"
        case .dotnet48: ".NET Framework 4.8"
        }
    }

    /// Yeni sürüm çıkınca adres ve özet birlikte değişir; aka.ms adresleri her sürümde başka dosyayı gösterdiği için
    /// sürüme bağlı adresler kullanılır.
    public var downloads: [Download] {
        switch self {
        case .vcredist: [
            Download(name: "VC_redist.x86.exe", version: "14.44.35211", size: 13_953_392,
                     url: URL(string: "https://download.visualstudio.microsoft.com/download/pr/ced55bd0-7b56-4221-832d-ba87f2f40e8c/0C09F2611660441084CE0DF425C51C11E147E6447963C3690F97E0B25C55ED64/VC_redist.x86.exe")!,
                     sha256: "0c09f2611660441084ce0df425c51c11e147e6447963c3690f97e0b25c55ed64"),
            Download(name: "VC_redist.x64.exe", version: "14.44.35211", size: 25_635_768,
                     url: URL(string: "https://download.visualstudio.microsoft.com/download/pr/ced55bd0-7b56-4221-832d-ba87f2f40e8c/CC0FF0EB1DC3F5188AE6300FAEF32BF5BEEBA4BDD6E8E445A9184072096B713B/VC_redist.x64.exe")!,
                     sha256: "cc0ff0eb1dc3f5188ae6300faef32bf5beeba4bdd6e8e445a9184072096b713b"),
        ]
        case .directx: [
            Download(name: "directx_Jun2010_redist.exe", version: "9.29.1974", size: 100_275_120,
                     url: URL(string: "https://download.microsoft.com/download/8/4/A/84A35BF1-DAFE-4AE8-82AF-AD2AE20B6B14/directx_Jun2010_redist.exe")!,
                     sha256: "053f76dcbb28802e23341b6a787e3b0791c0fa5c8d4d011b1044172dbf89c73b"),
        ]
        case .dotnet48: [
            Download(name: "dotNetFx40_Full_x86_x64.exe", version: "4.0.30319", size: 50_449_456,
                     url: URL(string: "https://download.microsoft.com/download/9/5/A/95A9616B-7A37-4AF6-BC36-D6EA96C8DAAE/dotNetFx40_Full_x86_x64.exe")!,
                     sha256: "65e064258f2e418816b304f646ff9e87af101e4c9552ab064bb74d281c38659f"),
            Download(name: "ndp48-x86-x64-allos-enu.exe", version: "4.8", size: 121_307_088,
                     url: URL(string: "https://download.visualstudio.microsoft.com/download/pr/7afca223-55d2-470a-8edc-6a1739ae3252/abd170b4b0ec15ad0222a809b761a036/ndp48-x86-x64-allos-enu.exe")!,
                     sha256: "95889d6de3f2070c07790ad6cf2000d33d9a1bdfc6a381725ab82ab1c314fd53"),
        ]
        }
    }

    public var size: Int64 { downloads.reduce(0) { $0 + $1.size } }
}

extension Cellar {
    /// İndirilen kurulum dosyaları; bir sonraki şişede yeniden indirilmez.
    var componentCache: URL { root.appending(path: "Cache/Components", directoryHint: .isDirectory) }

    /// Bileşeni indirir ve şişeye kurar. Önce şişenin anlık görüntüsünü alır, böylece kurulum geri alınabilir.
    /// `progress` indirmenin 0 ile 1 arasındaki ilerlemesidir.
    public func installComponent(_ component: Component, bottle name: String,
                                 progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws {
        try await installComponent(component, bottle: name, downloads: component.downloads, progress: progress)
    }

    func installComponent(_ component: Component, bottle name: String, downloads: [Download],
                          progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws {
        var bottle = try bottle(named: name)
        let backend = backend(for: try engine(named: bottle.engine))
        try backend.checkRequirements()

        let files = try await fetch(downloads, progress: progress)
        let snapshot = try takeSnapshot(of: name, label: component.title)

        // Yalıtımlı şişe yalnızca kendi dosyalarını açabilir; kurulum dosyaları şişeye kopyalanır.
        let prefix = prefix(of: bottle)
        let work = prefix.appending(path: "drive_c/windows/temp/marasco-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }
        var copies: [URL] = []
        for file in files {
            let copy = work.appending(path: file.lastPathComponent)
            try fm.copyItem(at: file, to: copy)
            copies.append(copy)
        }
        let session = ComponentSession(cellar: self, bottle: bottle, backend: backend, work: work)
        do {
            switch component {
            case .vcredist: try session.installVisualC(x86: copies[0], x64: copies[1])
            case .directx: try session.installDirectX(copies[0])
            case .dotnet48: try session.installDotNet(v40: copies[0], v48: copies[1])
            }
        } catch {
            // Yarım kalan kurulum şişeyi bozmasın: şişe kurulumdan önceki hâline döner.
            try? restoreSnapshot(snapshot.id, bottle: name)
            try? deleteSnapshot(snapshot.id, bottle: name)
            throw error
        }
        bottle = try self.bottle(named: name)
        bottle.components = Array(Set((bottle.components ?? []) + [component])).sorted { $0.rawValue < $1.rawValue }
        try save(bottle, to: bottlesDir.appending(path: name).appending(path: "bottle.json"))
    }

    /// Önbellekte doğru dosya varsa onu kullanır.
    func fetch(_ downloads: [Download], progress: @escaping @Sendable (Double) -> Void) async throws -> [URL] {
        try fm.createDirectory(at: componentCache, withIntermediateDirectories: true)
        let total = Double(max(downloads.reduce(0) { $0 + $1.size }, 1))
        var done: Int64 = 0, files: [URL] = []
        for download in downloads {
            let file = componentCache.appending(path: download.name)
            if fm.fileExists(atPath: file.path), (try? Download.sha256(of: file)) != download.sha256 { try fm.removeItem(at: file) }
            if !fm.fileExists(atPath: file.path) {
                let before = done
                try await download.fetch(to: file) { progress((Double(before) + $0 * Double(download.size)) / total) }
            }
            done += download.size
            progress(Double(done) / total)
            files.append(file)
        }
        return files
    }
}

/// Bir bileşenin kurulum adımları. Komutlar şişenin ayarlarıyla, yalıtımlıysa sandbox'ta çalışır.
struct ComponentSession {
    let cellar: Cellar
    let bottle: Bottle
    let backend: any Backend
    let work: URL

    private var prefix: URL { cellar.prefix(of: bottle) }
    private var windows: URL { prefix.appending(path: "drive_c/windows", directoryHint: .isDirectory) }

    /// Wine'ın şişedeki yolu, örneğin C:\windows\temp\…. Yollar aynı `prefix` adresinden türediği için düz karşılaştırılır;
    /// resolvingSymlinksInPath henüz olmayan bir klasörde /private önekini başka türlü ele alır.
    private func windowsPath(_ file: URL) throws -> String {
        let drive = prefix.appending(path: "drive_c").path, path = file.path
        guard path.hasPrefix(drive + "/") else { throw MarascoError.componentFailed(file.lastPathComponent, 0) }
        return "C:" + path.dropFirst(drive.count).replacingOccurrences(of: "/", with: "\\")
    }

    /// `output` istenirse iki çıkış da okunur: Wine'ın uninstaller'ı listeyi stderr'e yazar.
    /// Kurulumların başarı sayılan çıkış kodları: 1638 daha yeni sürüm kurulu, 3010 yeniden başlatma gerekli demektir.
    @discardableResult
    func wine(_ program: String, _ arguments: [String], environment: [String: String] = [:],
              accept: Set<Int32> = [0, 1638, 3010], output: Bool = false) throws -> String {
        let base = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }
        let invocation = try cellar.invocation(program: program, arguments: arguments, bottleName: bottle.name, baseEnvironment: base)
        let process = Process()
        process.executableURL = invocation.executable
        process.arguments = invocation.arguments
        process.environment = invocation.environment
        process.currentDirectoryURL = invocation.workingDirectory
        let pipe = Pipe()
        process.standardOutput = output ? pipe : FileHandle.nullDevice
        process.standardError = output ? pipe : FileHandle.nullDevice
        try process.run()
        let data = output ? pipe.fileHandleForReading.readDataToEndOfFile() : Data()
        process.waitUntilExit()
        guard accept.contains(process.terminationStatus) else {
            throw MarascoError.componentFailed(URL(fileURLWithPath: program).lastPathComponent, process.terminationStatus)
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// Wine'ın kendi DLL'leri yerine Microsoft'unkileri yükletir. Dosyada Microsoft'un DLL'i olsa da Wine, ayar yoksa
    /// kendininkini seçer.
    func override(_ dlls: [String], with order: String) throws {
        var text = "Windows Registry Editor Version 5.00\r\n\r\n[HKEY_CURRENT_USER\\Software\\Wine\\DllOverrides]\r\n"
        for dll in dlls { text += "\"\(dll)\"=\"\(order)\"\r\n" }
        let file = work.appending(path: "overrides-\(UUID().uuidString).reg")
        try text.write(to: file, atomically: true, encoding: .utf8)
        try wine("regedit", ["/S", try windowsPath(file)])
    }

    func installVisualC(x86: URL, x64: URL) throws {
        for installer in [x86, x64] { try wine(installer.path, ["/install", "/quiet", "/norestart"]) }
        // Wine'ın msvcp140'ının sürüm numarası daha yüksek olduğu için kurulum onu değiştirmez; Microsoft'unki,
        // kurulumun bıraktığı arşivden alınır. https://bugs.winehq.org/show_bug.cgi?id=57518
        for (package, folder, suffix) in [("vcRuntimeMinimum_x86", "syswow64", "x86"), ("vcRuntimeMinimum_amd64", "system32", "amd64")] {
            guard let cab = packageCache(package) else { throw MarascoError.componentFailed(package, 0) }
            for dll in ["msvcp140.dll", "msvcp140_2.dll"] {
                try extract("\(dll)_\(suffix)", from: cab, to: windows.appending(path: folder).appending(path: dll))
            }
        }
        try override(["concrt140", "msvcp140", "msvcp140_1", "msvcp140_2", "msvcp140_atomic_wait", "msvcp140_codecvt_ids",
                      "vcamp140", "vccorlib140", "vcomp140", "vcruntime140", "vcruntime140_1"], with: "native,builtin")
    }

    /// Kurulumun Package Cache'e bıraktığı arşiv; birden fazla sürüm varsa en yenisi.
    private func packageCache(_ package: String) -> URL? {
        let cache = prefix.appending(path: "drive_c/ProgramData/Package Cache", directoryHint: .isDirectory)
        let folders = (try? FileManager.default.contentsOfDirectory(at: cache, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return folders.map { $0.appending(path: "packages/\(package)/cab1.cab") }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
    }

    /// macOS'un tar'ı (libarchive) CAB arşivlerini de açar. Yalnızca adı verilen dosya çıkarılır.
    private func extract(_ member: String, from cab: URL, to target: URL) throws {
        let folder = work.appending(path: "cab-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try cellar.run(Invocation(executable: URL(fileURLWithPath: "/usr/bin/tar"), arguments: ["-xf", cab.path, "-C", folder.path, member],
                                  environment: [:]), quiet: true)
        let file = folder.appending(path: member)
        // Arşivdeki bir bağlantı başka bir dosyayı gösteremesin.
        guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else {
            throw MarascoError.componentFailed(member, 0)
        }
        if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
        try FileManager.default.moveItem(at: file, to: target)
    }

    func installDirectX(_ redist: URL) throws {
        let folder = work.appending(path: "directx", directoryHint: .isDirectory)
        try wine(redist.path, ["/Q", "/T:\(try windowsPath(folder))"])
        try wine(folder.appending(path: "DXSETUP.exe").path, ["/silent"])
        // D3DX ve shader derleyicisi Microsoft'unki olur. XInput ve XAudio Wine'ın kalır: kumanda ve ses onlarla çalışır.
        let d3dx = (24...43).map { "d3dx9_\($0)" } + (33...43).map { "d3dx10_\($0)" } + ["d3dx11_42", "d3dx11_43"]
            + (33...43).map { "d3dcompiler_\($0)" }
        try override(d3dx, with: "native,builtin")
    }

    /// Winetricks'in dotnet40 ve dotnet48 adımları: Wine Mono kaldırılır, önce 4.0, sonra 4.8 kurulur.
    func installDotNet(v40: URL, v48: URL) throws {
        // Kurulum sürümü geçici olarak değiştirir; sonunda kullanıcının seçtiğine dönülür.
        let version = WinePrefix(prefix).windowsVersion() ?? .win10
        let list = try wine("uninstaller", ["--list"], output: true)
        for id in Self.monoInstallers(in: list) { try wine("uninstaller", ["--remove", id]) }
        // Mono kalırsa .NET kurulumu daha yeni bir sürüm kurulu sanıp hiçbir şey yapmadan biter.
        guard Self.monoInstallers(in: try wine("uninstaller", ["--list"], output: true)).isEmpty else {
            throw MarascoError.componentFailed("Wine Mono", 0)
        }
        for key in ["v3.5", "v4"] {
            try wine("reg", ["delete", "HKLM\\Software\\Microsoft\\NET Framework Setup\\NDP\\\(key)", "/f"], accept: [0, 1])
        }
        let fusion = ["WINEDLLOVERRIDES": "fusion=b"]
        try wine("winecfg", ["/v", "winxp"])
        try wine(v40.path, ["/q", "/c:install.exe /q"], environment: fusion)
        try override(["mscoree"], with: "native")
        let setup = "HKLM\\Software\\Microsoft\\NET Framework Setup\\NDP\\v4\\Full"
        try wine("reg", ["add", setup, "/v", "Install", "/t", "REG_DWORD", "/d", "1", "/f"])
        try wine("reg", ["add", setup, "/v", "Version", "/t", "REG_SZ", "/d", "4.0.30319", "/f"])
        for key in ["HKLM\\Software\\Microsoft\\.NETFramework", "HKLM\\Software\\Wow6432Node\\.NETFramework"] {
            try wine("reg", ["add", key, "/v", "OnlyUseLatestCLR", "/t", "REG_DWORD", "/d", "1", "/f"])
        }
        try wine("winecfg", ["/v", "win7"])
        try wine(v48.path, ["/sfxlang:1027", "/q", "/norestart"], environment: fusion)
        // 528049 (0x80eb1) ve üstü 4.8 demektir. Kurulum hata vermeden de yarım kalabilir.
        let release = try wine("reg", ["query", setup, "/v", "Release"], accept: [0, 1], output: true)
        guard let value = release.split(whereSeparator: \.isWhitespace).last.flatMap({ Int($0.dropFirst(2), radix: 16) }),
              value >= 528_049 else { throw MarascoError.componentFailed(v48.lastPathComponent, 0) }
        try wine("winecfg", ["/v", version.rawValue])
    }

    /// `uninstaller --list` satırları "{GUID}|||Ad" biçimindedir.
    static func monoInstallers(in list: String) -> [String] {
        var ids: [String] = []
        for line in list.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: "|", omittingEmptySubsequences: true)
            guard parts.count >= 2, parts[1].trimmingCharacters(in: .whitespaces).hasPrefix("Wine Mono") else { continue }
            let id = String(parts[0]).trimmingCharacters(in: .whitespaces)
            if !ids.contains(id) { ids.append(id) }
        }
        return ids
    }
}

private extension URL {
    var modified: Date? { try? resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
}
