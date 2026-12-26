import MarascoCore
import SwiftUI

struct BottleView: View {
    @EnvironmentObject private var store: Store
    let bottle: Bottle
    /// Pencerelerini, kenar çubuğuyla ortak olduğu için üst görünüm sorar.
    let rename: () -> Void
    let trash: () -> Void

    @State private var programs: [ListedProgram] = []
    @State private var drives: [(letter: String, path: String)] = []
    @State private var packaging: ListedProgram?
    @State private var editing: ListedProgram?
    @State private var picksPrograms = false
    @State private var isDropTarget = false
    /// Sürüklenip bırakılan, onay bekleyen dosya.
    @State private var dropped: URL?
    /// Geçilmesi için onay bekleyen Wine motoru.
    @State private var newEngine: String?
    /// Şişenin kayıt defterinden okunur; listede olmayan bir sürümse nil.
    @State private var windowsVersion: WindowsVersion?
    /// Geçilmesi için onay bekleyen Windows sürümü.
    @State private var newVersion: WindowsVersion?
    @State private var snapshots: [Snapshot] = []
    /// Geri yüklenmesi ya da silinmesi için onay bekleyen görüntü.
    @State private var restoring: Snapshot?
    @State private var deleting: Snapshot?
    /// Kurulması için onay bekleyen bileşen.
    @State private var installing: Component?

