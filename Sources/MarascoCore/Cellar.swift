import Foundation

/// Motorların ve şişelerin diskteki deposu.
public struct Cellar {
    public let root: URL
    let fm = FileManager.default

    public init(root: URL) { self.root = root }

    /// MARASCO_HOME ya da ~/Library/Application Support/Marasco
    ///
    /// Uygulamanın eski adı Mahzen'di. Eski klasör varsa taşınmadan kullanılır: şişelerin sürücü bağlantıları
    /// ve paketlenmiş uygulamalar onun tam yolunu tutar.
    public static func standard(environment: [String: String] = ProcessInfo.processInfo.environment,
                                support: URL = .applicationSupportDirectory) -> Cellar {
        if let custom = environment["MARASCO_HOME"], !custom.isEmpty {
            return Cellar(root: URL(fileURLWithPath: custom, isDirectory: true))
        }
        let current = support.appending(path: "Marasco", directoryHint: .isDirectory)
        let legacy = support.appending(path: "Mahzen", directoryHint: .isDirectory)
        let exists = FileManager.default.fileExists(atPath:)
        return Cellar(root: !exists(current.path) && exists(legacy.path) ? legacy : current)
    }

    private var enginesDir: URL { root.appending(path: "Engines", directoryHint: .isDirectory) }
    var bottlesDir: URL { root.appending(path: "Bottles", directoryHint: .isDirectory) }

    // MARK: Motorlar

    public func engines() throws -> [Engine] { try loadAll(in: enginesDir, manifest: "engine.json") }

    public func engine(named name: String) throws -> Engine {
        try load(name, in: enginesDir, manifest: "engine.json")
    }

