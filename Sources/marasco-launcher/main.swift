// Paketlenen her .app'in içindeki başlatıcı: ayarı okur, programı Wine ile açar, kapanınca çıkar.
import AppKit
import MarascoCore

@MainActor func fail(_ error: any Error) -> Never {
    NSApp.activate()
    let alert = NSAlert()
    alert.alertStyle = .critical
    alert.messageText = String(localized: "Uygulama açılamadı")
    alert.informativeText = error.localizedDescription
    alert.runModal()
    exit(1)
}

final class Launcher: NSObject, NSApplicationDelegate {
    private let process = Process()

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let invocation = try AppConfig.load().invocation()
            process.executableURL = invocation.executable
            process.arguments = invocation.arguments
            process.environment = invocation.environment
            process.currentDirectoryURL = invocation.workingDirectory
            process.terminationHandler = { exit($0.terminationStatus) }
            try process.run()
        } catch {
            fail(error)
        }
    }
}

let app = NSApplication.shared
let launcher = Launcher()
app.setActivationPolicy(.accessory)
app.delegate = launcher
app.run()
