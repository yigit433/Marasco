import Foundation
import MarascoCore

let usage = """
    Marasco: Windows programlarını macOS'ta çalıştırır.

    marasco doctor                          Sistemi denetle
    marasco engine add <ad> <klasör|arşiv>  Wine motoru ekle
    marasco engine list                     Motorları listele
    marasco bottle create <ad> <motor>      Yeni şişe oluştur
    marasco bottle list                     Şişeleri listele
    marasco bottle trash <ad>               Şişeyi Çöp Sepeti'ne taşı
    marasco bottle drives <ad>              Şişenin gördüğü Mac klasörlerini listele
    marasco bottle share <ad> <klasör>      Mac klasörünü şişeyle paylaş
    marasco bottle unshare <ad> <harf>      Paylaşımı kaldır
    marasco graphics add dxvk <klasör|arşiv>
                                           DXVK'yi (DirectX 10/11 → Vulkan) ekle
    marasco bottle graphics <ad> dxvk|wine  Şişenin DirectX bileşenini seç
    marasco run <şişe> <program> [args...]  Programı ya da kurulum dosyasını (.exe, .msi, .msp) çalıştır
    marasco app create <ad> <şişe> <exe> [args...]
                                           Çift tıklanan .app oluştur (~/Applications)
    """

func fail(_ message: String, code: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

/// Bu süreci Wine ile değiştirir; böylece Ctrl-C, terminal girdisi ve çıkış kodu doğrudan çalışır.
func replaceProcess(with invocation: Invocation) -> Never {
    if let directory = invocation.workingDirectory, chdir(directory.path) != 0 {
        fail("Klasöre geçilemedi: \(directory.path)")
    }
    let argv = ([invocation.executable.path] + invocation.arguments).map { strdup($0) } + [nil]
    let envp = invocation.environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
    execve(invocation.executable.path, argv, envp)
    fail("Wine başlatılamadı: \(String(cString: strerror(errno)))")
}

func doctor(_ cellar: Cellar) throws {
    let engines = try cellar.engines()
    print("macOS:    \(ProcessInfo.processInfo.operatingSystemVersionString)")
    print("İşlemci:  \(Host.isAppleSilicon ? "Apple silicon" : "Intel")")
    if Host.isAppleSilicon {
        print("Rosetta:  \(Host.isRosettaInstalled ? "kurulu" : "KURULU DEĞİL (softwareupdate --install-rosetta)")")
    }
    print("Depo:     \(cellar.root.path)")
    print("Motorlar: \(engines.isEmpty ? "yok" : engines.map(\.name).joined(separator: ", "))")
    print("Şişeler:  \(try cellar.bottles().count)")
}

let args = Array(CommandLine.arguments.dropFirst())
let cellar = Cellar.standard()

do {
    switch (args.first, args.dropFirst().first, args.count) {
    case ("doctor", _, 1):
        try doctor(cellar)
    case ("engine", "list", 2):
        for engine in try cellar.engines() { print(engine.name) }
    case ("engine", "add", 4):
        try cellar.addEngine(from: URL(fileURLWithPath: args[3]), name: args[2])
        print("Motor eklendi: \(args[2])")
    case ("bottle", "list", 2):
        for bottle in try cellar.bottles() { print("\(bottle.name)\t\(bottle.engine)\t\(bottle.graphics?.rawValue ?? "wine")") }
    case ("bottle", "create", 4):
        try cellar.createBottle(named: args[2], engine: args[3])
        print("Şişe hazır: \(args[2])")
    case ("bottle", "trash", 3):
        try cellar.trashBottle(named: args[2])
        print("Çöp Sepeti'ne taşındı: \(args[2])")
    case ("bottle", "drives", 3):
        let prefix = WinePrefix(cellar.prefix(of: try cellar.bottle(named: args[2])))
        for (letter, path) in try prefix.drives().sorted(by: { $0.key < $1.key }) {
            print("\(letter.uppercased()):\t\(path)")
        }
    case ("bottle", "share", 4):
        let prefix = WinePrefix(cellar.prefix(of: try cellar.bottle(named: args[2])))
        let letter = try prefix.share(URL(fileURLWithPath: args[3], isDirectory: true))
        print("Paylaşıldı: \(letter.uppercased()):")
    case ("bottle", "unshare", 4):
        try WinePrefix(cellar.prefix(of: try cellar.bottle(named: args[2]))).unshare(args[3])
        print("Paylaşım kaldırıldı: \(args[3])")
    case ("graphics", "add", 4):
        guard let graphics = Graphics(rawValue: args[2]) else { fail(usage, code: 64) }
        try cellar.addGraphics(graphics, from: URL(fileURLWithPath: args[3]))
        print("Eklendi: \(graphics.rawValue)")
    case ("bottle", "graphics", 4):
        let graphics = Graphics(rawValue: args[3])
        guard graphics != nil || args[3] == "wine" else { fail(usage, code: 64) }
        try cellar.setGraphics(graphics, bottle: args[2])
        print("\(args[2]) artık \(args[3]) kullanıyor.")
    case ("run", _, 3...):
        replaceProcess(with: try cellar.invocation(program: args[2], arguments: Array(args.dropFirst(3)), bottleName: args[1]))
    case ("app", "create", 5...):
        // Başlatıcı, marasco ile aynı klasörde derlenir.
        guard let tool = Bundle.main.executableURL?.resolvingSymlinksInPath() else { fail("marasco'nun yeri bulunamadı.") }
        let custom = ProcessInfo.processInfo.environment["MARASCO_APPS"] ?? ""
        let folder = custom.isEmpty
            ? URL.homeDirectory.appending(path: "Applications", directoryHint: .isDirectory)
            : URL(fileURLWithPath: custom, isDirectory: true)
        let app = try cellar.createApp(named: args[2], bottle: args[3], program: URL(fileURLWithPath: args[4]),
                                       arguments: Array(args.dropFirst(5)),
                                       launcher: tool.deletingLastPathComponent().appending(path: "marasco-launcher"),
                                       in: folder)
        print("Uygulama hazır: \(app.path)")
    case (nil, _, _), ("help", _, _), ("--help", _, _), ("-h", _, _):
        print(usage)
    default:
        fail(usage, code: 64)
    }
} catch {
    fail("Hata: \(error.localizedDescription)")
}
