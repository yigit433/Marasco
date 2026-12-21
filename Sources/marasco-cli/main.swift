import Foundation
import MarascoCore

func text(_ message: String.LocalizationValue) -> String {
    String(localized: message, bundle: Translations.bundle)
}

func usage() -> String {
    let name = text("<ad>"), bottle = text("<şişe>"), engine = text("<motor>"), program = text("<program>")
    let folder = text("<klasör>"), source = text("<klasör|arşiv>"), letter = text("<harf>"), snapshot = text("<görüntü>")
    let commands = [
        ("doctor", text("Sistemi denetle")),
        ("engine install [marasco|gcenx]", text("Hazır Wine derlemesini indir ve kur; Marasco'nunki önerilir")),
        ("engine add \(name) \(source)", text("Wine motoru ekle")),
        ("engine list", text("Motorları listele")),
        ("graphics add dxvk \(source)", text("DXVK'yi (DirectX 10/11 → Vulkan) ekle")),
        ("bottle create \(name) \(engine)", text("Yeni şişe oluştur")),
        ("bottle create \(name) \(engine) steam|epic", text("Steam ya da Epic Games Launcher kurulu getiren şişe oluştur")),
        ("bottle list", text("Şişeleri listele")),
        ("bottle rename \(bottle) \(name)", text("Şişeyi yeniden adlandır")),
        ("bottle import \(bottle) \(folder)", text("Kurulum gerektirmeyen bir programın klasörünü şişeye kopyala")),
        ("bottle engine \(bottle) \(engine)", text("Şişeyi başka bir Wine motoruna geçir")),
        ("bottle graphics \(bottle) dxmt|dxvk|wine", text("Şişenin DirectX bileşenini seç")),
        ("bottle hud \(bottle) on|off", text("Metal'in kare hızı göstergesini aç ya da kapat")),
        ("bottle command-key \(bottle) ctrl|mac", text("⌘ tuşu Windows programlarında Ctrl gibi çalışsın ya da Mac'teki gibi kalsın")),
        ("bottle isolate \(bottle) on|off", text("Programların Mac dosyalarına erişimini sandbox ile kapat ya da aç")),
        ("bottle network \(bottle) on|off", text("Yalıtımlı şişenin internetini aç ya da kapat")),
        ("bottle share \(bottle) \(folder)", text("Mac klasörünü şişeyle paylaş")),
        ("bottle drives \(bottle)", text("Şişenin gördüğü Mac klasörlerini listele")),
        ("bottle unshare \(bottle) \(letter)", text("Klasör paylaşımını kaldır")),
        ("bottle snapshot \(bottle) [\(name)]", text("Şişenin anlık görüntüsünü al")),
        ("bottle snapshots \(bottle)", text("Şişenin anlık görüntülerini listele")),
        ("bottle restore \(bottle) \(snapshot)", text("Şişeyi anlık görüntüdeki hâline döndür")),
        ("bottle delete-snapshot \(bottle) \(snapshot)", text("Anlık görüntüyü sil")),
        ("bottle install \(bottle) vcredist|directx|dotnet48", text("Microsoft'un çalışma kitaplığını indir ve şişeye kur")),
        ("bottle report \(bottle) [\(text("<dosya>"))]", text("Sorun raporu oluştur; kişisel bilgiler silinir")),
        ("bottle trash \(bottle)", text("Şişeyi Çöp Sepeti'ne taşı")),
        ("run \(bottle) \(program) [args...]", text("Programı ya da kurulum dosyasını (.exe, .msi, .msp) çalıştır")),
        ("app create \(name) \(bottle) <exe> [args...]", text("Çift tıklanan .app oluştur (~/Applications)")),
    ]
    return "Marasco: \(text("Windows programlarını Mac'te çalıştırır."))\n\n"
        + columns(commands.map { ("  marasco \($0)", $1) })
}

