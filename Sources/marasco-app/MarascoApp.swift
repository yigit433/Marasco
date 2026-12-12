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
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: Store
    @State private var selection: String?
    @State private var showsNewBottle = false
    @State private var showsComponents = false

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                if !store.bottles.isEmpty {
                    Section("Şişeler") {
                        ForEach(store.bottles, id: \.name) { bottle in
                            BottleRow(bottle: bottle, count: store.running.count { $0.bottle == bottle.name })
                        }
                    }
                }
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
                    Spacer()  // Başlık gizliyken düğmeler sağda kalsın.
                    Button("Bileşenler", systemImage: "shippingbox") { showsComponents = true }
                        .help("Wine motorları ve DXVK")
                }
        }
        .safeAreaInset(edge: .bottom) {
            if let busy = store.busy {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(busy)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: .capsule)
                .overlay { Capsule().strokeBorder(.separator) }
                .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                .padding(.bottom, 14)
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
            Welcome(title: "Rosetta 2 gerekli",
                    message: "Terminal'de şu komutu çalıştırıp lisansı kabul et:\nsoftwareupdate --install-rosetta") {}
        } else if store.engines.isEmpty {
            Welcome(title: "Marasco'ya hoş geldin", message: "Windows programlarını çalıştırmak için önce bir Wine motoru ekle.") {
                Button("Bileşenleri Aç") { showsComponents = true }.buttonStyle(.borderedProminent)
            }
        } else if let bottle = store.bottles.first(where: { $0.name == selection }) {
            BottleView(bottle: bottle).id(bottle.name)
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

private struct BottleRow: View {
    let bottle: Bottle
    let count: Int

    var body: some View {
        HStack(spacing: 10) {
            BottleTile(glass: .of(bottle.name))
            VStack(alignment: .leading, spacing: 1) {
                Text(bottle.name).lineLimit(1)
                Text(count == 0 ? bottle.engine : "\(count) program açık")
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
