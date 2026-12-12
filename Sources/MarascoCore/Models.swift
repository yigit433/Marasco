import Foundation

/// İçe aktarılmış bir Wine derlemesi.
public struct Engine: Codable, Equatable, Sendable {
    public let name: String
    /// Motor klasörüne göre wine dosyasının yolu.
    public let winePath: String
}

/// Wine'ın kendi DirectX'i yerine kullanılabilen bileşenler.
public enum Graphics: String, Codable, CaseIterable, Sendable {
    case dxvk

    /// Wine'ınkilerin yerine geçen DLL'ler.
    var dlls: [String] {
        switch self {
        case .dxvk: ["d3d11", "d3d10core"]
        }
    }
}

/// Doğrudan değil, Windows Installer (msiexec) ile açılan kurulum dosyaları.
public enum InstallerPackage: String, CaseIterable, Sendable {
    case msi, msp

    public init?(_ file: URL) { self.init(rawValue: file.pathExtension.lowercased()) }

    /// msi kurulum, msp ise kurulu programa uygulanan yamadır.
    var option: String {
        switch self {
        case .msi: "/i"
        case .msp: "/p"
        }
    }
}

/// Ayrı bir Windows ortamı (Wine prefix'i). Güvenlik sınırı değildir.
public struct Bottle: Codable, Equatable, Sendable {
    public let name: String
    public var engine: String
    public var environment: [String: String]
    /// nil ise Wine'ın kendi DirectX'i kullanılır.
    public var graphics: Graphics?
    /// Kullanıcının listede görmek istediği programlar: C: içindekiler drive_c'ye göre, dışarıdakiler tam yolla.
    /// Eski şişelerde bulunmaz.
    var programs: [String]?

    public init(name: String, engine: String, environment: [String: String] = [:], graphics: Graphics? = nil) {
        self.name = name
        self.engine = engine
        self.environment = environment
        self.graphics = graphics
    }
}

/// Çalıştırılmaya hazır komut.
public struct Invocation: Equatable, Sendable {
    public var executable: URL
    public var arguments: [String]
    public var environment: [String: String]
    public var workingDirectory: URL?
}
