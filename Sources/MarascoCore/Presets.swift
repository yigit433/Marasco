import Foundation

/// Bir başlatıcıyı kurulu getiren şişe. Yalnızca Marasco'nun motoruyla denenip çalışanlar burada.
/// Epic Games Launcher ve GOG Galaxy henüz yok: biri ilk açılışta giriş sayfasına ulaşmıyor, diğerinin hizmeti başlamıyor.
public enum Preset: String, CaseIterable, Codable, Sendable {
    case steam

    /// Ürün adları çevrilmez.
    public var title: String {
        switch self {
        case .steam: "Steam"
        }
    }

    /// Valve bu adreste her zaman en yeni kurulum dosyasını verir; dosya değişirse özet tutmaz ve kurulum durur.
    /// Kurulum dosyası küçük bir önyükleyicidir: Steam'in kendisini ilk açılışta Valve'den indirir.
    var installer: Download {
        switch self {
        case .steam:
            Download(name: "SteamSetup.exe", version: "3.0", size: 2_380_800,
                     url: URL(string: "https://cdn.cloudflare.steamstatic.com/client/installer/SteamSetup.exe")!,
                     sha256: "7d3654531c32d941b8cae81c4137fc542172bfa9635f169cb392f245a0a12bcb")
        }
    }

    var arguments: [String] {
        switch self {
        case .steam: ["/S"]
        }
    }

    /// Steam'in arayüzü DXMT ile çizilmiyor; Wine'ın DirectX'i ile giriş penceresi birkaç saniyede açılır.
    var graphics: Graphics? {
        switch self {
        case .steam: nil
        }
    }

    /// C: sürücüsüne göre yolu.
    var program: String {
        switch self {
        case .steam: "Program Files (x86)/Steam/Steam.exe"
        }
    }
}

extension Cellar {
    /// Şişeyi oluşturur, başlatıcıyı indirip kurar ve program listesine ekler. Bir adım başarısız olursa şişe silinir.
    @discardableResult
    public func createBottle(named name: String, engine: String, preset: Preset,
                             progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws -> Bottle {
        try await createBottle(named: name, engine: engine, preset: preset, installer: preset.installer, progress: progress)
    }

    /// `isolated` yalnızca testler içindir: sandbox, sahte Wine'ın betiğini çalıştırmaz.
    func createBottle(named name: String, engine: String, preset: Preset, installer: Download, isolated: Bool = true,
                      progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws -> Bottle {
        // Önce indirilir: bağlantı yoksa boş bir şişe kalmaz.
        let file = try await fetch([installer], progress: progress)[0]
        let bottle = try createBottle(named: name, engine: engine)
        do {
            if !isolated { try setIsolated(false, bottle: bottle.name) }
            if let graphics = preset.graphics { try setGraphics(graphics, bottle: bottle.name) }
            let prefix = prefix(of: bottle)
            let work = prefix.appending(path: "drive_c/windows/temp/marasco-\(UUID().uuidString)", directoryHint: .isDirectory)
            try fm.createDirectory(at: work, withIntermediateDirectories: true)
            defer { try? fm.removeItem(at: work) }
            let copy = work.appending(path: file.lastPathComponent)
            try fm.copyItem(at: file, to: copy)
            let session = ComponentSession(cellar: self, bottle: try self.bottle(named: bottle.name),
                                           backend: backend(for: try self.engine(named: engine)), work: work)
            try session.wine(copy.path, preset.arguments, accept: [0])
            let program = prefix.appending(path: "drive_c").appending(path: preset.program)
            guard fm.fileExists(atPath: program.path) else { throw MarascoError.componentFailed(preset.installer.name, 0) }
            try setListedPrograms([program], bottle: bottle.name)
            return try self.bottle(named: bottle.name)
        } catch {
            try? stopPrograms(inBottle: bottle.name)
            try? fm.removeItem(at: bottlesDir.appending(path: bottle.name))
            throw error
        }
    }
}
