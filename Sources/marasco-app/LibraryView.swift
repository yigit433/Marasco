import MarascoCore
import SwiftUI

/// Bütün şişelerin listedeki programları tek bir ızgarada.
struct LibraryView: View {
    @EnvironmentObject private var store: Store
    /// Programın şişesini kenar çubuğunda seçer.
    let show: (String) -> Void

    @State private var search = ""

    private struct Entry: Identifiable {
        let bottle: Bottle
        let program: ListedProgram
        var id: String { bottle.name + "\n" + program.id }
    }

    private var entries: [Entry] {
        store.bottles.flatMap { bottle in
            store.cellar.listedPrograms(of: bottle).map { Entry(bottle: bottle, program: $0) }
        }
        .filter { search.isEmpty || $0.program.name.localizedCaseInsensitiveContains(search) }
        .sorted { $0.program.name.localizedStandardCompare($1.program.name) == .orderedAscending }
    }

    var body: some View {
        let entries = entries
        ScrollView {
            if entries.isEmpty {
                Text(search.isEmpty ? "Şişelerin listesine eklediğin programlar burada toplanır." : "Aramaya uyan program yok.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), spacing: 18)], spacing: 22) {
                    ForEach(entries) { entry in
                        LibraryTile(program: entry.program, bottle: entry.bottle,
                                    isRunning: store.running.contains { $0.bottle == entry.bottle.name && $0.program == entry.program.url }) {
                            store.run(entry.program.url, arguments: entry.program.arguments, in: entry.bottle)
                        } show: {
                            show(entry.bottle.name)
                        }
                    }
                }
                .padding(20)
            }
        }
        .searchable(text: $search, placement: .toolbar, prompt: Text("Program ara"))
        .navigationTitle("Kitaplık")
    }
}

private struct LibraryTile: View {
    let program: ListedProgram
    let bottle: Bottle
    let isRunning: Bool
    let run: () -> Void
    let show: () -> Void

    @State private var hovers = false

    var body: some View {
        VStack(spacing: 8) {
            ProgramArtwork(program: program, glass: .of(bottle.name), size: 72)
                .overlay(alignment: .bottomTrailing) {
                    if isRunning {
                        Circle().fill(Theme.amberBottom).frame(width: 12, height: 12)
                            .overlay { Circle().strokeBorder(.background, lineWidth: 2) }
                            .accessibilityLabel("Açık")
                    }
                }
            VStack(spacing: 1) {
                Text(program.name).font(.callout.weight(.medium)).lineLimit(2).multilineTextAlignment(.center)
                Text(bottle.displayName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(.quaternary.opacity(hovers ? 1 : 0), in: .rect(cornerRadius: 12))
        .contentShape(.rect(cornerRadius: 12))
        .onHover { hovers = $0 }
        .onTapGesture(count: 2, perform: run)
        .help("Çift tıklayınca açılır")
        .contextMenu {
            Button("Çalıştır", action: run)
            Button("Şişeyi Göster", action: show)
            Button("Finder'da Göster") { NSWorkspace.shared.activateFileViewerSelecting([program.url]) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text("Çalıştır"), run)
    }
}
