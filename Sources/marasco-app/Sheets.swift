import MarascoCore
import SwiftUI

struct NewBottleView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let created: (String) -> Void

    @State private var name = ""
    @State private var engine = ""
    @State private var preset: Preset?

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
            Picker("İçinde", selection: $preset) {
                Text("Boş").tag(Preset?.none)
                ForEach(Preset.allCases, id: \.self) { Text(verbatim: $0.title).tag(Preset?.some($0)) }
            }
            Text(preset == nil
                 ? "Oluşturma 20 saniye kadar sürebilir. Mac klasörlerin şişeye bağlanmaz."
                 : "Kurulum dosyası indirilip sessizce kurulur. İlk açılışta başlatıcı kendini günceller; bu birkaç dakika sürebilir.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    private func create() {
        let name = trimmed, engine = engine
        dismiss()
        if let preset {
            Task { if let bottle = await store.create(name, engine: engine, preset: preset) { created(bottle) } }
            return
        }
        Task {
            if await store.perform("“\(name)” oluşturuluyor…", { try $0.createBottle(named: name, engine: engine) }),
               let bottle = store.bottles.first(where: { $0.displayName == name }) {
                created(bottle.name)
            }
        }
    }
}

/// Şişedeki programlardan listede görünecekleri seçtirir.
struct ProgramPickerView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let bottle: Bottle
    let listed: [ListedProgram]
    let location: (URL) -> String
    let save: ([URL]) -> Void

    @State private var found: [ListedProgram]?
    /// Yollar karşılaştırılır; aynı dosyanın URL'leri farklı yazılabilir.
    @State private var chosen: Set<String> = []
    @State private var search = ""
    @State private var problem: String?
    @State private var isCopying = false

    private var visible: [ListedProgram] {
        (found ?? []).filter { program in
            search.isEmpty || [program.name, program.url.lastPathComponent].contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Program Ekle", message: "Yalnızca işaretlediklerin “\(bottle.displayName)” listesinde görünür.") {
                BottleTile(glass: .of(bottle.name), size: 52)
            }
            HStack {
                TextField("Ara", text: $search, prompt: Text("Programlarda ara")).textFieldStyle(.roundedBorder).labelsHidden()
                Button("Dosyadan Ekle…", action: addFile).tint(.primary).help("Listede olmayan bir .exe dosyası seç")
                Button("Klasörden Ekle…", action: addFolder).tint(.primary).disabled(found == nil || isCopying)
                    .help("Kurulum gerektirmeyen bir programın klasörünü şişeye kopyala")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            List(visible) { program in
                Toggle(isOn: isChosen(program)) {
                    HStack(spacing: 10) {
                        ProgramArtwork(program: program, glass: .cherry, size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(program.name).lineLimit(1)
                            Text(location(program.url)).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        }
                    }
                    .padding(.leading, 4)
                }
                .padding(.vertical, 2)
            }
            .overlay {
                if found == nil || isCopying {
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
        .frame(width: 560, height: 520)
        .interactiveDismissDisabled(isCopying)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() }.disabled(isCopying) }
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet") {
                    save((found ?? []).map(\.url).filter { chosen.contains($0.path) })
                    dismiss()
                }
                .disabled(found == nil || isCopying)
            }
        }
        .task(load)
    }

    private func isChosen(_ program: ListedProgram) -> Binding<Bool> {
        Binding { chosen.contains(program.id) } set: {
            if $0 { chosen.insert(program.id) } else { chosen.remove(program.id) }
        }
    }

    @Sendable private func load() async {
        let root = store.cellar.root, name = bottle.name
        let result = await Task.detached { Result { try Cellar(root: root).programs(inBottle: name) } }.value
        // Şişe dışından eklenenler taramada çıkmaz.
        var all = listed
        do {
            all += try result.get().filter { program in !listed.contains { $0.id == program.path } }.map { ListedProgram(url: $0) }
        } catch {
            problem = error.localizedDescription
        }
        chosen = Set(listed.map(\.id))
        found = all
    }

    private func addFolder() {
        guard let folder = choose("Programın klasörünü seç", folders: true, files: false) else { return }
        let root = store.cellar.root, name = bottle.name
        (problem, isCopying) = (nil, true)
        Task {
            let result = await Task.detached { Result { try Cellar(root: root).addProgramFolder(folder, bottle: name) } }.value
            isCopying = false
            do {
                let added = try result.get()
                found = added.map { ListedProgram(url: $0) } + (found ?? [])
                search = ""
                if added.count == 1 { chosen.insert(added[0].path) }
            } catch {
                problem = error.localizedDescription
            }
        }
    }

    private func addFile() {
        guard let file = choose("Bir Windows programı (.exe) seç") else { return }
        guard file.pathExtension.lowercased() == "exe" else {
            problem = MarascoError.notAProgram(file.lastPathComponent).localizedDescription
            return
        }
        problem = nil
        if found?.contains(where: { $0.id == file.path }) != true { found = [ListedProgram(url: file)] + (found ?? []) }
        chosen.insert(file.path)
        search = ""
    }
}

