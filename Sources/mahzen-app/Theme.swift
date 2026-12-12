import MahzenCore
import SwiftUI

/// Uygulama simgesiyle (scripts/icon.swift) aynı renkler ve biçimler.
enum Theme {
    static let wine = Color(light: 0x8E2440, dark: 0xB83A5A)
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

    static let wine = Glass(top: 0x8E2440, bottom: 0x3D0C1C, dark: 0xB83A5A)
    private static let all = [
        wine,
        Glass(top: 0x2C6A4D, bottom: 0x0E2A1E, dark: 0x3B8A65),
        Glass(top: 0x30508A, bottom: 0x101D38, dark: 0x4A72B8),
        Glass(top: 0x6B3B7C, bottom: 0x271030, dark: 0x9257A8),
        Glass(top: 0x1F6672, bottom: 0x0A272D, dark: 0x2E8796),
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
                            Theme.cream.frame(height: width * 0.22).padding(.bottom, width * 0.12)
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
    let title: String
    let message: String
    var glass: Glass?
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            Arcade(glass: glass)
                .padding(.top, 34)
                .frame(maxWidth: .infinity)
                .background(Glass.wine.wall)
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
    let title: String
    let message: String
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

/// Programın kendi simgesi; yoksa baş harfi.
struct ProgramArtwork: View {
    let program: URL
    let glass: Glass
    var size: CGFloat = 48

    @State private var icon: NSImage?

    var body: some View {
        Group {
            if let icon {
                Image(nsImage: icon).resizable().interpolation(.high)
            } else {
                Text(program.lastPathComponent.prefix(1).uppercased())
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.cream)
                    .frame(width: size, height: size)
                    .background(glass.wall, in: .rect(cornerRadius: size * 0.24))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .task(id: program) {
            let program = program
            let data = await Task.detached { ProgramIcon.icns(fromProgram: program) }.value
            icon = data.flatMap(NSImage.init(data:))
        }
    }
}

/// Başlıklı ayar kutusu.
struct Panel<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol).font(.headline)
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
