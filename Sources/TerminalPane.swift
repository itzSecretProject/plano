import SwiftUI

struct TerminalPane: View {
    @EnvironmentObject var ws: Workspace
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "terminal")
                Text("TERMINAL").font(.system(.caption2, design: .monospaced)).bold()
                Spacer()
                Button { ws.clearTerminal() } label: {
                    Image(systemName: "trash")
                }
            }
            .foregroundColor(.gray)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Color(white: 0.12))

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        ForEach(ws.lines) { line in
                            Text(line.text.isEmpty ? " " : line.text)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundColor(line.color)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(line.id)
                        }
                        Color.clear.frame(height: 1).id("BOTTOM")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                }
                .background(Color.black)
                .onChange(of: ws.lines.count) { _ in
                    withAnimation { proxy.scrollTo("BOTTOM", anchor: .bottom) }
                }
            }

            // línea de entrada
            HStack(spacing: 6) {
                Text("$").foregroundColor(.green)
                TextField("comando…", text: $ws.commandInput)
                    .focused($inputFocused)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.go)
                    .onSubmit {
                        ws.submitCommand()
                        inputFocused = true
                    }
                Button { ws.submitCommand(); inputFocused = true } label: {
                    Image(systemName: "return").foregroundColor(.green)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Color(white: 0.10))
        }
    }
}