/// Ad ve simge seçimi. Simge, resmi üstüne bırakarak da değiştirilir.
private struct IdentityFields: View {
    @Binding var program: ListedProgram
    let nameLabel: LocalizedStringKey
    @State private var problem: String?

    var body: some View {
        TextField(nameLabel, text: $program.name, prompt: Text(ListedProgram.defaultName(of: program.url)))
        LabeledContent("Simge") {
            HStack {
                ProgramArtwork(program: program, glass: .cherry, size: 40)
                Button("Değiştir…") {
                    if let file = choose("Bir resim (PNG, JPEG, icns, ico) ya da simgesi alınacak bir .exe seç") { _ = use(file) }
                }
                if program.icon != nil { Button("Özgün Simge") { program.icon = nil } }
            }
            .tint(.primary)
        }
        .dropDestination(for: URL.self) { files, _ in files.first.map(use) ?? false }
        if let problem { Text(problem).font(.callout).foregroundStyle(Theme.amberText) }
    }

    private func use(_ file: URL) -> Bool {
        guard let icon = ProgramIcon.icns(fromFile: file) else {
            problem = String(localized: "“\(file.lastPathComponent)” dosyasından simge okunamadı.")
            return false
        }
        program.icon = icon
        problem = nil
        return true
    }
}

struct ProgramSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State var program: ListedProgram
    let save: (ListedProgram) -> Void

    @State private var arguments = ""

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Programı Düzenle", message: "Listedeki görünümü değişir, programın dosyası aynı kalır.") {
                ProgramArtwork(program: program, glass: .cherry, size: 52)
            }
            Form {
                IdentityFields(program: $program, nameLabel: "Ad")
                TextField("Başlatma seçenekleri", text: $arguments, prompt: Text("İsteğe bağlı"))
                    .help("Programa verilecek seçenekler. Boşluk içerenleri çift tırnağa al.")
                LabeledContent("Dosya", value: program.url.lastPathComponent)
            }
            .formStyle(.grouped)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 460)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet") {
                    program.arguments = ArgumentLine.split(arguments)
                    save(program)
                    dismiss()
                }
            }
        }
        .onAppear { arguments = ArgumentLine.join(program.arguments) }
    }
}

struct PackageView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let bottle: Bottle
    @State var program: ListedProgram

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Mac Uygulaması Yap", message: "Programı çift tıklayarak açılan bir uygulamaya çevir.") {
                ProgramArtwork(program: program, glass: .cherry, size: 52)
            }
            Form {
                IdentityFields(program: $program, nameLabel: "Uygulama adı")
                LabeledContent("Program", value: program.url.lastPathComponent)
                LabeledContent("Şişe", value: bottle.displayName)
                Text("Uygulama, ev klasöründeki Uygulamalar'a konur ve yalnızca bu Mac'te çalışır.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .formStyle(.grouped)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 460)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Paketle", action: package).disabled(program.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func package() {
        let name = program.name.trimmingCharacters(in: .whitespaces)
        let bottle = bottle.name, program = program, launcher = store.launcher
        let folder = URL.homeDirectory.appending(path: "Applications", directoryHint: .isDirectory)
        dismiss()
        Task {
            let done = await store.perform("“\(name)” paketleniyor…") {
                _ = try $0.createApp(named: name, bottle: bottle, program: program.url, arguments: program.arguments,
                                     icon: program.icon, launcher: launcher, in: folder)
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
        .frame(width: 480, height: 480)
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
                ForEach(WineDistributor.allCases.filter { !store.isInstalled($0) }, id: \.self) { distributor in
                    LabeledContent {
                        Button("İndir ve Kur") { Task { await store.installWine(from: distributor) } }.tint(.primary)
                    } label: {
                        Text(verbatim: "Wine \(distributor.download.version) (\(distributor.title))")
                        Text(distributor.summary)
                    }
                }
                Button("Dosyadan Motor Ekle…", action: addEngine).tint(.primary)
            }
            .disabled(store.busy != nil)
            Section("Grafik") {
                if store.installedGraphics.contains(.dxvk) {
                    installed("DXVK")
                } else {
                    Button("DXVK Ekle…", action: addDXVK).tint(.primary)
                    Link("DXVK-macOS'u indir (adında “builtin” olmayan arşiv)",
                         destination: URL(string: "https://github.com/Gcenx/DXVK-macOS/releases")!)
                }
            }
            .disabled(store.busy != nil)
            if store.busy != nil { BusyStatus() }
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

extension WineDistributor {
    /// Seçerken gösterilen açıklama.
    var summary: String {
        let size = download.size.formatted(.byteCount(style: .file))
        return switch self {
        case .marasco: String(localized: "Marasco için derlendi: DXMT ve Marasco'nun düzeltmeleriyle gelir. GitHub'dan iner, \(size).")
        case .gcenx: String(localized: "Gcenx'in yamasız derlemesi: DXMT ve Marasco'nun düzeltmeleri yok. GitHub'dan iner, \(size).")
        }
    }
}
