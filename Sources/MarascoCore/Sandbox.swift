import Foundation

/// Bir şişenin programlarını macOS sandbox'ında çalıştırır: ev klasörü, diğer diskler ve geçici klasörler kapalıdır,
/// yalnızca şişe ve paylaşılan klasörler açıktır. İnternet erişimi açık kalır.
///
/// Dosyaları programlar adına wineserver açar ve onu şişedeki ilk program başlatır. Bu yüzden kurallar programa
/// göre değişemez; yalnızca şişeye bağlıdır.
struct Sandbox {
    let prefix: URL
    /// Motorun klasörü; okunur ama değiştirilemez.
    let wine: URL
    /// Paylaşılan klasörler.
    let shares: [URL]
    /// İnternet ve yerel ağ kapalı mı? wineserver'ın soketi açık kalır.
    var offline = false

    /// Program bu kurallarla okunabilir mi?
    func canOpen(_ file: URL) -> Bool {
        let path = Self.realPath(file)
        return ([prefix, wine] + shares).contains { (path + "/").hasPrefix(Self.realPath($0) + "/") }
    }

    func wrap(_ invocation: Invocation) throws -> Invocation {
        let prefixPath = Self.realPath(prefix)
        var parameters = [
            "PREFIX": prefixPath,
            "DEVICES": prefixPath + "/dosdevices",
            "WINE": Self.realPath(wine),
            "SERVERS": Self.serversFolder,
            "SERVER": try Self.serverFolder(prefix: prefixPath),
            "CACHE": Self.cacheFolder,
        ]
        for (index, share) in shares.enumerated() { parameters["SHARE\(index)"] = Self.realPath(share) }

        var result = invocation
        result.executable = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
        result.arguments = ["-p", Self.profile(shareCount: shares.count, offline: offline)]
            + parameters.sorted { $0.key < $1.key }.flatMap { ["-D", "\($0.key)=\($0.value)"] }
            + [invocation.executable.path] + invocation.arguments
        // Mac'in geçici klasörü kapalı; şişeninki kullanılır.
        result.environment["TMPDIR"] = prefixPath + "/drive_c/windows/temp/"
        return result
    }

    /// Yollar profile metin olarak değil parametreyle girer; özel karakterler kuralları bozamaz.
    static func profile(shareCount: Int, offline: Bool = false) -> String {
        let shares = (0..<shareCount).map { "(param \"SHARE\($0)\")" }
        let writable = ["(param \"PREFIX\")", "(param \"SERVER\")"] + shares
        let cache = ["org.winehq.wine", "dxmt"].map { "(string-append (param \"CACHE\") \"/\($0)\")" }
        func each(_ rule: String, _ paths: [String]) -> String { paths.map { "(\(rule) \($0))" }.joined(separator: " ") }
        // Ad çözümleme de mDNSResponder'ın soketinden geçer; kapalıyken ona izin verilmez.
        let network = offline
            ? """
              (allow network-outbound (subpath (param "SERVER")))
              (deny network-outbound (remote ip))
              (deny network-inbound (local ip))
              (deny network-bind (local ip))
              """
            : #"(allow network-outbound (literal "/private/var/run/mDNSResponder") (subpath (param "SERVER")))"#
        return """
        (version 1)
        (allow default)
        (deny file-write*)
        (deny file-read* (subpath "/Users") (subpath "/Volumes") (subpath "/private/tmp") (subpath "/private/var/tmp")
            (subpath "/private/var/folders"))
        (allow file-read-metadata \(each("path-ancestors", writable + cache + ["(param \"WINE\")"])))
        (allow file-read* (subpath (param "WINE")))
        (allow file-read* file-write* \(each("subpath", writable + cache)))
        (allow file-write-create (literal (param "SERVERS")))
        (allow file-write* (literal "/dev/null") (literal "/dev/zero") (literal "/dev/tty") (regex #"^/dev/ttys[0-9]+$"))
        ; Sonraki açılışta hangi klasörlerin paylaşılacağını bu bağlantılar belirler; program onları değiştiremesin.
        (deny file-write* (subpath (param "DEVICES")) (literal (param "PREFIX")))
        ; Başka şişelerin wineserver'ı ve ssh-agent gibi yardımcılar sandbox dışındadır.
        (deny network-outbound (remote unix-socket))
        \(network)
        ; Başka bir Mac programı üzerinden dışarı çıkılamasın.
        (deny process-exec)
        (allow process-exec (subpath (param "WINE")))
        (deny lsopen)
        (deny appleevent-send)
        (deny job-creation)
        """
    }

    /// Wine, wineserver'ın soketini burada tutar.
    private static var serversFolder: String { "/private/tmp/.wine-\(getuid())" }

    /// Klasörün adı, prefix'in aygıt ve dosya numarasından oluşur.
    static func serverFolder(prefix: String) throws -> String {
        var info = stat()
        guard stat(prefix, &info) == 0 else { throw MarascoError.notFound(prefix) }
        return "\(serversFolder)/server-\(String(UInt32(bitPattern: info.st_dev), radix: 16))-\(String(info.st_ino, radix: 16))"
    }

    /// Metal'in derlenmiş gölgelendiricileri sakladığı klasör.
    private static var cacheFolder: String {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        confstr(_CS_DARWIN_USER_CACHE_DIR, &buffer, buffer.count)
        return realPath(URL(fileURLWithPath: String(cString: buffer)))
    }

    /// Sandbox gerçek yollara bakar. Foundation ise /private'ı siler.
    static func realPath(_ url: URL) -> String {
        guard let path = realpath(url.path, nil) else { return url.standardizedFileURL.path }
        defer { free(path) }
        return String(cString: path)
    }
}
