import SwiftUI

struct FileBrowser: View {
    @EnvironmentObject var ws: Workspace
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section(header: Text("Ruta: \(ws.shell.fs.prompt)")) {
                    if ws.shell.fs.cwd.path != ws.shell.fs.root.path {
                        Button {
                            _ = ws.shell.fs.changeDir(ws.shell.fs.cwd.deletingLastPathComponent())
                            ws.refreshFiles()
                        } label: {
                            Label("..", systemImage: "arrow.up.left")
                        }
                    }
                    ForEach(ws.files, id: \.self) { url in
                        Button {
                            if ws.shell.fs.isDir(url) {
                                _ = ws.shell.fs.changeDir(url)
                                ws.refreshFiles()
                            } else {
                                ws.open(url)
                                dismiss()
                            }
                        } label: {
                            Label(url.lastPathComponent,
                                  systemImage: ws.shell.fs.isDir(url) ? "folder.fill" : iconFor(url))
                        }
                    }
                    .onDelete { idx in
                        for i in idx { try? ws.shell.fs.remove(ws.files[i]) }
                        ws.refreshFiles()
                    }
                }
            }
            .navigationTitle("Archivos")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }

    private func iconFor(_ url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "bat", "cmd": return "gearshape"
        case "py":         return "chevron.left.forwardslash.chevron.right"
        case "txt", "md":  return "doc.text"
        default:           return "doc"
        }
    }
}