/// İkinci sütunu, dildeki en uzun ilk sütuna göre hizalar.
func columns(_ rows: [(String, String)]) -> String {
    let width = (rows.map(\.0.count).max() ?? 0) + 2
    return rows.map { $0 + String(repeating: " ", count: width - $0.count) + $1 }.joined(separator: "\n")
}

func fail(_ message: String, code: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

/// Bu süreci Wine ile değiştirir; böylece Ctrl-C, terminal girdisi ve çıkış kodu doğrudan çalışır.
func replaceProcess(with invocation: Invocation) -> Never {
    if let directory = invocation.workingDirectory, chdir(directory.path) != 0 {
        fail(text("Klasöre geçilemedi: \(directory.path)"))
    }
    let argv = ([invocation.executable.path] + invocation.arguments).map { strdup($0) } + [nil]
    let envp = invocation.environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
    execve(invocation.executable.path, argv, envp)
    fail(text("Wine başlatılamadı: \(String(cString: strerror(errno)))"))
}

/// Araç uygulamanın Contents/Helpers klasöründe durur; sürüm uygulamanınkidir.
func appVersion() -> String {
    let info = Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "Info.plist")
    let plist = info.flatMap { NSDictionary(contentsOf: $0) }
    return plist?["CFBundleShortVersionString"] as? String ?? "development"
}

func doctor(_ cellar: Cellar) throws {
    let engines = try cellar.engines()
    let system = ProcessInfo.processInfo.operatingSystemVersion
    var rows = [
        ("macOS:", "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)"),
        (text("İşlemci:"), Host.isAppleSilicon ? "Apple silicon" : "Intel"),
    ]
    if Host.isAppleSilicon {
        rows.append(("Rosetta:", Host.isRosettaInstalled
            ? text("kurulu") : text("KURULU DEĞİL (softwareupdate --install-rosetta)")))
    }
    rows += [
        (text("Depo:"), cellar.root.path),
        (text("Motorlar:"), engines.isEmpty ? text("yok") : engines.map(\.name).joined(separator: ", ")),
        (text("Şişeler:"), String(try cellar.bottles().count)),
    ]
    print(columns(rows))
}

let args = Array(CommandLine.arguments.dropFirst())
let cellar = Cellar.standard()

