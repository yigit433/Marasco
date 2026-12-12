import CryptoKit
import Foundation

/// Adresi ve özeti kodda sabit olan bir indirme. Sunucudaki dosya değişirse kurulmaz.
public struct Download: Sendable {
    /// Eklenince motorun alacağı ad.
    public let name: String
    public let version: String
    /// Bayt olarak boyut; yalnızca kullanıcıya göstermek için.
    public let size: Int64
    let url: URL
    let sha256: String

    /// Marasco'nun denendiği Wine derlemesi. Yenisine geçerken önce dene, sonra dört değeri birlikte değiştir.
    public static let wine = Download(
        name: "wine-11.23", version: "11.23", size: 225_802_776,
        url: URL(string: "https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.23/wine-devel-11.23-macos-x64.tar.xz")!,
        sha256: "65b8b5c9a3efce2c9048e3f1210d2e16800266fd641b4ed608a74332fad23a40")

    /// Dosyayı indirir, doğrular ve `destination` yoluna koyar. `progress` 0 ile 1 arasında değer alır.
    public func fetch(to destination: URL, progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws {
        let observer = ProgressObserver(progress)
        let file: URL
        do {
            let (downloaded, response) = try await URLSession.shared.download(from: url, delegate: observer)
            file = downloaded
            if let status = (response as? HTTPURLResponse)?.statusCode, status != 200 {
                try? FileManager.default.removeItem(at: file)
                throw MarascoError.downloadFailed
            }
        } catch {
            try Task.checkCancellation()
            throw MarascoError.downloadFailed
        }
        defer { try? FileManager.default.removeItem(at: file) }
        guard try Self.sha256(of: file) == sha256 else { throw MarascoError.downloadInvalid }
        try Task.checkCancellation()
        try FileManager.default.moveItem(at: file, to: destination)
    }

    static func sha256(of file: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: file, options: .mappedIfSafe)).map { String(format: "%02x", $0) }.joined()
    }
}

/// async indirme ilerleme bildirmez; onu görevin kendisinden izleriz. Yalnızca tam yüzde değişince haber verir.
private final class ProgressObserver: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let report: @Sendable (Double) -> Void
    private let lock = NSLock()
    private var observation: NSKeyValueObservation?
    private var percent = -1

    init(_ report: @escaping @Sendable (Double) -> Void) { self.report = report }

    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        let observation = task.progress.observe(\.fractionCompleted) { [weak self] progress, _ in
            self?.update(progress.fractionCompleted)
        }
        lock.withLock { self.observation = observation }
    }

    private func update(_ fraction: Double) {
        let isNew = lock.withLock {
            guard Int(fraction * 100) > percent else { return false }
            percent = Int(fraction * 100)
            return true
        }
        if isNew { report(fraction) }
    }
}
