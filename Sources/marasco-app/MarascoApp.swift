import MarascoCore
import SwiftUI

@main
struct MarascoApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        Window("Marasco", id: "main") {
            ContentView()
                .environmentObject(store)
                .tint(Glass.cherry.accent)
                .frame(minWidth: 760, minHeight: 500)
        }
        .defaultSize(width: 980, height: 700)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("Marasco Hakkında") { showAboutPanel() }
                Button("Güncellemeleri Denetle…") { Task { await store.checkUpdates() } }
                    .disabled(!store.canUpdate || store.busy != nil)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(store)
                .tint(Glass.cherry.accent)
        }
    }
}

/// Kenar çubuğunda kitaplığın seçimi. Şişe adları nokta ile başlayamaz, karışmaz.
let librarySelection = ".library"

struct ContentView: View {
    @EnvironmentObject private var store: Store
    @State private var selection: String?
    @State private var showsNewBottle = false
    @State private var showsComponents = false
    @State private var distributor = WineDistributor.recommended
    /// Çöp Sepeti'ne taşınması için onay bekleyen şişe.
    @State private var trashing: Bottle?
    @State private var renaming: Bottle?
    @State private var newName = ""

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                if !store.bottles.isEmpty {
                    Label("Kitaplık", systemImage: "square.grid.2x2").tag(librarySelection)
                }
                if !store.bottles.isEmpty {
                    Section("Şişeler") {
                        ForEach(store.bottles, id: \.name) { bottle in
                            BottleRow(bottle: bottle, count: store.running.count { $0.bottle == bottle.name })
                                .contextMenu {
                                    Button("Yeniden Adlandır…") { rename(bottle) }.disabled(store.busy != nil)
                                    Button("Çöp Sepeti'ne Taşı…", role: .destructive) { trashing = bottle }
                                        .disabled(store.busy != nil)
                                }
                        }
                    }
                }
            }
            .onDeleteCommand { if store.busy == nil { trashing = store.bottles.first { $0.name == selection } } }
            .navigationSplitViewColumnWidth(min: 180, ideal: 210)
            .toolbar {
                Button("Yeni Şişe", systemImage: "plus") { showsNewBottle = true }
                    .disabled(store.engines.isEmpty || store.busy != nil)
                    .help("Yeni bir Windows ortamı oluştur")
            }
        } detail: {
            detail
                .toolbar {
                    Spacer()  // Başlık gizliyken düğmeler sağda kalsın.
                    Button("Bileşenler", systemImage: "shippingbox") { showsComponents = true }
                        .help("Wine motorları ve DXVK")
                }
        }
        .safeAreaInset(edge: .bottom) {
            if store.busy != nil {
                BusyStatus()
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: .capsule)
                    .overlay { Capsule().strokeBorder(.separator) }
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                    .padding(.bottom, 14)
            }
        }
        .confirmationDialog("“\(trashing?.displayName ?? "")” Çöp Sepeti'ne taşınsın mı?", isPresented: confirmsTrash,
                            presenting: trashing) { bottle in
            Button("Çöp Sepeti'ne Taşı", role: .destructive) { trash(bottle.name) }
        } message: { _ in
            Text("Şişeye kurulan programlar da gider ve açık olanlar kapatılır. Bu şişeden paketlenen uygulamalar artık açılmaz.")
        }
        .alert("Şişeyi Yeniden Adlandır", isPresented: isRenaming, presenting: renaming) { bottle in
            TextField("Ad", text: $newName)
            Button("Kaydet") {
                store.attempt { try store.cellar.renameBottle(named: bottle.name, to: newName) }
                store.reload()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: { _ in
            Text("Programların ve bu şişeden paketlenen uygulamalar etkilenmez.")
        }
        .sheet(isPresented: $showsNewBottle) { NewBottleView { selection = $0 } }
        .sheet(isPresented: $showsComponents) { ComponentsView() }
        .errorAlert(store, enabled: !showsComponents)  // Açık sayfa kendi uyarısını gösterir.
        .onAppear {
            store.reload()
            selection = selection ?? store.bottles.first?.name
            store.checkUpdatesIfDue()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.reload()
            store.checkUpdatesIfDue()
        }
    }

    private var confirmsTrash: Binding<Bool> {
        Binding { trashing != nil } set: { if !$0 { trashing = nil } }
    }

    private var isRenaming: Binding<Bool> {
        Binding { renaming != nil } set: { if !$0 { renaming = nil } }
    }

    private func rename(_ bottle: Bottle) {
        newName = bottle.displayName
        renaming = bottle
    }

    private func trash(_ name: String) {
        Task {
            let done = await store.perform("Çöp Sepeti'ne taşınıyor…") {
                try $0.stopPrograms(inBottle: name)
                try $0.trashBottle(named: name)
            }
            if done, selection == name { selection = store.bottles.first?.name }
        }
    }

    @ViewBuilder private var detail: some View {
        if store.needsRosetta {
            Welcome(title: "Rosetta 2 gerekli",
                    message: "Terminal'de şu komutu çalıştırıp lisansı kabul et:\nsoftwareupdate --install-rosetta") {}
        } else if store.engines.isEmpty {
            Welcome(title: "Marasco'ya hoş geldin", message: "Windows programlarını çalıştırmak için önce Wine gerekir.") {
                Picker("Dağıtımcı", selection: $distributor) {
                    ForEach(WineDistributor.allCases, id: \.self) { Text(verbatim: $0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
                Button("Wine \(distributor.download.version) İndir ve Kur") { Task { await store.installWine(from: distributor) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.busy != nil)
                Text(distributor.summary)
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("Elimde Wine var…") { showsComponents = true }.buttonStyle(.link)
            }
        } else if selection == librarySelection, !store.bottles.isEmpty {
            LibraryView { selection = $0 }
        } else if let bottle = store.bottles.first(where: { $0.name == selection }) {
            BottleView(bottle: bottle) { rename(bottle) } trash: { trashing = bottle }.id(bottle.name)
        } else {
            Welcome(title: store.bottles.isEmpty ? "İlk şişeni oluştur" : "Bir şişe seç",
                    message: "Şişe, Windows programlarını kurduğun ayrı bir ortamdır.",
                    glass: .cherry) {
                Button("Yeni Şişe") { showsNewBottle = true }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.busy != nil)
            }
        }
    }
}

/// Süren işin açıklaması; indirmelerde yüzde ve iptal düğmesi de gösterir.
struct BusyStatus: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        HStack(spacing: 10) {
            if let progress = store.progress {
                ProgressView(value: progress).frame(width: 90)
                Text(store.busy ?? "")
                Text(progress.formatted(.percent.precision(.fractionLength(0)))).monospacedDigit().foregroundStyle(.secondary)
                Button("Vazgeç") { store.cancelDownload() }.controlSize(.small).tint(.primary)
            } else {
                ProgressView().controlSize(.small)
                Text(store.busy ?? "")
            }
        }
    }
}

private struct BottleRow: View {
    let bottle: Bottle
    let count: Int

    var body: some View {
        HStack(spacing: 10) {
            BottleTile(glass: .of(bottle.name))
            VStack(alignment: .leading, spacing: 1) {
                Text(bottle.displayName).lineLimit(1)
                (count == 0 ? Text(bottle.engine) : Text("\(count) program açık"))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            if count > 0 {
                Spacer(minLength: 0)
                Circle().fill(Theme.amberBottom).frame(width: 7, height: 7).accessibilityHidden(true)
            }
        }
        .padding(.vertical, 4)
    }
}

extension View {
    @MainActor func errorAlert(_ store: Store, enabled: Bool = true) -> some View {
        let shown = Binding { enabled && store.showsError } set: { store.showsError = $0 }
        return alert("İşlem tamamlanamadı", isPresented: shown, presenting: store.errorMessage) { _ in
            Button("Tamam") {}
        } message: { Text($0) }
    }
}
