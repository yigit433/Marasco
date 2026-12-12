import MahzenCore
import SwiftUI

struct NewBottleView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let created: (String) -> Void

    @State private var name = ""
    @State private var engine = ""

    var body: some View {
        Form {
            TextField("Ad", text: $name)
            Picker("Wine motoru", selection: $engine) {
                ForEach(store.engines, id: \.name) { Text($0.name).tag($0.name) }
            }
            Text("Oluşturma 20 saniye kadar sürebilir. Mac klasörlerin şişeye bağlanmaz.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .frame(width: 400)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Oluştur", action: create).disabled(trimmed.isEmpty || engine.isEmpty)
            }
        }
        .onAppear { engine = store.engines.last?.name ?? "" }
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

struct PackageView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let bottle: Bottle
    let program: URL

    @State private var name = ""

    var body: some View {
        Form {
            TextField("Uygulama adı", text: $name)
            LabeledContent("Program", value: program.lastPathComponent)
            Text("Uygulama, ev klasöründeki Uygulamalar'a konur ve yalnızca bu Mac'te çalışır.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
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
        Form {
            Section("Wine motorları") {
                ForEach(store.engines, id: \.name) { Text($0.name) }
                Button("Motor Ekle…", action: addEngine)
                Link("Wine derlemelerini indir (Gcenx, GitHub)",
                     destination: URL(string: "https://github.com/Gcenx/macOS_Wine_builds/releases")!)
            }
            Section("Grafik") {
                if store.installedGraphics.contains(.dxvk) {
                    LabeledContent("DXVK", value: "Kurulu")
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
        .disabled(store.busy != nil)
        .frame(width: 460, height: 340)
        .errorAlert(store)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Bitti") { dismiss() } }
        }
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