do {
    switch (args.first, args.dropFirst().first, args.count) {
    case ("doctor", _, 1):
        try doctor(cellar)
    case ("engine", "list", 2):
        for engine in try cellar.engines() { print(engine.name) }
    case ("engine", "install", 2), ("engine", "install", 3):
        guard let distributor = args.count == 3 ? WineDistributor(rawValue: args[2]) : .recommended else { fail(usage(), code: 64) }
        let wine = distributor.download
        guard try !cellar.engines().contains(where: { $0.name == wine.name }) else { throw MarascoError.alreadyExists(wine.name) }
        let archive = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).tar.xz")
        defer { try? FileManager.default.removeItem(at: archive) }
        let showsProgress = isatty(STDERR_FILENO) == 1
        try await wine.fetch(to: archive) { value in
            if showsProgress { FileHandle.standardError.write(Data("\r\(Int(value * 100))%".utf8)) }
        }
        if showsProgress { FileHandle.standardError.write(Data("\r".utf8)) }
        try cellar.addEngine(from: archive, name: wine.name)
        print(text("Motor eklendi: \(wine.name)"))
    case ("engine", "add", 4):
        try cellar.addEngine(from: URL(fileURLWithPath: args[3]), name: args[2])
        print(text("Motor eklendi: \(args[2])"))
    case ("bottle", "list", 2):
        for bottle in try cellar.bottles() { print("\(bottle.displayName)\t\(bottle.engine)\t\(bottle.graphics?.rawValue ?? "wine")") }
    case ("bottle", "create", 5):
        guard let preset = Preset(rawValue: args[4]) else { fail(usage(), code: 64) }
        let showsProgress = isatty(STDERR_FILENO) == 1
        try await cellar.createBottle(named: args[2], engine: args[3], preset: preset) { value in
            if showsProgress { FileHandle.standardError.write(Data("\r\(Int(value * 100))%".utf8)) }
        }
        if showsProgress { FileHandle.standardError.write(Data("\r".utf8)) }
        print(text("Şişe hazır: \(args[2])"))
    case ("bottle", "create", 4):
        try cellar.createBottle(named: args[2], engine: args[3])
        print(text("Şişe hazır: \(args[2])"))
    case ("bottle", "trash", 3):
        try cellar.trashBottle(named: cellar.bottle(titled: args[2]).name)
        print(text("Çöp Sepeti'ne taşındı: \(args[2])"))
    case ("bottle", "rename", 4):
        try cellar.renameBottle(named: cellar.bottle(titled: args[2]).name, to: args[3])
        print(text("Şişenin yeni adı: \(args[3])"))
    case ("bottle", "engine", 4):
        try cellar.setEngine(args[3], bottle: cellar.bottle(titled: args[2]).name)
        print(text("\(args[2]) artık \(args[3]) kullanıyor."))
    case ("bottle", "isolate", 4):
        guard ["on", "off"].contains(args[3]) else { fail(usage(), code: 64) }
        try cellar.setIsolated(args[3] == "on", bottle: cellar.bottle(titled: args[2]).name)
        print(args[3] == "on" ? text("Yalıtım açıldı: \(args[2])") : text("Yalıtım kapatıldı: \(args[2])"))
    case ("bottle", "hud", 4):
        guard ["on", "off"].contains(args[3]) else { fail(usage(), code: 64) }
        try cellar.setHUD(args[3] == "on", bottle: cellar.bottle(titled: args[2]).name)
        print(args[3] == "on" ? text("Performans göstergesi açıldı: \(args[2])") : text("Performans göstergesi kapatıldı: \(args[2])"))
    case ("bottle", "command-key", 4):
        guard ["ctrl", "mac"].contains(args[3]) else { fail(usage(), code: 64) }
        try cellar.setCommandAsControl(args[3] == "ctrl", bottle: cellar.bottle(titled: args[2]).name)
        print(args[3] == "ctrl" ? text("⌘ artık Ctrl gibi çalışıyor: \(args[2])") : text("⌘ artık Mac'teki gibi çalışıyor: \(args[2])"))
    case ("bottle", "network", 4):
        guard ["on", "off"].contains(args[3]) else { fail(usage(), code: 64) }
        try cellar.setOnline(args[3] == "on", bottle: cellar.bottle(titled: args[2]).name)
        print(args[3] == "on" ? text("İnternet açıldı: \(args[2])") : text("İnternet kapatıldı: \(args[2])"))
    case ("bottle", "install", 4):
        guard let component = Component(rawValue: args[3]) else { fail(usage(), code: 64) }
        let showsProgress = isatty(STDERR_FILENO) == 1
        try await cellar.installComponent(component, bottle: cellar.bottle(titled: args[2]).name) { value in
            if showsProgress { FileHandle.standardError.write(Data("\r\(Int(value * 100))%".utf8)) }
        }
        if showsProgress { FileHandle.standardError.write(Data("\r".utf8)) }
        print(text("Kuruldu: \(component.title)"))
    case ("bottle", "report", 3...4):
        let bottle = try cellar.bottle(titled: args[2])
        let date = Date().formatted(.iso8601.year().month().day())
        let file = URL(fileURLWithPath: args.count == 4 ? args[3] : "Marasco-\(bottle.displayName)-\(date).txt")
        try cellar.problemReport(bottle: bottle.name, appVersion: appVersion()).write(to: file, atomically: true, encoding: .utf8)
        print(text("Rapor yazıldı: \(file.path)"))
    case ("bottle", "import", 4):
        let added = try cellar.addProgramFolder(URL(fileURLWithPath: args[3], isDirectory: true),
                                                bottle: cellar.bottle(titled: args[2]).name)
        for program in added { print(program.path) }
    case ("bottle", "drives", 3):
        let prefix = WinePrefix(cellar.prefix(of: try cellar.bottle(titled: args[2])))
        for (letter, path) in try prefix.drives().sorted(by: { $0.key < $1.key }) {
            print("\(letter.uppercased()):\t\(path)")
        }
    case ("bottle", "share", 4):
        let prefix = WinePrefix(cellar.prefix(of: try cellar.bottle(titled: args[2])))
        let letter = try prefix.share(URL(fileURLWithPath: args[3], isDirectory: true))
        print(text("Paylaşıldı: \(letter.uppercased() + ":")"))
    case ("bottle", "unshare", 4):
        try WinePrefix(cellar.prefix(of: try cellar.bottle(titled: args[2]))).unshare(args[3])
        print(text("Paylaşım kaldırıldı: \(args[3])"))
    case ("bottle", "snapshot", 3...4):
        let snapshot = try cellar.takeSnapshot(of: cellar.bottle(titled: args[2]).name, label: args.count == 4 ? args[3] : nil)
        print(text("Anlık görüntü alındı: \(snapshot.id)"))
    case ("bottle", "snapshots", 3):
        for snapshot in try cellar.snapshots(of: cellar.bottle(titled: args[2]).name) {
            print("\(snapshot.id)\t\(snapshot.created.formatted(date: .abbreviated, time: .shortened))\t\(snapshot.label ?? "")")
        }
    case ("bottle", "restore", 4):
        try cellar.restoreSnapshot(args[3], bottle: cellar.bottle(titled: args[2]).name)
        print(text("\(args[2]) şişesi \(args[3]) görüntüsüne döndürüldü."))
    case ("bottle", "delete-snapshot", 4):
        try cellar.deleteSnapshot(args[3], bottle: cellar.bottle(titled: args[2]).name)
        print(text("Anlık görüntü silindi: \(args[3])"))
    case ("graphics", "add", 4):
        guard let graphics = Graphics(rawValue: args[2]), graphics != .dxmt else { fail(usage(), code: 64) }
        try cellar.addGraphics(graphics, from: URL(fileURLWithPath: args[3]))
        print(text("Eklendi: \(graphics.rawValue)"))
    case ("bottle", "graphics", 4):
        let graphics = Graphics(rawValue: args[3])
        guard graphics != nil || args[3] == "wine" else { fail(usage(), code: 64) }
        try cellar.setGraphics(graphics, bottle: cellar.bottle(titled: args[2]).name)
        print(text("\(args[2]) artık \(args[3]) kullanıyor."))
    case ("run", _, 3...):
        replaceProcess(with: try cellar.invocation(program: args[2], arguments: Array(args.dropFirst(3)), bottleName: cellar.bottle(titled: args[1]).name))
    case ("app", "create", 5...):
        // Başlatıcı, marasco ile aynı klasörde derlenir.
        guard let tool = Bundle.main.executableURL?.resolvingSymlinksInPath() else { fail(text("marasco'nun yeri bulunamadı.")) }
        let custom = ProcessInfo.processInfo.environment["MARASCO_APPS"] ?? ""
        let folder = custom.isEmpty
            ? URL.homeDirectory.appending(path: "Applications", directoryHint: .isDirectory)
            : URL(fileURLWithPath: custom, isDirectory: true)
        let app = try cellar.createApp(named: args[2], bottle: cellar.bottle(titled: args[3]).name, program: URL(fileURLWithPath: args[4]),
                                       arguments: Array(args.dropFirst(5)),
                                       launcher: tool.deletingLastPathComponent().appending(path: "marasco-launcher"),
                                       in: folder)
        print(text("Uygulama hazır: \(app.path)"))
    case (nil, _, _), ("help", _, _), ("--help", _, _), ("-h", _, _):
        print(usage())
    default:
        fail(usage(), code: 64)
    }
} catch {
    fail(text("Hata: \(error.localizedDescription)"))
}
