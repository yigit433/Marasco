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

/// Ayrı bir Windows ortamı (Wine prefix'i). Güvenlik sınırı değildir.
public struct Bottle: Codable, Equatable, Sendable {
    public let name: String
    public var engine: String
    public var environment: [String: String]
    /// nil ise Wine'ın kendi DirectX'i kullanılır.
    public var graphics: Graphics?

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
