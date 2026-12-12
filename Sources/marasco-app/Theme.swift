import MarascoCore
import SwiftUI

/// Uygulama simgesiyle (scripts/icon.swift) aynı renkler ve biçimler.
enum Theme {
    static let amberTop = Color(hex: 0xF6C667)
    static let amberBottom = Color(hex: 0xD98332)
    static let cream = Color(hex: 0xF3E3D3)
    /// Kehribarın metin ve simgede okunabilen tonu.
    static let amberText = Color(light: 0x9A5412, dark: 0xF0B45A)

    static let glow = LinearGradient(colors: [amberTop, amberBottom], startPoint: .top, endPoint: .bottom)
}

/// Şişenin cam rengi. Şişeler bakınca ayırt edilsin diye addan türetilir, hep aynı kalır.
struct Glass {
    let top: Color
    let bottom: Color
    /// Pencere zemininde okunabilen vurgu rengi.
    let accent: Color

    var wall: LinearGradient { LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom) }

    private init(top: Int, bottom: Int, dark: Int) {
        self.top = Color(hex: top)
        self.bottom = Color(hex: bottom)
        accent = Color(light: top, dark: dark)
    }

    /// Uygulamanın ana rengi: mat, koyu vişne çürüğü.
    static let cherry = Glass(top: 0x74303F, bottom: 0x2B1116, dark: 0x9C4A5E)
    private static let all = [
        cherry,
        Glass(top: 0x3B604C, bottom: 0x14241B, dark: 0x55846A),
        Glass(top: 0x3C5078, bottom: 0x151D2E, dark: 0x5A74A6),
        Glass(top: 0x604470, bottom: 0x23172B, dark: 0x866099),
        Glass(top: 0x315B66, bottom: 0x102329, dark: 0x4A808E),
    ]

    /// `hashValue` her açılışta değiştiği için kullanılmaz.
    static func of(_ name: String) -> Glass {
        let hash = name.unicodeScalars.reduce(UInt32(5381)) { $0 &* 33 ^ $1.value }
        return all[Int(hash % UInt32(all.count))]
    }
}

extension Color {
    init(hex: Int) { self.init(nsColor: NSColor(hex: hex)) }

    init(light: Int, dark: Int) {
        self.init(nsColor: NSColor(name: nil) {
            NSColor(hex: $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        })
    }
}

private extension NSColor {
    convenience init(hex: Int) {
        self.init(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                  blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

/// Üstü yarım daire olan mahzen kemeri.
struct Arch: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width / 2, rect.height)
        return Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
            p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + radius), radius: radius,
                     startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}

/// Simgedeki şişe; 200 × 490 oranında çizilir.
struct BottleShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x / 200 * rect.width, y: rect.minY + y / 490 * rect.height)
        }
        return Path { p in
            p.move(to: point(0, 490))
            p.addLine(to: point(0, 250))
            p.addCurve(to: point(62, 120), control1: point(0, 180), control2: point(62, 180))
            p.addLine(to: point(62, 0))
            p.addLine(to: point(138, 0))
            p.addLine(to: point(138, 120))
            p.addCurve(to: point(200, 250), control1: point(138, 180), control2: point(200, 180))
            p.addLine(to: point(200, 490))
            p.closeSubpath()
        }
    }
}

/// Marasca vişnesi: sapları birleşen iki meyve. 100 × 100 alana çizilir.
struct Cherries: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            var stems = Path()
            for x in [26.0, 74.0] {
                stems.move(to: CGPoint(x: x, y: 60))
                stems.addQuadCurve(to: CGPoint(x: 62, y: 6), control: CGPoint(x: x, y: 26))
                context.fill(Path(ellipseIn: CGRect(x: x - 23, y: 52, width: 46, height: 46)), with: .color(Color(hex: 0x9C2F48)))
            }
            context.stroke(stems, with: .color(Glass.cherry.bottom), lineWidth: 7)
        }
    }
}

/// Işıklı kemerin içinde duran şişe. `glass` yoksa kemer boştur.
struct Niche: View {
    var width: CGFloat
    var height: CGFloat
    var glass: Glass?

    var body: some View {
        Arch()
            .fill(Theme.glow)
            .overlay(alignment: .bottom) {
                if let glass {
                    BottleShape()
                        .fill(glass.wall)
                        .overlay(alignment: .bottom) {
                            Theme.cream
                                .overlay { if width > 60 { Cherries().frame(width: width * 0.17, height: width * 0.17) } }
                                .frame(height: width * 0.22)
                                .padding(.bottom, width * 0.12)
                        }
                        .frame(width: width * 0.36, height: width * 0.88)
                }
            }
            .overlay { Arch().stroke(Theme.cream, lineWidth: max(1, width * 0.055)) }
            .frame(width: width, height: height)
            .accessibilityHidden(true)
    }
}

