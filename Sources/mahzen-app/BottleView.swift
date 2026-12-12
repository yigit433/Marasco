import MahzenCore
import SwiftUI

struct BottleView: View {
    @EnvironmentObject private var store: Store
    let bottle: Bottle

    @State private var programs: [URL] = []
    @State private var drives: [(letter: String, path: String)] = []
    @State private var packaging: URL?
    @State private var confirmsTrash = false

    private var prefix: URL { store.cellar.prefix(of: bottle) }
    private var running: [Store.Running] { store.running.filter { $0.bottle == bottle.name } }

    var body: some View {
        Form {
            Section("Programlar") {
                ForEach(programs, id: \.self) { program in
                    ProgramRow(program: program, location: location(of: program)) {
                        store.run(program, in: bottle)
                    } package: {
                        packaging = program
                    }
                }
                if programs.isEmpty {
                    Text("Kurulu program yok. Bir kurulum dosyasını ya da programı aşağıdan çalıştır.")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Button("Dosyadan Çalıştır…") { pick(installers: true) { store.run($0, in: bottle) } }
                    Button("Dosyadan Paketle…") { pick { packaging = $0 } }
                }
            }

            if !running.isEmpty {
                Section("Çalışıyor") {
                    ForEach(running) { Text($0.name) }
                    Button("Hepsini Kapat", role: .destructive) { stop() }
                        .help("Kaydedilmemiş değişiklikler kaybolur")
                }
            }

            Section("Grafik") {
                Picker("DirectX", selection: graphics) {
                    Text("Wine").tag(Graphics?.none)
                    ForEach(store.installedGraphics, id: \.self) { Text($0.title).tag(Graphics?.some($0)) }
                }
                .disabled(store.busy != nil || !running.isEmpty)
                if store.installedGraphics.isEmpty {
                    Text("DirectX 10 ve 11 oyunları için Bileşenler'den DXVK ekle.").foregroundStyle(.secondary)
                }
            }

            Section {
                ForEach(drives, id: \.letter) { drive in
                    LabeledContent("\(drive.letter.uppercased()):") {
                        Text(drive.path).lineLimit(1).truncationMode(.middle)
                        Button("Kaldır", systemImage: "minus.circle") {
                            store.attempt { try WinePrefix(prefix).unshare(drive.letter) }
                            refresh()
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .help("Paylaşımı kaldır; klasör silinmez")
                    }
                }
                Button("Klasör Paylaş…") {
                    guard let folder = choose("Şişenin görebileceği klasörü seç", folders: true, files: false) else { return }
                    store.attempt { try WinePrefix(prefix).share(folder) }
                    refresh()
                }
            } header: {
                Text("Paylaşılan klasörler")
            } footer: {
                if seesWholeDisk {
                    Label("Bu şişe eski ayarla oluşturulmuş ve tüm diskini görüyor.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                } else {
                    Text("Şişe bir güvenlik sınırı değildir. Güvenmediğin programları çalıştırma.")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(bottle.name)
        .navigationSubtitle(bottle.engine)
        .toolbar {
            Menu("Şişe", systemImage: "ellipsis.circle") {
                Button("C: Sürücüsünü Finder'da Aç") { NSWorkspace.shared.open(prefix.appending(path: "drive_c")) }
                Button("Programları Kapat") { stop() }
                Divider()
                Button("Çöp Sepeti'ne Taşı…", role: .destructive) { confirmsTrash = true }
            }
            .disabled(store.busy != nil)
        }
        .confirmationDialog("“\(bottle.name)” Çöp Sepeti'ne taşınsın mı?", isPresented: $confirmsTrash) {
            Button("Çöp Sepeti'ne Taşı", role: .destructive) { trash() }
        } message: {
            Text("İçindeki programlar kapatılır. Bu şişeden paketlenen uygulamalar artık açılmaz.")
        }
        .sheet(item: $packaging) { PackageView(bottle: bottle, program: $0) }
        .onAppear(perform: refresh)
        .onChange(of: running.count) { refresh() }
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
            programs = try store.cellar.programs(inBottle: bottle.name)
            // Z: Wine'ın kendi sürücüsüdür.
            drives = try WinePrefix(prefix).drives().filter { $0.key != "z" }
                .sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        }
    }

    private func pick(installers: Bool = false, _ action: (URL) -> Void) {
        let message = installers ? "Bir program ya da kurulum dosyası (.exe, .msi, .msp) seç" : "Bir Windows programı (.exe) seç"
        guard let file = choose(message) else { return }
        guard file.pathExtension.lowercased() == "exe" || (installers && InstallerPackage(file) != nil) else {
            let name = file.lastPathComponent
            store.show(installers ? MahzenError.notRunnable(name) : MahzenError.notAProgram(name))
            return
        }
        action(file)
    }

    private func stop() {
        let name = bottle.name
        Task { await store.perform("Programlar kapatılıyor…") { try $0.stopPrograms(inBottle: name) } }
    }

    private func trash() {
        let name = bottle.name
        Task {
            await store.perform("Çöp Sepeti'ne taşınıyor…") {
                try $0.stopPrograms(inBottle: name)
                try $0.trashBottle(named: name)
            }
        }
    }
}

private struct ProgramRow: View {
    let program: URL
    let location: String
    let run: () -> Void
    let package: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(program.deletingPathExtension().lastPathComponent)
                Text(location).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            Button("Paketle…", action: package)
            Button("Çalıştır", action: run).buttonStyle(.borderedProminent)
        }
    }
}

extension Graphics {
    var title: String {
        switch self {
        case .dxvk: "DXVK (DirectX 10 ve 11)"
        }
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
