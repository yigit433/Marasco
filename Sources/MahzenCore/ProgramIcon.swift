import CoreGraphics
import Foundation
import ImageIO

/// Windows programlarının (PE) içindeki simgeyi okur ve macOS biçimine çevirir.
/// Dosyalar güvenilmez sayılır: her okuma sınır denetiminden geçer, bozuk veride nil döner.
public enum ProgramIcon {
    public static func icns(fromProgram url: URL) -> Data? {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let ico = PEFile(data)?.largestIcon(),
              let source = CGImageSourceCreateWithData(ico as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        return icns(from: image)
    }

    private static func icns(from image: CGImage) -> Data? {
        // Küçük simgeyi gereksiz büyütme, ama Finder için en az 128 piksel üret.
        let sizes = [16, 32, 128, 256, 512].filter { $0 <= max(image.width, 128) }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "com.apple.icns" as CFString, sizes.count, nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        for size in sizes {
            guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return nil }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            guard let scaled = context.makeImage() else { return nil }
            CGImageDestinationAddImage(destination, scaled, nil)
        }
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }
}

private struct PEFile {
    private let data: Data
    private var sections: [(address: Int, size: Int, offset: Int)] = []
    private var resources = 0

    init?(_ input: Data) {
        data = input
        guard u16(0) == 0x5A4D, let pe = u32(0x3C), u32(pe) == 0x4550,
              let sectionCount = u16(pe + 6), let optionalSize = u16(pe + 20), let magic = u16(pe + 24)
        else { return nil }
        let optional = pe + 24
        // Veri dizinleri PE32+ (64-bit) ve PE32'de farklı yerde; kaynaklar 2. sırada.
        let directories = optional + (magic == 0x20B ? 112 : 96)
        for i in 0..<sectionCount {
            let s = optional + optionalSize + i * 40
            guard let address = u32(s + 12), let size = u32(s + 16), let offset = u32(s + 20) else { return nil }
            sections.append((address, size, offset))
        }
        guard let rva = u32(directories + 16), rva != 0, let offset = fileOffset(rva) else { return nil }
        resources = offset
    }

    /// İlk simge grubundaki en büyük simgeyi tek resimlik .ico olarak döndürür.
    func largestIcon() -> Data? {
        guard let groups = entries(resources, type: 14), let group = groups.first.flatMap({ content($0.offset) }),
              let icons = entries(resources, type: 3), let count = u16(group.lowerBound + 4) else { return nil }
        var best: (side: Int, bits: Int, entry: Int)?
        for i in 0..<count {
            let entry = group.lowerBound + 6 + i * 14
            guard entry + 14 <= group.upperBound, let width = u8(entry), let bits = u16(entry + 6) else { break }
            let side = width == 0 ? 256 : width
            if best == nil || (side, bits) > (best!.side, best!.bits) { best = (side, bits, entry) }
        }
        guard let best, let id = u16(best.entry + 12),
              let icon = icons.first(where: { $0.id == id }).flatMap({ content($0.offset) }) else { return nil }

        var ico = Data([0, 0, 1, 0, 1, 0])
        ico.append(data[best.entry..<best.entry + 8])
        for value in [UInt32(icon.count), 22] {
            withUnsafeBytes(of: value.littleEndian) { ico.append(contentsOf: $0) }
        }
        ico.append(data[icon])
        return ico
    }

    /// Kaynak dizinindeki kayıtlar. `offset` alt dizin biti dahil ham değerdir.
    private func list(_ directory: Int) -> [(id: Int, offset: Int)] {
        guard let named = u16(directory + 12), let ids = u16(directory + 14) else { return [] }
        return (0..<named + ids).prefix(4096).compactMap {
            guard let id = u32(directory + 16 + $0 * 8), let offset = u32(directory + 20 + $0 * 8) else { return nil }
            return (id, offset)
        }
    }

    private func entries(_ root: Int, type: Int) -> [(id: Int, offset: Int)]? {
        guard let offset = list(root).first(where: { $0.id == type })?.offset, let sub = subdirectory(offset)
        else { return nil }
        return list(sub)
    }

    private func subdirectory(_ offset: Int) -> Int? {
        offset & 0x8000_0000 != 0 ? resources + (offset & 0x7FFF_FFFF) : nil
    }

    /// Dil dizininin ilk kaydının gösterdiği veri.
    private func content(_ offset: Int) -> Range<Int>? {
        guard let languages = subdirectory(offset), let leaf = list(languages).first?.offset,
              leaf & 0x8000_0000 == 0, let rva = u32(resources + leaf), let size = u32(resources + leaf + 4),
              let start = fileOffset(rva), size > 0, start + size <= data.count else { return nil }
        return start..<start + size
    }

    private func fileOffset(_ rva: Int) -> Int? {
        sections.first { rva >= $0.address && rva < $0.address + $0.size }.map { rva - $0.address + $0.offset }
    }

    private func u8(_ offset: Int) -> Int? {
        offset >= 0 && offset < data.count ? Int(data[offset]) : nil
    }
    private func u16(_ offset: Int) -> Int? {
        guard let low = u8(offset), let high = u8(offset + 1) else { return nil }
        return low | high << 8
    }
    private func u32(_ offset: Int) -> Int? {
        guard let low = u16(offset), let high = u16(offset + 2) else { return nil }
        return low | high << 16
    }
}
