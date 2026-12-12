import SwiftUI

@main
struct MahzenApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        Window("Mahzen", id: "main") {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 720, minHeight: 460)
        }
        .defaultSize(width: 880, height: 600)
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: Store
    @State private var selection: String?
    @State private var showsNewBottle = false
    @State private var showsComponents = false

    var body: some View {
        NavigationSplitView {
            List(store.bottles, id: \.name, selection: $selection) { bottle in
                Label(bottle.name, systemImage: "wineglass")
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 210)
            .toolbar {
                Button("Yeni Şişe", systemImage: "plus") { showsNewBottle = true }
                    .disabled(store.engines.isEmpty || store.busy != nil)
                    .help("Yeni bir Windows ortamı oluştur")
            }
        } detail: {
            detail
                .toolbar {
                    Button("Bileşenler", systemImage: "shippingbox") { showsComponents = true }
                        .help("Wine motorları ve DXVK")
                }
        }
        .safeAreaInset(edge: .bottom) {
            if let busy = store.busy {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(busy)
                    Spacer()
                }
                .padding(10)
                .background(.bar)
            }
        }
        .sheet(isPresented: $showsNewBottle) { NewBottleView { selection = $0 } }
        .sheet(isPresented: $showsComponents) { ComponentsView() }
        .errorAlert(store, enabled: !showsComponents)  // Açık sayfa kendi uyarısını gösterir.
        .onAppear {
            store.reload()
            selection = selection ?? store.bottles.first?.name
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.reload()
        }
    }

    @ViewBuilder private var detail: some View {
        if store.needsRosetta {
            ContentUnavailableView {
                Label("Rosetta 2 gerekli", systemImage: "cpu")
            } description: {
                Text("Terminal'de şu komutu çalıştırıp lisansı kabul et:\nsoftwareupdate --install-rosetta")
                    .textSelection(.enabled)
            }
        } else if store.engines.isEmpty {
            ContentUnavailableView {
                Label("Wine motoru yok", systemImage: "shippingbox")
            } description: {
                Text("Başlamak için bir Wine derlemesi ekle.")
            } actions: {
                Button("Bileşenleri Aç") { showsComponents = true }.buttonStyle(.borderedProminent)
            }
        } else if let bottle = store.bottles.first(where: { $0.name == selection }) {
            BottleView(bottle: bottle).id(bottle.name)
        } else {
            ContentUnavailableView {
                Label(store.bottles.isEmpty ? "Henüz şişe yok" : "Bir şişe seç", systemImage: "wineglass")
            } description: {
                Text("Şişe, Windows programlarını kurduğun ayrı bir ortamdır.")
            } actions: {
                Button("Yeni Şişe") { showsNewBottle = true }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.busy != nil)
            }
        }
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