    /// Bir klasörü ya da tar arşivini motor olarak ekler. Kaynağa dokunmaz.
    @discardableResult
    public func addEngine(from source: URL, name: String) throws -> Engine {
        try Self.validate(name)
        guard fm.fileExists(atPath: source.path) else { throw MarascoError.notFound(source.path) }
        let destination = enginesDir.appending(path: name, directoryHint: .isDirectory)
        guard !fm.fileExists(atPath: destination.path) else { throw MarascoError.alreadyExists(name) }

        // Önce geçici klasörde hazırla ki yarım kalan işlem bozuk motor bırakmasın.
        try fm.createDirectory(at: enginesDir, withIntermediateDirectories: true)
        removeAbandonedEngines()
        let staging = enginesDir.appending(path: ".\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: staging) }
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        let files = staging.appending(path: "files", directoryHint: .isDirectory)

        try unpack(source, to: files)

        guard let wine = findWine(in: files) else { throw MarascoError.noWineBinary(source.path) }
        let engine = Engine(name: name, winePath: "files/" + wine)
        try save(engine, to: staging.appending(path: "engine.json"))
        try fm.moveItem(at: staging, to: destination)
        return engine
    }

    /// Ekleme sürerken kapanan uygulamanın bıraktığı geçici klasörleri siler. Yeniler, süren başka bir eklemeye ait olabilir.
    private func removeAbandonedEngines() {
        let items = (try? fm.contentsOfDirectory(at: enginesDir, includingPropertiesForKeys: [.creationDateKey])) ?? []
        for item in items where UUID(uuidString: String(item.lastPathComponent.dropFirst())) != nil
            && item.lastPathComponent.hasPrefix(".") {
            let created = try? item.resourceValues(forKeys: [.creationDateKey]).creationDate
            if let created, created.timeIntervalSinceNow < -60 * 60 { try? fm.removeItem(at: item) }
        }
    }

    /// Klasörü kopyalar ya da tar arşivini açar.
    private func unpack(_ source: URL, to files: URL) throws {
        var isDirectory: ObjCBool = false
        fm.fileExists(atPath: source.path, isDirectory: &isDirectory)
        if isDirectory.boolValue {
            try fm.copyItem(at: source, to: files)
        } else {
            try fm.createDirectory(at: files, withIntermediateDirectories: true)
            try run(Invocation(executable: URL(fileURLWithPath: "/usr/bin/tar"),
                               arguments: ["-xf", source.path, "-C", files.path],
                               environment: ProcessInfo.processInfo.environment))
        }
    }

    private func findWine(in directory: URL) -> String? {
        guard let items = fm.enumerator(atPath: directory.path) else { return nil }
        let matches = items.compactMap { $0 as? String }.filter {
            "/\($0)".hasSuffix("/bin/wine") || "/\($0)".hasSuffix("/bin/wine64")
        }.filter { fm.isExecutableFile(atPath: directory.appending(path: $0).path) }
        // "wine", "wine64"ten önce gelir.
        return matches.min { ($0.count, $0) < ($1.count, $1) }
    }

    // MARK: Grafik bileşenleri

    private func directory(of graphics: Graphics) -> URL {
        root.appending(path: "Graphics").appending(path: graphics.rawValue, directoryHint: .isDirectory)
    }

    public func isInstalled(_ graphics: Graphics) -> Bool {
        fm.fileExists(atPath: directory(of: graphics).path)
    }

    /// Bileşenin dosyaları: motorun içindekiler, yoksa kullanıcının ekledikleri.
    func files(of graphics: Graphics, backend: any Backend) -> URL? {
        backend.bundledFiles(of: graphics) ?? (isInstalled(graphics) ? directory(of: graphics) : nil)
    }

    /// Şişede seçilebilecek bileşenler. Motor silinmişse yalnızca ayrıca eklenenler.
    public func availableGraphics(for bottle: Bottle) -> [Graphics] {
        let backend = (try? engine(named: bottle.engine)).map(backend(for:))
        return Graphics.allCases.filter { graphics in
            backend.map { files(of: graphics, backend: $0) != nil } ?? isInstalled(graphics)
        }
    }

    /// Bileşeni klasörden ya da tar arşivinden ekler.
    public func addGraphics(_ graphics: Graphics, from source: URL) throws {
        guard fm.fileExists(atPath: source.path) else { throw MarascoError.notFound(source.path) }
        guard !isInstalled(graphics) else { throw MarascoError.alreadyExists(graphics.rawValue) }
        let parent = root.appending(path: "Graphics", directoryHint: .isDirectory)
        let staging = parent.appending(path: ".\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }
        let files = staging.appending(path: "files", directoryHint: .isDirectory)
        try unpack(source, to: files)

        // Arşivler genelde tek bir üst klasör içerir.
        let candidates = [files] + (try fm.contentsOfDirectory(at: files, includingPropertiesForKeys: nil))
        guard let found = candidates.first(where: { folder in
            ["x64", "x32"].allSatisfy { arch in
                graphics.dlls.allSatisfy { fm.fileExists(atPath: folder.appending(path: "\(arch)/\($0).dll").path) }
            }
        }) else { throw MarascoError.invalidGraphics(source.path) }
        try fm.moveItem(at: found, to: directory(of: graphics))
    }

    /// Şişenin DirectX bileşenini seçer; nil, Wine'ın kendisine döner.
    public func setGraphics(_ graphics: Graphics?, bottle name: String) throws {
        var bottle = try bottle(named: name)
        let backend = backend(for: try engine(named: bottle.engine))
        let files = try graphics.map { graphics in
            guard let files = self.files(of: graphics, backend: backend) else {
                throw graphics == .dxmt ? MarascoError.engineWithoutDXMT(bottle.engine) : .graphicsNotInstalled(graphics.rawValue)
            }
            return files
        }
        if let old = bottle.graphics { try backend.installGraphics(old, files: nil, prefix: prefix(of: bottle)) }
        if let graphics {
            do {
                try backend.installGraphics(graphics, files: files, prefix: prefix(of: bottle))
            } catch {
                try? backend.installGraphics(graphics, files: nil, prefix: prefix(of: bottle))
                throw error
            }
        }
        bottle.graphics = graphics
        try save(bottle, to: bottlesDir.appending(path: name).appending(path: "bottle.json"))
    }

    // MARK: Şişeler

    public func bottles() throws -> [Bottle] {
        try loadAll(in: bottlesDir, manifest: "bottle.json")
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    /// Kullanıcının yazdığı adla arar: önce görünen ad, sonra klasör adı.
    public func bottle(titled title: String) throws -> Bottle {
        try bottles().first { $0.displayName == title } ?? bottle(named: title)
    }

    public func bottle(named name: String) throws -> Bottle {
        try load(name, in: bottlesDir, manifest: "bottle.json")
    }

    public func prefix(of bottle: Bottle) -> URL {
        bottlesDir.appending(path: bottle.name).appending(path: "prefix", directoryHint: .isDirectory)
    }

    @discardableResult
    public func createBottle(named name: String, engine engineName: String) throws -> Bottle {
        try Self.validate(name)
        let engine = try engine(named: engineName)
        let backend = backend(for: engine)
        try backend.checkRequirements()

        guard try !bottles().contains(where: { $0.displayName == name }) else { throw MarascoError.alreadyExists(name) }
        // Ad boş olsa da klasörü, sonradan yeniden adlandırılmış bir şişe kullanıyor olabilir.
        var folder = name, number = 2
        while fm.fileExists(atPath: bottlesDir.appending(path: folder).path) { (folder, number) = ("\(name) \(number)", number + 1) }
        let directory = bottlesDir.appending(path: folder, directoryHint: .isDirectory)
        var bottle = Bottle(name: folder, engine: engineName)
        if folder != name { bottle.title = name }
        bottle.isolated = true
        do {
            try fm.createDirectory(at: prefix(of: bottle), withIntermediateDirectories: true)
            try run(backend.invocation(program: "wineboot", arguments: ["--init"], bottle: bottle,
                                       prefix: prefix(of: bottle),
                                       baseEnvironment: ProcessInfo.processInfo.environment))
            // Kurulumun wineserver'ı sandbox dışında; ilk program ona bağlanmasın.
            try stop(backend, prefix: prefix(of: bottle))
            try backend.closeMacAccess(prefix: prefix(of: bottle), shares: [:])
            try save(bottle, to: directory.appending(path: "bottle.json"))
        } catch {
            try? fm.removeItem(at: directory)
            throw error
        }
        return bottle
    }

    /// Şişeyi başka bir motora geçirir. Açık programları kapatır; bir adım başarısız olursa şişeyi eski haline döndürür.
    public func setEngine(_ engineName: String, bottle name: String) throws {
        var bottle = try bottle(named: name)
        guard bottle.engine != engineName else { return }
        let backend = backend(for: try engine(named: engineName))
        try backend.checkRequirements()
        // İki motorun wineserver'ı aynı şişede çalışamaz. Eski motor silinmişse çalışan bir şey de yoktur.
        if (try? engine(named: bottle.engine)) != nil { try stopPrograms(inBottle: name) }

        let directory = bottlesDir.appending(path: name, directoryHint: .isDirectory)
        let prefix = prefix(of: bottle)
        let backup = directory.appending(path: ".prefix-\(UUID().uuidString)", directoryHint: .isDirectory)
        do { try fm.copyItem(at: prefix, to: backup) } catch {
            try? fm.removeItem(at: backup)
            throw error
        }
        do {
            let drives = try WinePrefix(prefix).drives()
            let shares = try WinePrefix(prefix).shares()
            // Eski ayarla oluşturulan şişe bütün diski görür; motor değişirken bu ayara dokunma.
            let isClosed = drives["z"] != "/"
            // Yeni motor Mono'yu z: üzerinden bulur, bu yüzden güncellemeden önce de gerekir.
            if isClosed { try backend.closeMacAccess(prefix: prefix, shares: shares) }
            bottle.engine = engineName
            // --restart olmadan güncelleme, Windows'taki oturum açılışı gibi "Run" kayıtlarını da çalıştırır. Epic Games
            // Launcher orada kendini gizli başlatır; sonra açılan Epic de pencere göstermeden o kopyaya devreder.
            try run(command(program: "wineboot", arguments: ["--update", "--restart"], bottle: bottle, backend: backend,
                            baseEnvironment: ProcessInfo.processInfo.environment))
            // Güncellemenin başlattığı bir şey kalırsa ilk program ona bağlanmasın.
            try stop(backend, prefix: prefix)
            // Güncelleme, kullanıcı klasörlerini yeniden Mac'e bağlayabilir.
            if isClosed { try backend.closeMacAccess(prefix: prefix, shares: shares) }
            if let graphics = bottle.graphics {
                let files = self.files(of: graphics, backend: backend)
                try backend.installGraphics(graphics, files: files, prefix: prefix)
                // Yeni motorda bu bileşen yoksa Wine'ın kendi DirectX'ine dönülür.
                if files == nil { bottle.graphics = nil }
            }
            try save(bottle, to: directory.appending(path: "bottle.json"))
        } catch {
            try? run(backend.stopInvocation(prefix: prefix, baseEnvironment: ProcessInfo.processInfo.environment))
            try fm.removeItem(at: prefix)
            try fm.moveItem(at: backup, to: prefix)
            throw error
        }
        try? fm.removeItem(at: backup)
    }

    /// Yalnızca görünen adı değiştirir. Klasör aynı kaldığı için paketlenmiş uygulamalar çalışmaya devam eder.
    public func renameBottle(named name: String, to title: String) throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        try Self.validate(title)
        var bottle = try bottle(named: name)
        guard try !bottles().contains(where: { $0.name != name && $0.displayName == title }) else {
            throw MarascoError.alreadyExists(title)
        }
        bottle.title = title == name ? nil : title
        try save(bottle, to: bottlesDir.appending(path: name).appending(path: "bottle.json"))
    }

    /// Şişeyi kalıcı silmez, Çöp Sepeti'ne taşır.
    public func trashBottle(named name: String) throws {
        _ = try bottle(named: name)
        try fm.trashItem(at: bottlesDir.appending(path: name), resultingItemURL: nil)
    }

    /// Şişede çalışan bütün Windows programlarını kapatır.
    public func stopPrograms(inBottle name: String) throws {
        let bottle = try bottle(named: name)
        try stop(backend(for: try engine(named: bottle.engine)), prefix: prefix(of: bottle))
    }

    /// Şişedeki bütün Windows programları kapanana kadar bekler.
    public func waitForPrograms(inBottle name: String) throws {
        let bottle = try bottle(named: name)
        let backend = backend(for: try engine(named: bottle.engine))
        try run(backend.waitInvocation(prefix: prefix(of: bottle), baseEnvironment: ProcessInfo.processInfo.environment))
    }

    func stop(_ backend: any Backend, prefix: URL) throws {
        let stop = backend.stopInvocation(prefix: prefix, baseEnvironment: ProcessInfo.processInfo.environment)
        // wineserver, kapatılacak bir şey yoksa 1 döndürür; bu hata değildir.
        do { try run(stop) } catch MarascoError.commandFailed(_, 1) {}
    }

    /// Yalıtımı açar ya da kapatır. Çalışan wineserver eski kurallarla sürdüğü için açık programları kapatır.
    public func setIsolated(_ isolated: Bool, bottle name: String) throws {
        var bottle = try bottle(named: name)
        guard bottle.isIsolated != isolated else { return }
        let backend = backend(for: try engine(named: bottle.engine))
        try stop(backend, prefix: prefix(of: bottle))
        if isolated {
            // Eski ayarla oluşturulan şişe bütün diski paylaşır; o bağlantı kalırsa yalıtımın anlamı olmaz.
            let shares = try WinePrefix(prefix(of: bottle)).shares().filter { $0.value != "/" }
            try backend.closeMacAccess(prefix: prefix(of: bottle), shares: shares)
        }
        bottle.isolated = isolated
        try save(bottle, to: bottlesDir.appending(path: name).appending(path: "bottle.json"))
    }

    /// İnterneti açar ya da kapatır. Kural sandbox'la uygulandığı için yalnızca yalıtımlı şişelerde olur; açık
    /// programlar kapatılır.
    public func setOnline(_ online: Bool, bottle name: String) throws {
        var bottle = try bottle(named: name)
        guard bottle.isOffline == online else { return }
        guard bottle.isIsolated || online else { throw MarascoError.needsIsolation(bottle.displayName) }
        try stop(backend(for: try engine(named: bottle.engine)), prefix: prefix(of: bottle))
        bottle.offline = online ? nil : true
        try save(bottle, to: bottlesDir.appending(path: name).appending(path: "bottle.json"))
    }

    /// Metal'in kare hızı göstergesini açar ya da kapatır; programların bir sonraki açılışında geçerli olur.
    public func setHUD(_ shown: Bool, bottle name: String) throws {
        var bottle = try bottle(named: name)
        bottle.hud = shown ? true : nil
        try save(bottle, to: bottlesDir.appending(path: name).appending(path: "bottle.json"))
    }

    /// ⌘ tuşlarını Windows programlarına Ctrl olarak gönderir: ⌘C kopyalar, ⌘V yapıştırır. Ayar Wine'ın Mac sürücüsünündür
    /// ve şişenin kayıt defterinde durur; açık programlar kapatılır, çünkü sürücü onu yalnızca açılışta okur.
    public func setCommandAsControl(_ enabled: Bool, bottle name: String) throws {
        var bottle = try bottle(named: name)
        let backend = backend(for: try engine(named: bottle.engine))
        try stop(backend, prefix: prefix(of: bottle))
        let value = enabled ? "\"y\"" : "-"
        let text = "Windows Registry Editor Version 5.00\r\n\r\n[HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]\r\n"
            + "\"LeftCommandIsCtrl\"=\(value)\r\n\"RightCommandIsCtrl\"=\(value)\r\n"
        // Yalıtımlı şişe yalnızca kendi dosyalarını açabilir; dosya şişenin içine yazılır.
        let file = "marasco-keyboard-\(UUID().uuidString).reg"
        let url = prefix(of: bottle).appending(path: "drive_c/windows/temp").appending(path: file)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        defer { try? fm.removeItem(at: url) }
        try run(try invocation(program: "regedit", arguments: ["/S", "C:\\windows\\temp\\\(file)"], bottleName: name))
        bottle.commandIsControl = enabled ? true : nil
        try save(bottle, to: bottlesDir.appending(path: name).appending(path: "bottle.json"))
    }

    /// Kullanıcının listeye eklediği programlar. Silinmiş dosyalar atlanır.
    public func listedPrograms(of bottle: Bottle) -> [ListedProgram] {
        let drive = prefix(of: bottle).appending(path: "drive_c", directoryHint: .isDirectory)
        return (bottle.programs ?? []).compactMap { path in
            let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : drive.appending(path: path, directoryHint: .notDirectory)
            guard fm.fileExists(atPath: url.path) else { return nil }
            let settings = bottle.settings?[path]
            return ListedProgram(url: url, name: settings?.name,
                                 icon: settings?.icon.flatMap { try? Data(contentsOf: iconsDir(of: bottle.name).appending(path: $0)) },
                                 arguments: settings?.arguments ?? [])
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func iconsDir(of bottle: String) -> URL {
        bottlesDir.appending(path: bottle).appending(path: "Icons", directoryHint: .isDirectory)
    }

    /// Programın bottle.json'daki yolu.
    private func storedPath(of program: URL, in bottle: Bottle) -> String {
        let drive = prefix(of: bottle).appending(path: "drive_c").standardizedFileURL.path + "/"
        let path = program.standardizedFileURL.path
        return path.hasPrefix(drive) ? String(path.dropFirst(drive.count)) : path
    }

    /// Programın listedeki adını, simgesini ve başlatma seçeneklerini kaydeder. Programın dosyası değişmez.
    public func saveSettings(of program: ListedProgram, bottle bottleName: String) throws {
        var bottle = try bottle(named: bottleName)
        let path = storedPath(of: program.url, in: bottle)
        let old = bottle.settings?[path]?.icon
        let name = program.name.trimmingCharacters(in: .whitespacesAndNewlines)
        var settings = ProgramSettings()
        if !name.isEmpty, name != ListedProgram.defaultName(of: program.url) { settings.name = name }
        if !program.arguments.isEmpty { settings.arguments = program.arguments }
        if let icon = program.icon {
            let folder = iconsDir(of: bottleName), file = "\(UUID().uuidString).icns"
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try icon.write(to: folder.appending(path: file), options: .atomic)
            settings.icon = file
        }
        bottle.settings = (bottle.settings ?? [:]).merging([path: settings]) { _, new in new }
        try save(bottle, to: bottlesDir.appending(path: bottleName).appending(path: "bottle.json"))
        if let old { try? fm.removeItem(at: iconsDir(of: bottleName).appending(path: old)) }
    }

    /// Listede görünecek programları belirler; dosyalara dokunmaz.
    public func setListedPrograms(_ programs: [URL], bottle name: String) throws {
        var bottle = try bottle(named: name)
        var paths: [String] = []
        for path in programs.map({ storedPath(of: $0, in: bottle) }) where !paths.contains(path) { paths.append(path) }
        bottle.programs = paths
        try save(bottle, to: bottlesDir.appending(path: name).appending(path: "bottle.json"))
    }

    /// Şişeye kurulmuş programlar. Windows klasörü ve Wine'ın kendi programları listelenmez.
    public func programs(inBottle name: String) throws -> [URL] {
        let drive = prefix(of: try bottle(named: name)).appending(path: "drive_c", directoryHint: .isDirectory)
        guard fm.fileExists(atPath: drive.path) else { return [] }
        let skipped: Set = ["windows", "users", "programdata"]
        var result: [URL] = []
        for folder in try fm.contentsOfDirectory(at: drive, includingPropertiesForKeys: nil)
        where !skipped.contains(folder.lastPathComponent.lowercased()) {
            result += programs(in: folder)
        }
        return result.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    private func programs(in folder: URL) -> [URL] {
        guard let items = fm.enumerator(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return [] }
        var result: [URL] = []
        for case let file as URL in items {
            if items.level >= 5 { items.skipDescendants() }
            if file.pathExtension.lowercased() == "exe", !isWineBuiltin(file) { result.append(file) }
        }
        return result
    }

    /// Kurulum gerektirmeyen bir programın klasörünü Program Files'a kopyalar ve içindeki programları döndürür.
    public func addProgramFolder(_ source: URL, bottle name: String) throws -> [URL] {
        let files = prefix(of: try bottle(named: name)).appending(path: "drive_c/Program Files", directoryHint: .isDirectory)
        let source = source.standardizedFileURL.resolvingSymlinksInPath()
        // Şişeyi de içeren bir klasör (örneğin ev klasörü) kendi içine kopyalanmasın.
        let inside = (files.standardizedFileURL.resolvingSymlinksInPath().path + "/").hasPrefix(source.path + "/")
        guard !inside, !programs(in: source).isEmpty else { throw MarascoError.noProgramInFolder(source.lastPathComponent) }
        let destination = files.appending(path: source.lastPathComponent, directoryHint: .isDirectory)
        guard !fm.fileExists(atPath: destination.path) else { throw MarascoError.alreadyExists(source.lastPathComponent) }

        // Yarım kalan kopya program gibi görünmesin.
        try fm.createDirectory(at: files, withIntermediateDirectories: true)
        let staging = files.appending(path: ".\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: staging) }
        try fm.copyItem(at: source, to: staging)
        try fm.moveItem(at: staging, to: destination)
        return programs(in: destination)
    }

    /// Wine kendi dosyalarını DOS başlığından hemen sonra "Wine builtin/placeholder DLL" ile işaretler.
    private func isWineBuiltin(_ file: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return false }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: 0x60), head.count > 0x45 else { return false }
        return head[0x40...].starts(with: Data("Wine ".utf8))
    }

    /// Programı şişede başlatacak komutu hazırlar.
    public func invocation(program: String, arguments: [String], bottleName: String,
                           baseEnvironment: [String: String] = ProcessInfo.processInfo.environment) throws -> Invocation {
        let bottle = try bottle(named: bottleName)
        let backend = backend(for: try engine(named: bottle.engine))
        try backend.checkRequirements()
        return try command(program: program, arguments: arguments, bottle: bottle, backend: backend, baseEnvironment: baseEnvironment)
    }

    private func command(program: String, arguments: [String], bottle: Bottle, backend: any Backend,
                         baseEnvironment: [String: String]) throws -> Invocation {
        let prefix = prefix(of: bottle)
        let plain = backend.invocation(program: program, arguments: arguments, bottle: bottle, prefix: prefix,
                                       baseEnvironment: baseEnvironment)
        guard bottle.isIsolated else { return plain }
        return try backend.isolate(plain, program: program, prefix: prefix, shares: WinePrefix(prefix).drives(),
                                   offline: bottle.isOffline)
    }

    // MARK: Yardımcılar

    func backend(for engine: Engine) -> any Backend {
        WineBackend(wine: enginesDir.appending(path: engine.name).appending(path: engine.winePath))
    }

    static func validate(_ name: String) throws {
        guard !name.isEmpty, !name.hasPrefix("."), !name.hasPrefix("-"),
              !name.contains(where: { "/:\0\n".contains($0) })
        else { throw MarascoError.invalidName(name) }
    }

    func run(_ invocation: Invocation, quiet: Bool = false) throws {
        let process = Process()
        process.executableURL = invocation.executable
        process.arguments = invocation.arguments
        process.environment = invocation.environment
        process.currentDirectoryURL = invocation.workingDirectory
        if quiet { process.standardError = FileHandle.nullDevice }
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw MarascoError.commandFailed(invocation.executable.lastPathComponent, process.terminationStatus)
        }
    }

    func save(_ value: some Encodable, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(value).write(to: url, options: .atomic)
    }

    private func load<T: Decodable>(_ name: String, in directory: URL, manifest: String) throws -> T {
        try Self.validate(name)
        let url = directory.appending(path: name).appending(path: manifest)
        guard fm.fileExists(atPath: url.path) else { throw MarascoError.notFound(name) }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }

    /// Okunamayan bir dosya, örneğin daha yeni bir sürümün yazdığı bir ayar, ötekileri gizlemesin. Dosyaya dokunulmaz:
    /// yeni sürüm onu yine okuyabilir.
    private func loadAll<T: Decodable>(in directory: URL, manifest: String) throws -> [T] {
        guard fm.fileExists(atPath: directory.path) else { return [] }
        return try fm.contentsOfDirectory(atPath: directory.path).sorted()
            .filter { !$0.hasPrefix(".") && fm.fileExists(atPath: directory.appending(path: $0).appending(path: manifest).path) }
            .compactMap { try? load($0, in: directory, manifest: manifest) }
    }
}
