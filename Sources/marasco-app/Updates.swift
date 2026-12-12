import AppKit
import MarascoCore

/// Güncellemeleri denetler ve kullanıcı isterse kurar.
extension Store {
    static let checksUpdatesKey = "ChecksUpdates"
    private static let lastCheckKey = "LastUpdateCheck"

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    /// `swift run` ile açıldığında değiştirilecek bir paket yoktur.
    var canUpdate: Bool { Bundle.main.bundleIdentifier == "marasco.app" }

    /// Açıkken günde en fazla bir kez, sessizce bakar; yalnızca yeni sürüm varsa soru sorar.
    func checkUpdatesIfDue() {
        let defaults = UserDefaults.standard
        let last = defaults.object(forKey: Self.lastCheckKey) as? Date ?? .distantPast
        guard canUpdate, defaults.object(forKey: Self.checksUpdatesKey) as? Bool ?? true,
              abs(last.timeIntervalSinceNow) > 24 * 60 * 60 else { return }
        defaults.set(Date(), forKey: Self.lastCheckKey)
        Task {
            guard let release = try? await Updater.latest(), release.isNewer(than: version), busy == nil else { return }
            await offer(release)
        }
    }

    func checkUpdates() async {
        do {
            let release = try await Updater.latest()
            if release.isNewer(than: version) {
                await offer(release)
            } else {
                ask(String(localized: "Marasco güncel"), String(localized: "En yeni sürümü kullanıyorsun: \(version)"))
            }
        } catch {
            show(error)
        }
    }

    private func offer(_ release: Release) async {
        let answer = ask(String(localized: "Marasco \(release.version) çıktı"),
                         String(localized: "Sende \(version) var. Yeni sürüm indirilip doğrulanır, sonra Marasco yeniden açılır."),
                         buttons: [String(localized: "Güncelle"), String(localized: "Sonra"), String(localized: "Sürüm Notları")])
        switch answer {
        case .alertFirstButtonReturn: await install(release)
        case .alertThirdButtonReturn: NSWorkspace.shared.open(release.page)
        default: break
        }
    }

    private func install(_ release: Release) async {
        guard running.isEmpty else {
            ask(String(localized: "Güncellemeden önce açık programları kapat."), "")
            return
        }
        let app = Bundle.main.bundleURL
        guard await perform("Güncelleme kuruluyor…", { _ in try await Updater.install(release, over: app) }) else { return }
        if running.isEmpty {
            reopen()
        } else {  // İndirme sürerken bir program açılmış.
            ask(String(localized: "Güncelleme kuruldu"), String(localized: "Yeni sürüm, Marasco yeniden açılınca geçerli olur."))
        }
    }

    @discardableResult
    private func ask(_ title: String, _ message: String, buttons: [String] = []) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        for button in buttons.isEmpty ? [String(localized: "Tamam")] : buttons { alert.addButton(withTitle: button) }
        return alert.runModal()
    }

    /// Uygulamayı kapatıp yeniden açar.
    func reopen() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        Task {
            do {
                _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
                NSApp.terminate(nil)
            } catch {
                show(error)
            }
        }
    }
}
