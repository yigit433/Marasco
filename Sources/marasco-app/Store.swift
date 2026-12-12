import AppKit
import MarascoCore

/// Arayüzün durumu. Uzun işler arka planda, çekirdek kitaplığıyla yapılır.
@MainActor
final class Store: ObservableObject {
    struct Running: Identifiable {
        let id = UUID()
        let bottle: String
        let program: URL
    }

    @Published private(set) var engines: [Engine] = []
    @Published private(set) var bottles: [Bottle] = []
    @Published private(set) var installedGraphics: [Graphics] = []
    @Published private(set) var running: [Running] = []
    @Published private(set) var needsRosetta = false
    /// Süren işin açıklaması; nil ise boşta.
    @Published private(set) var busy: String?
    @Published private(set) var errorMessage: String?
    @Published var showsError = false

    let cellar = Cellar.standard()

    func reload() {
        needsRosetta = Host.isAppleSilicon && !Host.isRosettaInstalled
        attempt {
            engines = try cellar.engines()
            bottles = try cellar.bottles()
            installedGraphics = Graphics.allCases.filter(cellar.isInstalled)
        }
    }

    func attempt(_ work: () throws -> Void) {
        do { try work() } catch { show(error) }
    }

    func show(_ error: any Error) {
        errorMessage = error.localizedDescription
        showsError = true
    }

    /// İşi arka planda yapar. Başarılıysa true döner, değilse hatayı gösterir.
    @discardableResult
    func perform(_ message: LocalizedStringResource, _ work: @escaping @Sendable (Cellar) async throws -> Void) async -> Bool {
        guard busy == nil else { return false }
        busy = String(localized: message)
        defer { busy = nil }
        let root = cellar.root
        let result = await Task.detached { try await work(Cellar(root: root)) }.result
        reload()
        if case .failure(let error) = result {
            show(error)
            return false
        }
        return true
    }

    func run(_ program: URL, arguments: [String] = [], in bottle: Bottle) {
        attempt {
            let invocation = try cellar.invocation(program: program.path, arguments: arguments, bottleName: bottle.name)
            let entry = Running(bottle: bottle.name, program: program)
            let process = Process()
            process.executableURL = invocation.executable
            process.arguments = invocation.arguments
            process.environment = invocation.environment
            process.currentDirectoryURL = invocation.workingDirectory
            process.terminationHandler = { _ in
                Task { @MainActor in self.running.removeAll { $0.id == entry.id } }
            }
            try process.run()
            running.append(entry)
        }
    }

    /// Paketlenen uygulamalara kopyalanan başlatıcı.
    var launcher: URL {
        let bundled = Bundle.main.bundleURL.appending(path: "Contents/Helpers/marasco-launcher")
        if FileManager.default.fileExists(atPath: bundled.path) { return bundled }
        return Bundle.main.bundleURL.appending(path: "marasco-launcher")  // swift run ile açıldığında
    }
}

@MainActor
func choose(_ message: LocalizedStringResource, folders: Bool = false, files: Bool = true) -> URL? {
    let panel = NSOpenPanel()
    panel.message = String(localized: message)
    panel.prompt = String(localized: "Seç")
    panel.canChooseDirectories = folders
    panel.canChooseFiles = files
    return panel.runModal() == .OK ? panel.url : nil
}
