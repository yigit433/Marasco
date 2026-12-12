// Uygulama simgesini çizer: swift scripts/icon.swift Resources/Marasco.icns
import AppKit
import ImageIO

func draw(_ size: Int) -> CGImage {
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    func color(_ hex: Int) -> CGColor {
        CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
    func gradient(_ top: Int, _ bottom: Int, from: CGFloat, to: CGFloat) {
        let g = CGGradient(colorsSpace: nil, colors: [color(top), color(bottom)] as CFArray, locations: nil)!
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: from), end: CGPoint(x: 0, y: to), options: [])
    }
    // Zemin
    c.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil))
    c.clip()
    gradient(0x74303F, 0x2B1116, from: 924, to: 100)
    // Mahzen kemeri
    let arch = CGMutablePath()
    arch.move(to: CGPoint(x: 272, y: 100))
    arch.addLine(to: CGPoint(x: 272, y: 540))
    arch.addArc(center: CGPoint(x: 512, y: 540), radius: 240, startAngle: .pi, endAngle: 0, clockwise: true)
    arch.addLine(to: CGPoint(x: 752, y: 100))
    arch.closeSubpath()
    c.saveGState()
    c.addPath(arch); c.clip()
    gradient(0xF6C667, 0xD98332, from: 780, to: 100)
    c.restoreGState()
    c.addPath(arch); c.setStrokeColor(color(0xF3E3D3)); c.setLineWidth(34); c.strokePath()
    // Şişe
    let b = CGMutablePath()
    b.move(to: CGPoint(x: 412, y: 190))
    b.addLine(to: CGPoint(x: 412, y: 430))
    b.addCurve(to: CGPoint(x: 474, y: 560), control1: CGPoint(x: 412, y: 500), control2: CGPoint(x: 474, y: 500))
    b.addLine(to: CGPoint(x: 474, y: 680)); b.addLine(to: CGPoint(x: 550, y: 680)); b.addLine(to: CGPoint(x: 550, y: 560))
    b.addCurve(to: CGPoint(x: 612, y: 430), control1: CGPoint(x: 550, y: 500), control2: CGPoint(x: 612, y: 500))
    b.addLine(to: CGPoint(x: 612, y: 190)); b.closeSubpath()
    c.addPath(b); c.setFillColor(color(0x2B1116)); c.setStrokeColor(color(0x2B1116))
    c.setLineWidth(22); c.setLineJoin(.round); c.drawPath(using: .fillStroke)
    c.setFillColor(color(0xF3E3D3)); c.fill(CGRect(x: 412, y: 260, width: 200, height: 130))
    // Etikette vişne; çok küçük boylarda leke gibi durur.
    if size >= 64 {
        c.setStrokeColor(color(0x2B1116)); c.setLineWidth(8)
        for x in [484.0, 540.0] {
            c.move(to: CGPoint(x: x, y: 310))
            c.addQuadCurve(to: CGPoint(x: 526, y: 378), control: CGPoint(x: x, y: 350))
        }
        c.strokePath()
        c.setFillColor(color(0x9C2F48))
        for x in [484.0, 540.0] { c.fillEllipse(in: CGRect(x: x - 26, y: 272, width: 52, height: 52)) }
    }
    return c.makeImage()!
}

let sizes = [16, 32, 128, 256, 512, 1024]
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let d = CGImageDestinationCreateWithURL(url as CFURL, "com.apple.icns" as CFString, sizes.count, nil)!
for s in sizes { CGImageDestinationAddImage(d, draw(s), nil) }
precondition(CGImageDestinationFinalize(d))
