import Foundation

/// İçe aktarılmış bir Wine derlemesi.
public struct Engine: Codable, Equatable, Sendable {
    public let name: String
    /// Motor klasörüne göre wine dosyasının yolu.
    public let winePath: String
}

/// Wine'ın kendi DirectX'i yerine kullanılabilen bileşenler.
public enum Graphics: String, Codable, CaseIterable, Sendable {
    /// Motorla birlikte gelir; eskilerinde ve başka derlemelerde bulunmaz.
    case dxmt
    /// Kullanıcı ayrıca ekler, bütün motorlarda çalışır.
    case dxvk

    /// Wine'ınkilerin yerine geçen DLL'ler.
    var dlls: [String] {
        switch self {
        case .dxmt: ["d3d11", "d3d10core", "dxgi"]
        case .dxvk: ["d3d11", "d3d10core"]
        }
    }

    /// Yoksa programın klasörüne günlük ve önbellek dosyaları bırakırlar.
    var environment: [String: String] {
        switch self {
        case .dxmt: ["DXMT_LOG_LEVEL": "error", "DXMT_LOG_PATH": "none"]
        case .dxvk: ["DXVK_LOG_LEVEL": "error", "DXVK_LOG_PATH": "none", "DXVK_STATE_CACHE_PATH": "C:\\ProgramData"]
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

/// Ayrı bir Windows ortamı (Wine prefix'i).
public struct Bottle: Codable, Equatable, Sendable {
    /// Şişenin klasörü. Paketlenmiş uygulamalar buna bağlı olduğu için hiç değişmez.
    public let name: String
    /// Kullanıcının sonradan verdiği ad; değiştirilmemişse nil.
    var title: String?
    public var engine: String
    public var environment: [String: String]
    /// nil ise Wine'ın kendi DirectX'i kullanılır.
    public var graphics: Graphics?
    /// Programlar macOS sandbox'ında mı çalışıyor? Bu ayardan önce oluşturulan şişelerde bulunmaz.
    var isolated: Bool?
    /// Marasco'nun kurduğu bileşenler.
    public internal(set) var components: [Component]?
    /// İnternet kapalı mı? Yalnızca yalıtımlı şişelerde uygulanır.
    var offline: Bool?
    /// Metal'in kare hızı göstergesi açık mı?
    var hud: Bool?
    /// ⌘ tuşları Windows programlarına Ctrl olarak mı gidiyor?
    var commandIsControl: Bool?
    /// Kullanıcının listede görmek istediği programlar: C: içindekiler drive_c'ye göre, dışarıdakiler tam yolla.
    /// Eski şişelerde bulunmaz.
    var programs: [String]?
    /// Programların kullanıcı tarafından değiştirilen ayarları; anahtarlar `programs` ile aynı biçimdedir.
    var settings: [String: ProgramSettings]?

    public var displayName: String { title ?? name }
    public var isIsolated: Bool { isolated ?? false }
    public var isOffline: Bool { isIsolated && offline == true }
    public var showsHUD: Bool { hud == true }
    public var usesCommandAsControl: Bool { commandIsControl == true }

    public init(name: String, engine: String, environment: [String: String] = [:], graphics: Graphics? = nil) {
        self.name = name
        self.engine = engine
        self.environment = environment
        self.graphics = graphics
    }
}

/// Bir programın kaydedilen ayarları. Değiştirilmemiş olanlar nil kalır.
struct ProgramSettings: Codable, Equatable, Sendable {
    var name: String?
    /// Şişenin Icons klasöründeki dosya.
    var icon: String?
    var arguments: [String]?
}

/// Listede görünen program, ayarları uygulanmış haliyle.
public struct ListedProgram: Identifiable, Equatable, Sendable {
    public let url: URL
    public var name: String
    /// Kullanıcının seçtiği simge (icns); nil ise programın kendi simgesi kullanılır.
    public var icon: Data?
    public var arguments: [String]

    public var id: String { url.path }
    public static func defaultName(of url: URL) -> String { url.deletingPathExtension().lastPathComponent }

    public init(url: URL, name: String? = nil, icon: Data? = nil, arguments: [String] = []) {
        self.url = url
        self.name = name ?? Self.defaultName(of: url)
        self.icon = icon
        self.arguments = arguments
    }
}

/// Başlatma seçeneklerinin tek satırlık yazımı. Boşluk içeren seçenek çift tırnağa alınır.
public enum ArgumentLine {
    public static func split(_ line: String) -> [String] {
        var result: [String] = [], current = "", quoted = false, started = false
        for character in line {
            if character == "\"" {
                quoted.toggle()
                started = true
            } else if character.isWhitespace, !quoted {
                if started { result.append(current) }
                (current, started) = ("", false)
            } else {
                current.append(character)
                started = true
            }
        }
        return started ? result + [current] : result
    }

    public static func join(_ arguments: [String]) -> String {
        arguments.map { $0.isEmpty || $0.contains(where: \.isWhitespace) ? "\"\($0)\"" : $0 }.joined(separator: " ")
    }
}

/// Çalıştırılmaya hazır komut.
public struct Invocation: Equatable, Sendable {
    public var executable: URL
    public var arguments: [String]
    public var environment: [String: String]
    public var workingDirectory: URL?
}
