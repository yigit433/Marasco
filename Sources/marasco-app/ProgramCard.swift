import MarascoCore
import SwiftUI

struct ProgramCard: View {
    let program: ListedProgram
    let location: String
    let isRunning: Bool
    let run: () -> Void
    let runWithLog: () -> Void
    let edit: () -> Void
    let package: () -> Void
    let remove: () -> Void

    @State private var hovers = false

    private var name: String { program.name }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                ProgramArtwork(program: program, glass: .cherry)
                Spacer()
                Menu("Diğer", systemImage: "ellipsis") { actions }
                    .labelStyle(.iconOnly)
                    .menuStyle(.button)
                    .buttonStyle(.borderless)
                    .menuIndicator(.hidden)
                    .tint(.secondary)
                    .fixedSize()
                    .accessibilityLabel("\(name) için diğer işlemler")
            }
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.headline).lineLimit(1).truncationMode(.middle)
                    if isRunning {
                        Label("Açık", systemImage: "circle.fill")
                            .font(.caption)
                            .imageScale(.small)
                            .foregroundStyle(Theme.amberText)
                    } else {
                        Text(location).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                }
                .help(location)
                Spacer(minLength: 0)
                Button(action: run) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Glass.cherry.accent, in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .help("Çalıştır")
                .accessibilityLabel("\(name) programını çalıştır")
            }
        }
        .padding(14)
        .card(highlighted: hovers)
        .contentShape(.rect(cornerRadius: 12))
        .onHover { hovers = $0 }
        .animation(.easeOut(duration: 0.12), value: hovers)
        .onTapGesture(count: 2, perform: run)
        .contextMenu { actions }
    }

    @ViewBuilder private var actions: some View {
        Button("Çalıştır", action: run)
        Button("Günlükle Çalıştır", action: runWithLog)
            .help("Wine'ın hatalarını kaydeder; sorun raporu bunları içerir")
        Button("Düzenle…", action: edit)
        Button("Mac Uygulaması Yap…", action: package)
        Divider()
        Button("Finder'da Göster") { NSWorkspace.shared.activateFileViewerSelecting([program.url]) }
        Button("Listeden Kaldır", action: remove)
    }
}
