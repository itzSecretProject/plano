import SwiftUI

struct EditorPane: View {
    @EnvironmentObject var ws: Workspace

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(white: 0.07)

            if ws.openFileURL == nil {
                VStack(spacing: 8) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 34))
                    Text("Abre o crea un archivo")
                        .font(.system(.callout, design: .monospaced))
                }
                .foregroundColor(.gray)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TextEditor(text: $ws.editorText)
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundColor(Color(white: 0.92))
                    .scrollContentBackground(.hidden)
                    .background(Color(white: 0.07))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onChange(of: ws.editorText) { _ in ws.isDirty = true }
                    .padding(.horizontal, 4)
            }
        }
    }
}
