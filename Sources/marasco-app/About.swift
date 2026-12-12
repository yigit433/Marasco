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
        string: "Windows programlarını Mac'te çalıştırır.\n", attributes: base)
    credits.append(NSAttributedString(string: "Geliştiren: Yiğit Efe Avcı\n", attributes: base.merging(
        [.font: NSFont.boldSystemFont(ofSize: NSFont.smallSystemFontSize)]) { _, new in new }))
    credits.append(NSAttributedString(string: "Özgür yazılımdır, ", attributes: base))
    credits.append(NSAttributedString(string: "GPL-3.0", attributes: base.merging(
        [.link: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!]) { _, new in new }))
    credits.append(NSAttributedString(string: " ile lisanslanmıştır ve hiçbir garanti vermez.", attributes: base))
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    NSApp.activate()
}
