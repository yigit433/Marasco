import Foundation

/// Paketlenmiş uygulamanın neyi nasıl başlatacağı. Contents/Resources/marasco.json içinde durur.
public struct AppConfig: Codable, Equatable, Sendable {
    public var home: String
    public var bottle: String
    public var program: String
    public var arguments: [String]

    static let fileName = "marasco.json"

    /// Çalışan .app'in ayarını okur.
    public static func load(from bundle: Bundle = .main) throws -> AppConfig {
        guard let url = bundle.resourceURL?.appending(path: fileName),
              FileManager.default.fileExists(atPath: url.path) else { throw MarascoError.notFound(fileName) }
        return try JSONDecoder().decode(AppConfig.self, from: Data(contentsOf: url))
    }

    public func invocation() throws -> Invocation {
        guard FileManager.default.fileExists(atPath: program) else { throw MarascoError.notFound(program) }
        return try Cellar(root: URL(fileURLWithPath: home, isDirectory: true))
            .invocation(program: program, arguments: arguments, bottleName: bottle)
    }
}

extension Cellar {
    /// Programı çift tıklanan bir .app haline getirir. Wine içine gömülmez; uygulama bu depoyu kullanır.
    public func createApp(named name: String, bottle bottleName: String, program: URL, arguments: [String] = [], icon: Data? = nil,
                          launcher: URL, in folder: URL) throws -> URL {
        try Self.validate(name)
        let bottle = try bottle(named: bottleName)
        let fm = FileManager.default
        for file in [program, launcher] where !fm.fileExists(atPath: file.path) {
            throw MarascoError.notFound(file.path)
        }
        // Kurulum dosyası her açılışta yeniden kurardı; paketlenecek olan, kurulan programdır.
        guard InstallerPackage(program) == nil else { throw MarascoError.notAProgram(program.lastPathComponent) }
        // Şişenin göremediği program hiç açılmazdı; bunu şimdi söyle.
        if bottle.isIsolated { _ = try invocation(program: program.path, arguments: [], bottleName: bottle.name) }
        let app = folder.appending(path: "\(name).app", directoryHint: .isDirectory)
        guard !fm.fileExists(atPath: app.path) else { throw MarascoError.alreadyExists(app.path) }

        // Geçici yerde hazırla ki yarım kalan işlem bozuk uygulama bırakmasın.
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let staging = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
        defer { try? fm.removeItem(at: staging) }
        let draft = staging.appending(path: app.lastPathComponent, directoryHint: .isDirectory)
        let contents = draft.appending(path: "Contents", directoryHint: .isDirectory)
        let resources = contents.appending(path: "Resources", directoryHint: .isDirectory)
        try fm.createDirectory(at: contents.appending(path: "MacOS"), withIntermediateDirectories: true)
        try fm.createDirectory(at: resources, withIntermediateDirectories: true)

        try fm.copyItem(at: launcher, to: contents.appending(path: "MacOS/launcher"))
        let config = AppConfig(home: root.standardizedFileURL.path, bottle: bottle.name,
                               program: program.standardizedFileURL.path, arguments: arguments)
        try save(config, to: resources.appending(path: AppConfig.fileName))

        var info: [String: Any] = [
            "CFBundleExecutable": "launcher",
            "CFBundleIdentifier": "marasco.app.\(UUID().uuidString.lowercased())",
            "CFBundleName": name,
            "CFBundleDisplayName": name,
            "CFBundlePackageType": "APPL",
            "CFBundleInfoDictionaryVersion": "6.0",
            "CFBundleShortVersionString": "1.0",
            "CFBundleVersion": "1",
            "LSMinimumSystemVersion": "14.0",
            "NSHighResolutionCapable": true,
            // Dock simgesini Wine penceresi gösterir; başlatıcı ikinci bir simge eklemesin.
            "LSUIElement": true,
        ]
        // Başlatıcının hata pencereleri, paketlendiği dilde açılır.
        if let strings = Translations.folder {
            try fm.copyItem(at: strings, to: resources.appending(path: strings.lastPathComponent))
            info["CFBundleDevelopmentRegion"] = strings.deletingPathExtension().lastPathComponent
        }
        if let icon = icon ?? ProgramIcon.icns(fromProgram: program) {
            try icon.write(to: resources.appending(path: "icon.icns"))
            info["CFBundleIconFile"] = "icon"
        }
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appending(path: "Info.plist"))

        // codesign her seferinde "replacing existing signature" yazar; sonucu çıkış kodundan anlarız.
        try run(Invocation(executable: URL(fileURLWithPath: "/usr/bin/codesign"),
                           arguments: ["--force", "--sign", "-", draft.path],
                           environment: ProcessInfo.processInfo.environment), quiet: true)
        try fm.moveItem(at: draft, to: app)
        return app
    }
}
