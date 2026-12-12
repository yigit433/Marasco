import Foundation

/// Mac'in kendisiyle ilgili sorgular.
public enum Host {
    public static var isAppleSilicon: Bool {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname("hw.optional.arm64", &value, &size, nil, 0) == 0 && value == 1
    }

    public static var isRosettaInstalled: Bool {
        FileManager.default.fileExists(atPath: "/Library/Apple/usr/libexec/oah/libRosettaRuntime")
    }

    /// Dosya yalnızca x86_64 kodu içeriyorsa true. Mach-O olmayanlar (ör. betikler) için false.
    public static func isIntelOnly(_ url: URL) throws -> Bool {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = [UInt8](try file.read(upToCount: 4096) ?? Data())

        func word(_ offset: Int, bigEndian: Bool) -> UInt32? {
            guard offset + 4 <= data.count else { return nil }
            let b = data[offset..<offset + 4].map(UInt32.init)
            return bigEndian
                ? b[0] << 24 | b[1] << 16 | b[2] << 8 | b[3]
                : b[3] << 24 | b[2] << 16 | b[1] << 8 | b[0]
        }

        let x86_64: UInt32 = 0x0100_0007
        let arm64: UInt32 = 0x0100_000C

        if word(0, bigEndian: false) == 0xFEED_FACF {
            return word(4, bigEndian: false) == x86_64
        }
        // Universal dosya: başlık big-endian, her mimari kaydı 20 bayt.
        if word(0, bigEndian: true) == 0xCAFE_BABE, let count = word(4, bigEndian: true), count < 32 {
            let types = (0..<Int(count)).compactMap { word(8 + $0 * 20, bigEndian: true) }
            return types.contains(x86_64) && !types.contains(arm64)
        }
        return false
    }
}
