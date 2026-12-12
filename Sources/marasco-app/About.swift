import AppKit

/// Uygulama menüsündeki "Marasco Hakkında" penceresi. Ad, sürüm ve telif satırı Info.plist'ten gelir.
@MainActor
func showAboutPanel() {
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    style.paragraphSpacing = 6
    let base: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize), .foregroundColor: NSColor.labelColor, .paragraphStyle: style,
    ]
    let credits = NSMutableAttributedString(
        string: String(localized: "Windows programlarını Mac'te çalıştırır.") + "\n", attributes: base)
    let developer = String(localized: "Geliştiren: \("Yiğit Efe Avcı")")
    credits.append(NSAttributedString(string: developer + "\n", attributes: base.merging(
        [.font: NSFont.boldSystemFont(ofSize: NSFont.smallSystemFontSize)]) { _, new in new }))
    let license = NSMutableAttributedString(
        string: String(localized: "Özgür yazılımdır, GPL-3.0 ile lisanslanmıştır ve hiçbir garanti vermez."), attributes: base)
    license.addAttribute(.link, value: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!,
                         range: (license.string as NSString).range(of: "GPL-3.0"))
    credits.append(license)
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    NSApp.activate()
}
