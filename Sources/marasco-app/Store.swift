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
    /// Süren indirmenin 0 ile 1 arasındaki ilerlemesi; indirme yoksa nil.
    @Published private(set) var progress: Double?
    @Published private(set) var errorMessage: String?
    @Published var showsError = false

    let cellar = Cellar.standard()
    private var download: Task<Void, any Error>?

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

    /// Arşivi elle ekleyenlerde motorun adı, dosyanın adı olabilir.
    func isInstalled(_ distributor: WineDistributor) -> Bool { distributor.isInstalled(in: engines) }

    func installWine(from distributor: WineDistributor = .recommended) async {
        guard busy == nil else { return }
        let wine = distributor.download
        let archive = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).tar.xz")
        defer { try? FileManager.default.removeItem(at: archive) }
        busy = String(localized: "Wine indiriliyor…")
        progress = 0
        let task = Task.detached {
            try await wine.fetch(to: archive) { value in
                Task { @MainActor in if self.progress != nil { self.progress = value } }
            }
        }
        download = task
        let result = await task.result
        (busy, progress, download) = (nil, nil, nil)
        switch result {
        case .success: await perform("Motor ekleniyor…") { try $0.addEngine(from: archive, name: wine.name) }
        case .failure(is CancellationError): break
        case .failure(let error): show(error)
        }
    }

    func cancelDownload() { download?.cancel() }

    /// Hazır ayarlı şişe; başarılıysa şişenin klasör adını döndürür.
    func create(_ name: String, engine: String, preset: Preset) async -> String? {
        guard busy == nil else { return nil }
        let root = cellar.root
        busy = String(localized: "“\(name)” oluşturuluyor…")
        progress = 0
        let task = Task.detached {
            try await Cellar(root: root).createBottle(named: name, engine: engine, preset: preset) { value in
                Task { @MainActor in if self.progress != nil { self.progress = value < 1 ? value : nil } }
            }
        }
        // İptal düğmesi download'ı iptal eder; bu da asıl işe iletilir.
        download = Task { try await withTaskCancellationHandler { _ = try await task.value } onCancel: { task.cancel() } }
        let result = await task.result
        (busy, progress, download) = (nil, nil, nil)
        reload()
        switch result {
        case .success(let bottle): return bottle.name
        case .failure(is CancellationError): return nil
        case .failure(let error): show(error); return nil
        }
    }

    /// İndirme sürerken ilerleme gösterilir ve iptal edilebilir; kurulum başlayınca iptal etkisizdir.
    func install(_ component: Component, in bottle: Bottle) async {
        guard busy == nil else { return }
        let name = bottle.name, root = cellar.root
        busy = String(localized: "\(component.title) kuruluyor…")
        progress = 0
        let task = Task.detached {
            try await Cellar(root: root).installComponent(component, bottle: name) { value in
                Task { @MainActor in if self.progress != nil { self.progress = value < 1 ? value : nil } }
            }
        }
        download = task
        let result = await task.result
        (busy, progress, download) = (nil, nil, nil)
        reload()
        switch result {
        case .success, .failure(is CancellationError): break
        case .failure(let error): show(error)
        }
    }

    /// `logging` açıksa Wine'ın hataları şişenin Logs klasörüne yazılır; sorun raporu onları da içerir.
    func run(_ program: URL, arguments: [String] = [], in bottle: Bottle, logging: Bool = false) {
        attempt {
            var environment = ProcessInfo.processInfo.environment
            if logging { environment["WINEDEBUG"] = Cellar.loggingDebug }
            let invocation = try cellar.invocation(program: program.path, arguments: arguments, bottleName: bottle.name,
                                                   baseEnvironment: environment)
            let entry = Running(bottle: bottle.name, program: program)
            let process = Process()
            process.executableURL = invocation.executable
            process.arguments = invocation.arguments
            process.environment = invocation.environment
            process.currentDirectoryURL = invocation.workingDirectory
            // Yalıtımlı program dosyaya yazamaz; çıktıyı boru üzerinden Marasco yazar.
            let log = logging ? try Self.openLog(cellar.logFile(for: program, bottle: bottle.name)) : nil
            let pipe = logging ? Pipe() : nil
            if let log, let pipe {
                process.standardOutput = pipe
                process.standardError = pipe
                pipe.fileHandleForReading.readabilityHandler = { handle in
                    Self.append(handle.availableData, to: log)
                }
            }
            process.terminationHandler = { _ in
                if let log, let reader = pipe?.fileHandleForReading {
                    reader.readabilityHandler = nil
                    Self.append((try? reader.readToEnd()) ?? Data(), to: log)
                    try? log.close()
                }
                Task { @MainActor in await self.finished(entry) }
            }
            try process.run()
            running.append(entry)
        }
    }

    /// Başlatıcılar asıl programı açıp kapanır. Şişenin son programıysa, açtıkları da kapanana kadar listede kalır.
    private func finished(_ entry: Running) async {
        if !running.contains(where: { $0.bottle == entry.bottle && $0.id != entry.id }) {
            let root = cellar.root
            await Task.detached { try? Cellar(root: root).waitForPrograms(inBottle: entry.bottle) }.value
        }
        running.removeAll { $0.id == entry.id }
    }

    /// Çok konuşan bir program diski doldurmasın.
    nonisolated private static func append(_ data: Data, to log: FileHandle) {
        guard !data.isEmpty, ((try? log.offset()) ?? 0) < 50_000_000 else { return }
        try? log.write(contentsOf: data)
    }

    private static func openLog(_ file: URL) throws -> FileHandle {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: file.path, contents: nil)
        return try FileHandle(forWritingTo: file)
    }

    /// Sorun raporunu seçilen yere yazar ve Finder'da gösterir.
    func saveReport(for bottle: Bottle) {
        let panel = NSSavePanel()
        let date = Date().formatted(.iso8601.year().month().day())
        panel.nameFieldStringValue = "Marasco-\(bottle.displayName)-\(date).txt"
        panel.message = String(localized: "Rapor, şişenin ayarlarını ve son günlükleri içerir. Kullanıcı adın, e-postalar ve erişim anahtarları silinir; göndermeden önce yine de göz at.")
        guard panel.runModal() == .OK, let file = panel.url else { return }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        attempt {
            try cellar.problemReport(bottle: bottle.name, appVersion: version).write(to: file, atomically: true, encoding: .utf8)
            NSWorkspace.shared.activateFileViewerSelecting([file])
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