/// Ortadaki ışıklı kemer ve iki yanında karanlığa doğru giden boş kemerler.
struct Arcade: View {
    var glass: Glass?
    var sides = 2

    var body: some View {
        HStack(alignment: .bottom, spacing: 14) {
            ForEach(0..<sides, id: \.self) { unlit(distance: sides - $0) }
            Niche(width: 84, height: 118, glass: glass)
                .background {
                    // Kemerden duvara vuran ışık.
                    Circle()
                        .fill(RadialGradient(colors: [0.42, 0.2, 0.07, 0.02, 0].map(Theme.amberTop.opacity),
                                             center: .center, startRadius: 30, endRadius: 150))
                        .frame(width: 300, height: 300)
                }
            ForEach(0..<sides, id: \.self) { unlit(distance: $0 + 1) }
        }
        .accessibilityHidden(true)
    }

    private func unlit(distance: Int) -> some View {
        Arch()
            .fill(.black.opacity(0.28))
            .overlay { Arch().stroke(Theme.cream.opacity(0.4), lineWidth: 2) }
            .frame(width: 58, height: 84)
            .opacity(1 / Double(distance))
    }
}

/// Şişenin küçük simgesi.
struct BottleTile: View {
    let glass: Glass
    var size: CGFloat = 32

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.24)
            .fill(glass.wall)
            .overlay(alignment: .bottom) {
                Niche(width: size * 0.56, height: size * 0.74, glass: glass)
            }
            .clipShape(.rect(cornerRadius: size * 0.24))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Boş durumlar için kemerli karşılama.
struct Welcome<Actions: View>: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    var glass: Glass?
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            Arcade(glass: glass)
                .padding(.top, 34)
                .frame(maxWidth: .infinity)
                .background(Glass.cherry.wall)
                .clipped()
            VStack(spacing: 10) {
                Text(title).font(.system(.title, design: .serif, weight: .semibold))
                Text(message)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                actions.controlSize(.large).padding(.top, 8)
            }
            .padding(28)
        }
        .frame(width: 460)
        .background(.quinary)
        .clipShape(.rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.separator.opacity(0.6)) }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Açılan pencerelerin başlığı.
struct SheetHeader<Artwork: View>: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    @ViewBuilder let artwork: Artwork

    var body: some View {
        HStack(spacing: 14) {
            artwork
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(.title2, design: .serif, weight: .semibold))
                Text(message).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding([.horizontal, .top], 20)
        .padding(.bottom, 4)
    }
}

/// Kullanıcının seçtiği simge, yoksa programınki, o da yoksa baş harfi.
struct ProgramArtwork: View {
    let program: ListedProgram
    let glass: Glass
    var size: CGFloat = 48

    @State private var icon: NSImage?

    /// Aynı .exe dosyası her görünümde yeniden okunmasın.
    @MainActor private static let cache = NSCache<NSString, NSImage>()

    private struct Source: Equatable {
        let path: String
        let icon: Data?
    }

    var body: some View {
        Group {
            if let icon {
                Image(nsImage: icon).resizable().interpolation(.high)
            } else {
                Text(program.name.prefix(1).uppercased())
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.cream)
                    .frame(width: size, height: size)
                    .background(glass.wall, in: .rect(cornerRadius: size * 0.24))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .task(id: Source(path: program.id, icon: program.icon)) { await load() }
    }

    private func load() async {
        if let custom = program.icon {
            icon = NSImage(data: custom)
            return
        }
        let url = program.url, key = url.path as NSString
        if let cached = Self.cache.object(forKey: key) {
            icon = cached
            return
        }
        let image = await Task.detached(priority: .utility) { ProgramIcon.thumbnail(ofProgram: url, side: 128) }.value
        guard !Task.isCancelled else { return }
        icon = image.map { NSImage(cgImage: $0, size: .zero) }
        if let icon { Self.cache.setObject(icon, forKey: key) }
    }
}

/// Başlıklı ayar kutusu.
struct Panel<Content: View>: View {
    let title: LocalizedStringResource
    let symbol: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label { Text(title) } icon: { Image(systemName: symbol) }.font(.headline)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }
}

extension View {
    func card(highlighted: Bool = false) -> some View {
        background(highlighted ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.quinary), in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.separator.opacity(0.6)) }
    }
}

extension View {
    /// Adı zaten içerikte yazan ekranlarda başlık çubuğundaki yineleneni gizler.
    @ViewBuilder func hidesToolbarTitle() -> some View {
        if #available(macOS 15, *) { toolbar(removing: .title) } else { self }
    }
}
