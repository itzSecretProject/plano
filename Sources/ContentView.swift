import SwiftUI

struct ContentView: View {
    @EnvironmentObject var ws: Workspace
    @State private var splitFraction: CGFloat = 0.5
    @State private var showFiles = false
    @State private var showNewFile = false
    @State private var newName = ""

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                topBar
                EditorPane()
                    .frame(height: max(120, geo.size.height * splitFraction))
                divider(totalHeight: geo.size.height)
                TerminalPane()
                    .frame(maxHeight: .infinity)
            }
            .background(Color.black)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .sheet(isPresented: $showFiles) { FileBrowser() }
        .alert("Nuevo archivo", isPresented: $showNewFile) {
            TextField("nombre.bat / script.py", text: $newName)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Crear") {
                if !newName.isEmpty { ws.newFile(named: newName); newName = "" }
            }
            Button("Cancelar", role: .cancel) { newName = "" }
        } message: {
            Text("Se creará en la carpeta actual.")
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button { showFiles = true } label: {
                Image(systemName: "folder")
            }
            Button { showNewFile = true } label: {
                Image(systemName: "doc.badge.plus")
            }

            Spacer()

            Text(ws.openFileURL?.lastPathComponent ?? "sin archivo")
                .font(.system(.footnote, design: .monospaced))
                .foregroundColor(.gray)
                .lineLimit(1)
            if ws.isDirty {
                Circle().fill(Color.orange).frame(width: 7, height: 7)
            }
            if ws.isRunning {
                ProgressView().progressViewStyle(.circular).scaleEffect(0.7).tint(.cyan)
            }

            Spacer()

            Button { ws.save() } label: { Image(systemName: "square.and.arrow.down") }
                .disabled(ws.openFileURL == nil)
            Button { ws.runCurrentFile() } label: {
                Image(systemName: "play.fill").foregroundColor(.green)
            }
            .disabled(ws.openFileURL == nil)
        }
        .font(.system(size: 18))
        .foregroundColor(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(white: 0.10))
    }

    private func divider(totalHeight: CGFloat) -> some View {
        ZStack {
            Color(white: 0.18).frame(height: 18)
            Capsule().fill(Color.gray).frame(width: 44, height: 5)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .onChanged { v in
                    let delta = v.translation.height / totalHeight
                    splitFraction = min(0.85, max(0.15, splitFraction + delta * 0.06))
                }
        )
    }
}
