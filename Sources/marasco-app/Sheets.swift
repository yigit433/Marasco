import MarascoCore
import SwiftUI

struct NewBottleView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let created: (String) -> Void

    @State private var name = ""
    @State private var engine = ""

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Yeni Şişe", message: "Programlarını kuracağın ayrı bir Windows ortamı.") {
                BottleTile(glass: .of(trimmed), size: 52)
            }
            form
        }
        .frame(width: 420)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Oluştur", action: create).disabled(trimmed.isEmpty || engine.isEmpty)
            }
        }
        .onAppear { engine = store.engines.last?.name ?? "" }
    }

    private var form: some View {
        Form {
            TextField("Ad", text: $name, prompt: Text("Oyunlar"))
            Picker("Wine motoru", selection: $engine) {
                ForEach(store.engines, id: \.name) { Text($0.name).tag($0.name) }
            }
            Text("Oluşturma 20 saniye kadar sürebilir. Mac klasörlerin şişeye bağlanmaz.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    private func create() {
        let name = trimmed, engine = engine
        dismiss()
        Task {
            if await store.perform("“\(name)” oluşturuluyor…", { try $0.createBottle(named: name, engine: engine) }) {
                created(name)
            }
        }
    }
}

/// Şişedeki programlardan listede görünecekleri seçtirir.
struct ProgramPickerView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let bottle: Bottle
    let listed: [URL]
    let location: (URL) -> String
    let save: ([URL]) -> Void

    @State private var found: [URL]?
    /// Yollar karşılaştırılır; aynı dosyanın URL'leri farklı yazılabilir.
    @State private var chosen: Set<String> = []
    @State private var search = ""
    @State private var problem: String?

    private var visible: [URL] {
        (found ?? []).filter { search.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Program Ekle", message: "Yalnızca işaretlediklerin “\(bottle.name)” listesinde görünür.") {
                BottleTile(glass: .of(bottle.name), size: 52)
            }
            HStack {
                TextField("Ara", text: $search, prompt: Text("Programlarda ara")).textFieldStyle(.roundedBorder).labelsHidden()
                Button("Dosyadan Ekle…", action: addFile).help("Listede olmayan bir .exe dosyası seç")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            List(visible, id: \.path) { program in
                Toggle(isOn: isChosen(program)) {
                    HStack(spacing: 10) {
                        ProgramArtwork(program: program, glass: .cherry, size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(program.deletingPathExtension().lastPathComponent).lineLimit(1)
                            Text(location(program)).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        }
                    }
                    .padding(.leading, 4)
                }
                .padding(.vertical, 2)
            }
            .overlay {
                if found == nil {
                    ProgressView()
                } else if visible.isEmpty {
                    Text(search.isEmpty ? "Bu şişede kurulu program bulunamadı." : "Eşleşen program yok.").foregroundStyle(.secondary)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.amberText).padding(10)
            }
        }
        .frame(width: 520, height: 520)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet") {
                    save((found ?? []).filter { chosen.contains($0.path) })
                    dismiss()
                }
                .disabled(found == nil)
            }
        }
        .task(load)
    }

    private func isChosen(_ program: URL) -> Binding<Bool> {
        Binding { chosen.contains(program.path) } set: {
            if $0 { chosen.insert(program.path) } else { chosen.remove(program.path) }
        }
    }

    @Sendable private func load() async {
        let root = store.cellar.root, name = bottle.name
        let result = await Task.detached { Result { try Cellar(root: root).programs(inBottle: name) } }.value
        // Şişe dışından eklenenler taramada çıkmaz.
        var all = listed
        do {
            all += try result.get().filter { program in !listed.contains { $0.path == program.path } }
        } catch {
            problem = error.localizedDescription
        }
        chosen = Set(listed.map(\.path))
        found = all
    }

    private func addFile() {
        guard let file = choose("Bir Windows programı (.exe) seç") else { return }
        guard file.pathExtension.lowercased() == "exe" else {
            problem = MarascoError.notAProgram(file.lastPathComponent).localizedDescription
            return
        }
        problem = nil
        if found?.contains(where: { $0.path == file.path }) != true { found = [file] + (found ?? []) }
        chosen.insert(file.path)
        search = ""
    }
}

struct PackageView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let bottle: Bottle
    let program: URL

    @State private var name = ""

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Mac Uygulaması Yap", message: "Programı çift tıklayarak açılan bir uygulamaya çevir.") {
                ProgramArtwork(program: program, glass: .of(bottle.name), size: 52)
            }
            Form {
                TextField("Uygulama adı", text: $name)
                LabeledContent("Program", value: program.lastPathComponent)
                LabeledContent("Şişe", value: bottle.name)
                Text("Uygulama, ev klasöründeki Uygulamalar'a konur ve yalnızca bu Mac'te çalışır.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .formStyle(.grouped)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 420)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Paketle", action: package).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear { name = program.deletingPathExtension().lastPathComponent }
    }

    private func package() {
        let name = name.trimmingCharacters(in: .whitespaces)
        let bottle = bottle.name, program = program, launcher = store.launcher
        let folder = URL.homeDirectory.appending(path: "Applications", directoryHint: .isDirectory)
        dismiss()
        Task {
            let done = await store.perform("“\(name)” paketleniyor…") {
                _ = try $0.createApp(named: name, bottle: bottle, program: program, launcher: launcher, in: folder)
            }
            if done { NSWorkspace.shared.activateFileViewerSelecting([folder.appending(path: "\(name).app")]) }
        }
    }
}

struct ComponentsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Bileşenler", message: "Programları çalıştıran Wine motorları ve grafik desteği.") {
                Image(systemName: "shippingbox.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.cream)
                    .frame(width: 52, height: 52)
                    .background(Glass.cherry.wall, in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)
            }
            form
        }
        .disabled(store.busy != nil)
        .frame(width: 480, height: 460)
        .errorAlert(store)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Bitti") { dismiss() } }
        }
    }

    private func installed(_ name: String) -> some View {
        LabeledContent(name) {
            Label("Kurulu", systemImage: "checkmark.circle.fill").foregroundStyle(.secondary)
        }
    }

    private var form: some View {
        Form {
            Section("Wine motorları") {
                ForEach(store.engines, id: \.name) { installed($0.name) }
                Button("Motor Ekle…", action: addEngine)
                Link("Wine derlemelerini indir (Gcenx, GitHub)",
                     destination: URL(string: "https://github.com/Gcenx/macOS_Wine_builds/releases")!)
            }
            Section("Grafik") {
                if store.installedGraphics.contains(.dxvk) {
                    installed("DXVK")
                } else {
                    Button("DXVK Ekle…", action: addDXVK)
                    Link("DXVK-macOS'u indir (adında “builtin” olmayan arşiv)",
                         destination: URL(string: "https://github.com/Gcenx/DXVK-macOS/releases")!)
                }
            }
            if let busy = store.busy {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(busy)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func addEngine() {
        guard let source = choose("Wine arşivini (.tar.xz) ya da klasörünü seç", folders: true) else { return }
        // "wine-devel-11.23-macos-x64.tar.xz" → "wine-devel-11.23-macos-x64"
        let name = source.lastPathComponent.replacing(/\.(tar\.\w+|tgz|txz|app)$/, with: "")
        Task { await store.perform("Motor ekleniyor…") { try $0.addEngine(from: source, name: name) } }
    }

    private func addDXVK() {
        guard let source = choose("DXVK arşivini (.tar.gz) ya da klasörünü seç", folders: true) else { return }
        Task { await store.perform("DXVK ekleniyor…") { try $0.addGraphics(.dxvk, from: source) } }
    }
}
