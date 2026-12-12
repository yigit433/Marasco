import SwiftUI

/// Arayüz dili. Seçim, macOS'un uygulamaya özel dil ayarına (`AppleLanguages`) yazılır; Sistem Ayarları'ndaki
/// Dil ve Bölge → Uygulamalar listesi de aynı ayarı kullanır. Uygulama dili yalnızca açılırken okur.
enum AppLanguage {
    /// Her biri için `Resources/<kod>.lproj` bulunur. Adlar çevrilmez; herkes kendi dilini tanıyabilmeli.
    static let all = [
        ("tr", "Türkçe"), ("en", "English"), ("de", "Deutsch"), ("sq", "Shqip"),
        ("az", "Azərbaycanca"), ("es", "Español"), ("it", "Italiano"), ("ru", "Русский"),
    ]

    /// Seçili dilin kodu; boşsa Mac'in dili izlenir.
    static var choice: String {
        get {
            let domain = Bundle.main.bundleIdentifier.flatMap(UserDefaults.standard.persistentDomain)
            guard let first = (domain?["AppleLanguages"] as? [String])?.first else { return "" }
            return Locale.Language(identifier: first).languageCode?.identifier ?? ""  // "de-TR" → "de"
        }
        set {
            if newValue.isEmpty {
                UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            } else {
                UserDefaults.standard.set([newValue], forKey: "AppleLanguages")
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @State private var language = AppLanguage.choice
    /// Bu ekrandan bir seçim yapıldı, ama uygulama hâlâ eski dilde.
    @State private var needsReopen = false

    var body: some View {
        Form {
            Picker("Dil", selection: $language) {
                Text("Mac'in dili").tag("")
                Divider()
                ForEach(AppLanguage.all, id: \.0) { code, name in Text(verbatim: name).tag(code) }
            }
            if needsReopen {
                LabeledContent {
                    Button("Yeniden Aç", action: reopen).tint(.primary).disabled(isBusy)
                } label: {
                    Text(isBusy ? "Yeniden açmadan önce açık programları kapat." : "Yeni dil, Marasco yeniden açılınca geçerli olur.")
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: language) {
            AppLanguage.choice = language
            needsReopen = true
        }
    }

    private var isBusy: Bool { store.busy != nil || !store.running.isEmpty }

    private func reopen() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        Task {
            do {
                _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
                NSApp.terminate(nil)
            } catch {
                store.show(error)
            }
        }
    }
}