    private var glass: Glass { .of(bottle.name) }
    private var prefix: URL { store.cellar.prefix(of: bottle) }
    private var running: [Store.Running] { store.running.filter { $0.bottle == bottle.name } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                programList
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14, alignment: .top)], spacing: 14) {
                    if store.engines.count > 1 { enginePanel }
                    windowsPanel
                    graphicsPanel
                    foldersPanel
                    isolationPanel
                    keyboardPanel
                    snapshotsPanel
                    componentsPanel
                }
            }
            .tint(.primary)  // Vişne rengi yazı, koyu düğmelerin üstünde okunmuyor.
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .overlay { if isDropTarget { dropHint } }
        .dropDestination(for: URL.self) { files, _ in
            guard let file = files.first else { return false }
            return accept(file, installers: true) { dropped = $0 }
        } isTargeted: { isDropTarget = $0 }
        .navigationTitle(bottle.displayName)
        .hidesToolbarTitle()
        .toolbar {
            Menu("Şişe", systemImage: "ellipsis.circle") {
                Button("C: Sürücüsünü Finder'da Aç") { NSWorkspace.shared.open(prefix.appending(path: "drive_c")) }
                Button("Programları Kapat") { stop() }
                Button("Yeniden Adlandır…") { rename() }
                Button("Sorun Raporu Oluştur…") { store.saveReport(for: bottle) }
                Divider()
                Button("Çöp Sepeti'ne Taşı…", role: .destructive) { trash() }
            }
            .tint(.primary)
            .disabled(store.busy != nil)
        }
        .confirmationDialog("“\(dropped?.lastPathComponent ?? "")” çalıştırılsın mı?", isPresented: confirmsDrop,
                            presenting: dropped) { file in
            Button("Çalıştır") { store.run(file, in: bottle) }
        } message: { _ in
            Text("“\(bottle.displayName)” şişesinde açılır. Güvenmediğin programları çalıştırma.")
        }
        .confirmationDialog("\(installing?.title ?? "") kurulsun mu?", isPresented: confirmsInstall,
                            presenting: installing) { component in
            Button("Kur") {
                Task {
                    await store.install(component, in: bottle)
                    refresh()
                }
            }
        } message: { component in
            Text("Microsoft'tan \(component.size.formatted(.byteCount(style: .file))) indirilir. Kurulumdan önce şişenin anlık görüntüsü alınır; kurulum yarıda kalırsa şişe eski hâline döner. Bu şişedeki açık programlar kapatılır.")
        }
        .confirmationDialog("“\(bottle.displayName)” “\(newEngine ?? "")” motoruna geçsin mi?", isPresented: confirmsEngine,
                            presenting: newEngine) { engine in
            Button("Geçir") { switchEngine(to: engine) }
        } message: { _ in
            Text("Bu şişedeki açık programlar kapatılır. Kurulu programların ve dosyaların korunur. İşlem bir dakika kadar sürebilir.")
        }
        .confirmationDialog("“\(bottle.displayName)” \(restoring.map(Self.date) ?? "") tarihindeki hâline dönsün mü?",
                            isPresented: confirmsRestore, presenting: restoring) { snapshot in
            Button("Geri Yükle") { restore(snapshot) }
        } message: { _ in
            Text("Bu tarihten sonra kurulan programlar ve değişen dosyalar kaybolur. Açık programlar kapatılır.")
        }
        .confirmationDialog("\(deleting.map(Self.date) ?? "") tarihli anlık görüntü silinsin mi?", isPresented: confirmsDelete,
                            presenting: deleting) { snapshot in
            Button("Sil", role: .destructive) { delete(snapshot) }
        }
        .sheet(item: $editing) { ProgramSettingsView(program: $0, save: saveSettings) }
        .sheet(item: $packaging) { PackageView(bottle: bottle, program: $0) }
        .sheet(isPresented: $picksPrograms) {
            ProgramPickerView(bottle: bottle, listed: programs, location: location, save: list)
        }
        .onAppear(perform: refresh)
        .onChange(of: running.count) { refresh() }
        // Şişe Marasco dışında, örneğin komut satırından değişmiş olabilir.
        .onChange(of: bottle) { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text(bottle.displayName)
                    .font(.system(.largeTitle, design: .serif, weight: .semibold))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Text(summary).foregroundStyle(Theme.cream.opacity(0.85)).lineLimit(1)
                HStack(spacing: 10) {
                    Button { pick(installers: true) { store.run($0, in: bottle) } } label: {
                        Text("Dosyadan Çalıştır…")
                            .fontWeight(.semibold)
                            .foregroundStyle(Glass.cherry.bottom)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Theme.cream, in: .capsule)
                            .contentShape(.capsule)
                    }
                    .help("Bir program ya da kurulum dosyası aç (.exe, .msi, .msp)")
                    if !running.isEmpty {
                        Button(action: stop) {
                            Text("Hepsini Kapat")
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .overlay { Capsule().strokeBorder(Theme.cream.opacity(0.6)) }
                                .contentShape(.capsule)
                        }
                        .help("Kaydedilmemiş değişiklikler kaybolur")
                        .disabled(store.busy != nil)
                    }
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
            }
            .padding(.vertical, 22)
            .layoutPriority(1)
            Spacer(minLength: 0)
            // Dar pencerede ad ve düğmelere yer kalsın diye kemerler azalır.
            ViewThatFits(in: .horizontal) {
                Arcade(glass: glass)
                Arcade(glass: glass, sides: 1)
                Arcade(glass: glass, sides: 0)
            }
        }
        .foregroundStyle(Theme.cream)
        .padding(.horizontal, 24)
        .background(Glass.cherry.wall)
        .clipShape(.rect(cornerRadius: 16))
        .overlay {
            // Metal kenara vuran ışık.
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(LinearGradient(colors: [Color(hex: 0xC98A9A).opacity(0.7), .clear], startPoint: .top, endPoint: .center))
        }
    }

    private var summary: String {
        var parts = [bottle.engine, bottle.graphics?.rawValue.uppercased() ?? "Wine DirectX"]
        if !running.isEmpty { parts.append(String(localized: "\(running.count) program açık")) }
        return parts.joined(separator: "  ·  ")
    }

    @ViewBuilder private var programList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Programlar").font(.title3.weight(.semibold))
                Spacer()
                Button("Program Ekle…", systemImage: "plus") { picksPrograms = true }
                    .help("Bu listede görünecek programları seç")
                Button("Dosyadan Uygulama Yap…") { pick { packaging = ListedProgram(url: $0) } }
                    .help("Bir .exe dosyasını çift tıklanan Mac uygulamasına çevir")
            }
            if programs.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "plus.square.dashed").font(.title).foregroundStyle(Theme.amberText).padding(.bottom, 4)
                    Text("Liste boş").font(.headline)
                    Text("Kurulu programlardan istediklerini Program Ekle ile seç.\nKurulum dosyasını buraya sürükleyip çalıştırabilirsin.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .background {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 14)], spacing: 14) {
                    ForEach(programs) { program in
                        ProgramCard(program: program, location: location(of: program.url),
                                    isRunning: running.contains { $0.program == program.url }) {
                            store.run(program.url, arguments: program.arguments, in: bottle)
                        } runWithLog: {
                            store.run(program.url, arguments: program.arguments, in: bottle, logging: true)
                        } edit: {
                            editing = program
                        } package: {
                            packaging = program
                        } remove: {
                            list(programs.map(\.url).filter { $0 != program.url })
                        }
                    }
                }
            }
        }
    }

    private var enginePanel: some View {
        Panel(title: "Wine motoru", symbol: "wineglass") {
            Picker("Wine motoru", selection: Binding { bottle.engine } set: { if $0 != bottle.engine { newEngine = $0 } }) {
                ForEach(store.engines, id: \.name) { Text($0.name).tag($0.name) }
                if !store.engines.contains(where: { $0.name == bottle.engine }) { Text(bottle.engine).tag(bottle.engine) }
            }
            .labelsHidden()
            .disabled(store.busy != nil || !running.isEmpty)
            Text(running.isEmpty ? "Bu şişedeki programları çalıştıran Wine derlemesi." : "Değiştirmek için önce açık programları kapat.")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private var windowsPanel: some View {
        Panel(title: "Windows sürümü", symbol: "pc") {
            Picker("Windows sürümü", selection: Binding { windowsVersion } set: { if $0 != windowsVersion { newVersion = $0 } }) {
                ForEach(WindowsVersion.allCases, id: \.self) { Text(verbatim: $0.title).tag(WindowsVersion?.some($0)) }
                if windowsVersion == nil { Text("Başka bir sürüm").tag(WindowsVersion?.none) }
            }
            .labelsHidden()
            .disabled(store.busy != nil)
            Text("Eski yazılımlar için Windows 7, güncel kurulum ve paketler için Windows 10 veya 11 seç.")
                .font(.callout).foregroundStyle(.secondary)
        }
        // body'deki pencerelere eklenince derleyici ifadeyi çözemiyor.
        .confirmationDialog("“\(bottle.displayName)” \(newVersion?.title ?? "") sürümüne geçsin mi?", isPresented: confirmsVersion,
                            presenting: newVersion) { version in
            Button("Geçir") { switchVersion(to: version) }
        } message: { _ in
            Text("Bu şişedeki açık programlar kapatılır; kaydedilmemiş değişiklikler kaybolur.")
        }
    }

    private var graphicsPanel: some View {
        Panel(title: "Grafik", symbol: "display") {
            Picker("DirectX", selection: graphics) {
                Text(verbatim: "Wine").tag(Graphics?.none)
                ForEach(availableGraphics, id: \.self) { Text($0.title).tag(Graphics?.some($0)) }
            }
            .disabled(store.busy != nil || !running.isEmpty)
            Toggle("Performans göstergesi", isOn: hud)
                .help("Kare hızını ve kare sürelerini pencerenin köşesinde gösterir. Yalnızca DXMT ya da DXVK ile çizen oyunlarda görünür; programı yeniden açınca geçerli olur.")
            Text(graphicsNote).font(.callout).foregroundStyle(.secondary)
        }
    }

    private var keyboardPanel: some View {
        Panel(title: "Klavye", symbol: "command") {
            Toggle("⌘ tuşu Ctrl gibi çalışsın", isOn: commandAsControl)
                .disabled(store.busy != nil)
            Text(bottle.usesCommandAsControl
                 ? "⌘C kopyalar, ⌘V yapıştırır, ⌘S kaydeder. Değiştirince bu şişedeki açık programlar kapatılır."
                 : "Windows kısayolları Ctrl ile çalışır; ⌘ tuşu Mac'te kalır. Değiştirince bu şişedeki açık programlar kapatılır.")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private var commandAsControl: Binding<Bool> {
        Binding { bottle.usesCommandAsControl } set: { choice in
            let name = bottle.name
            Task {
                await store.perform("Klavye ayarı değiştiriliyor…") { try $0.setCommandAsControl(choice, bottle: name) }
                refresh()
            }
        }
    }

    private var hud: Binding<Bool> {
        Binding { bottle.showsHUD } set: { shown in
            store.attempt { try store.cellar.setHUD(shown, bottle: bottle.name) }
            store.reload()
        }
    }

    private var availableGraphics: [Graphics] { store.cellar.availableGraphics(for: bottle) }

    private var graphicsNote: LocalizedStringResource {
        if availableGraphics.isEmpty { return "DirectX 10 ve 11 oyunları için Bileşenler'den DXVK ekle." }
        if !running.isEmpty { return "Değiştirmek için önce açık programları kapat." }
        return availableGraphics.contains(.dxmt) ? "DirectX 10 ve 11 oyunlarında DXMT'yi seç." : "DirectX 10 ve 11 oyunlarında DXVK'yi seç."
    }

    private var foldersPanel: some View {
        Panel(title: "Paylaşılan klasörler", symbol: "folder") {
            ForEach(drives, id: \.letter) { drive in
                HStack {
                    Text(verbatim: "\(drive.letter.uppercased()):").fontWeight(.semibold).monospaced()
                    Text(drive.path).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).help(drive.path)
                    Spacer()
                    Button("Paylaşımı kaldır", systemImage: "minus.circle") {
                        store.attempt { try WinePrefix(prefix).unshare(drive.letter) }
                        refresh()
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .tint(.secondary)
                    .help("Paylaşımı kaldır; klasör silinmez")
                }
            }
            if drives.isEmpty {
                Text("Bu şişeyle paylaşılan klasör yok.").foregroundStyle(.secondary)
            }
            Button("Klasör Paylaş…") {
                guard let folder = choose("Şişenin görebileceği klasörü seç", folders: true, files: false) else { return }
                store.attempt { try WinePrefix(prefix).share(folder) }
                refresh()
            }
            if seesWholeDisk {
                Label("Bu şişe eski ayarla oluşturulmuş ve tüm diskini görüyor.", systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(Theme.amberText)
            } else if bottle.isIsolated, !running.isEmpty {
                Text("Yeni paylaşılan klasörleri görmek için önce açık programları kapat.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var isolationPanel: some View {
        Panel(title: "Yalıtım", symbol: "lock.shield") {
            Toggle("Mac dosyalarımı koru", isOn: isolation)
                .toggleStyle(.switch)
                .tint(Glass.cherry.accent)
                .disabled(store.busy != nil || !running.isEmpty)
            Toggle("İnternete erişebilsin", isOn: online)
                .toggleStyle(.switch)
                .tint(Glass.cherry.accent)
                .disabled(store.busy != nil || !running.isEmpty || !bottle.isIsolated)
            Text(isolationNote).font(.callout).foregroundStyle(.secondary)
        }
    }

    private var isolationNote: LocalizedStringResource {
        if !running.isEmpty { return "Değiştirmek için önce açık programları kapat." }
        if !bottle.isIsolated {
            return "Programlar Mac'indeki bütün dosyalarına ulaşabilir. Güvenmediğin programları çalıştırma. İnterneti kapatmak için önce dosyalarını koru."
        }
        return bottle.isOffline
            ? "Programlar yalnızca bu şişeyi ve paylaşılan klasörleri görür, internete ve yerel ağa çıkamaz. Güvenmediğin programları yine de çalıştırma."
            : "Programlar yalnızca bu şişeyi ve paylaşılan klasörleri görür. İnternete erişebilirler. Güvenmediğin programları yine de çalıştırma."
    }

    private var isolation: Binding<Bool> {
        Binding { bottle.isIsolated } set: { choice in
            let name = bottle.name
            Task {
                await store.perform("Yalıtım değiştiriliyor…") { try $0.setIsolated(choice, bottle: name) }
                refresh()
            }
        }
    }

    private var snapshotsPanel: some View {
        Panel(title: "Anlık görüntüler", symbol: "clock.arrow.circlepath") {
            ForEach(snapshots) { snapshot in
                HStack {
                    Text(Self.date(snapshot)).monospacedDigit()
                    if let label = snapshot.label { Text(label).foregroundStyle(.secondary).lineLimit(1).help(label) }
                    Spacer()
                    Button("Geri yükle", systemImage: "arrow.uturn.backward.circle") { restoring = snapshot }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).help("Şişeyi bu hâline döndür")
                    Button("Sil", systemImage: "trash") { deleting = snapshot }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).help("Anlık görüntüyü sil")
                }
                .disabled(store.busy != nil || !running.isEmpty)
            }
            Button("Şimdi Kaydet", systemImage: "plus.circle") { takeSnapshot() }
                .disabled(store.busy != nil || !running.isEmpty)
            Text(snapshotsNote).font(.callout).foregroundStyle(.secondary)
        }
    }

    private var snapshotsNote: LocalizedStringResource {
        if !running.isEmpty { return "Değiştirmek için önce açık programları kapat." }
        return "Bir kurulumdan ya da güncellemeden önce kaydet; bir şey bozulursa şişeyi geri döndürürsün. Görüntüler neredeyse hiç yer kaplamaz."
    }

    private static func date(_ snapshot: Snapshot) -> String {
        snapshot.created.formatted(date: .abbreviated, time: .shortened)
    }

    private var confirmsRestore: Binding<Bool> {
        Binding { restoring != nil } set: { if !$0 { restoring = nil } }
    }

    private var confirmsDelete: Binding<Bool> {
        Binding { deleting != nil } set: { if !$0 { deleting = nil } }
    }

    private func takeSnapshot() {
        let name = bottle.name
        Task {
            await store.perform("Anlık görüntü alınıyor…") { try $0.takeSnapshot(of: name) }
            refresh()
        }
    }

    private func restore(_ snapshot: Snapshot) {
        let name = bottle.name
        Task {
            await store.perform("Şişe geri yükleniyor…") { try $0.restoreSnapshot(snapshot.id, bottle: name) }
            refresh()
        }
    }

    private func delete(_ snapshot: Snapshot) {
        store.attempt { try store.cellar.deleteSnapshot(snapshot.id, bottle: bottle.name) }
        refresh()
    }

    private var componentsPanel: some View {
        Panel(title: "Çalışma kitaplıkları", symbol: "books.vertical") {
            ForEach(Component.allCases, id: \.self) { component in
                HStack {
                    Text(verbatim: component.title)
                    Spacer()
                    if bottle.components?.contains(component) == true {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.secondary).help("Kuruldu")
                    } else {
                        Button("Kur") { installing = component }
                            .help("\(component.size.formatted(.byteCount(style: .file))) indirilir")
                    }
                }
                .disabled(store.busy != nil || !running.isEmpty)
            }
            Text("Bir program “MSVCP140.dll bulunamadı”, “d3dx9_43.dll eksik” ya da “.NET Framework gerekli” derse ilgili bileşeni kur. Dosyalar Microsoft'tan indirilir.")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private var confirmsInstall: Binding<Bool> {
        Binding { installing != nil } set: { if !$0 { installing = nil } }
    }

    private var online: Binding<Bool> {
        Binding { !bottle.isOffline } set: { choice in
            let name = bottle.name
            Task {
                await store.perform("İnternet ayarı değiştiriliyor…") { try $0.setOnline(choice, bottle: name) }
                refresh()
            }
        }
    }

    private var dropHint: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(.regularMaterial)
            .strokeBorder(Glass.cherry.accent, lineWidth: 2)
            .overlay {
                Label("“\(bottle.displayName)” şişesinde çalıştırmak için bırak", systemImage: "arrow.down.doc").font(.title3)
            }
            .padding(12)
            .allowsHitTesting(false)
    }

    private var confirmsDrop: Binding<Bool> {
        Binding { dropped != nil } set: { if !$0 { dropped = nil } }
    }

    private var confirmsEngine: Binding<Bool> {
        Binding { newEngine != nil } set: { if !$0 { newEngine = nil } }
    }

    private func switchEngine(to engine: String) {
        let name = bottle.name
        Task {
            await store.perform("Wine motoru değiştiriliyor…") { try $0.setEngine(engine, bottle: name) }
            refresh()
        }
    }

    private var confirmsVersion: Binding<Bool> {
        Binding { newVersion != nil } set: { if !$0 { newVersion = nil } }
    }

    private func switchVersion(to version: WindowsVersion) {
        let name = bottle.name
        Task {
            await store.perform("Windows sürümü değiştiriliyor…") { try $0.setWindowsVersion(version, bottle: name) }
            refresh()
        }
    }

    private var seesWholeDisk: Bool {
        (try? WinePrefix(prefix).drives().values.contains("/")) == true
    }

    private var graphics: Binding<Graphics?> {
        Binding { bottle.graphics } set: { choice in
            let name = bottle.name
            Task { await store.perform("DirectX bileşeni değiştiriliyor…") { try $0.setGraphics(choice, bottle: name) } }
        }
    }

    private func location(of program: URL) -> String {
        let path = program.deletingLastPathComponent().path
        let drive = prefix.appending(path: "drive_c").path
        return path.hasPrefix(drive) ? "C:" + path.dropFirst(drive.count).replacingOccurrences(of: "/", with: "\\") : path
    }

    private func refresh() {
        store.attempt {
            programs = store.cellar.listedPrograms(of: try store.cellar.bottle(named: bottle.name))
            windowsVersion = WinePrefix(prefix).windowsVersion()
            snapshots = try store.cellar.snapshots(of: bottle.name)
            // Z: Wine'ın kendi sürücüsüdür.
            drives = try WinePrefix(prefix).drives().filter { $0.key != "z" }
                .sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        }
    }

    private func saveSettings(_ program: ListedProgram) {
        store.attempt { try store.cellar.saveSettings(of: program, bottle: bottle.name) }
        refresh()
    }

    private func list(_ programs: [URL]) {
        store.attempt { try store.cellar.setListedPrograms(programs, bottle: bottle.name) }
        refresh()
    }

    private func pick(installers: Bool = false, _ action: (URL) -> Void) {
        let message: LocalizedStringResource = installers ? "Bir program ya da kurulum dosyası (.exe, .msi, .msp) seç" : "Bir Windows programı (.exe) seç"
        guard let file = choose(message) else { return }
        _ = accept(file, installers: installers, action)
    }

    private func accept(_ file: URL, installers: Bool, _ action: (URL) -> Void) -> Bool {
        guard file.pathExtension.lowercased() == "exe" || (installers && InstallerPackage(file) != nil) else {
            let name = file.lastPathComponent
            store.show(installers ? MarascoError.notRunnable(name) : MarascoError.notAProgram(name))
            return false
        }
        action(file)
        return true
    }

    private func stop() {
        let name = bottle.name
        Task { await store.perform("Programlar kapatılıyor…") { try $0.stopPrograms(inBottle: name) } }
    }
}

extension Graphics {
    var title: LocalizedStringResource {
        switch self {
        case .dxmt: "DXMT (DirectX 10 ve 11)"
        case .dxvk: "DXVK (DirectX 10 ve 11)"
        }
    }
}
