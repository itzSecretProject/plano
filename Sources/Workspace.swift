import SwiftUI

@MainActor
final class Workspace: ObservableObject {

    let shell = Shell()

    @Published var lines: [TermLine] = []
    @Published var commandInput: String = ""
    @Published var isRunning: Bool = false

    @Published var openFileURL: URL?
    @Published var editorText: String = ""
    @Published var isDirty: Bool = false

    @Published var files: [URL] = []

    init() {
        printBanner()
        refreshFiles()
        if let r = shell.fs.resolve("hola.bat") { open(r) }
    }

    func printBanner() {
        append(.system, "Plano v1.0  shell + .bat + Python + Git")
        append(.system, "Escribe 'help' o 'git help'. Edita arriba, ejecuta con \u{25B6}.")
        prompt()
    }

    private func prompt() {
        append(.prompt, shell.fs.prompt + " $ ")
    }

    func submitCommand() {
        let cmd = commandInput.trimmingCharacters(in: .whitespaces)
        commandInput = ""
        guard !cmd.isEmpty else { prompt(); return }
        append(.input, cmd)

        let out = shell.run(cmd)

        if out.first?.hasPrefix("__GIT_ASYNC__:") == true {
            let fullCmd = String(out[0].dropFirst("__GIT_ASYNC__:".count))
            let parts = fullCmd.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            runGitAsync(sub: parts[1].lowercased(), args: Array(parts.dropFirst(2)))
            return
        }

        emit(out)
        refreshFiles()
        prompt()
    }

    private func runGitAsync(sub: String, args: [String]) {
        isRunning = true
        append(.system, "git \(sub) \u{25B6}")
        Task {
            let runner = shell.git
            let emitLine: GitRunner.Emit = { [weak self] line in
                Task { @MainActor [weak self] in self?.append(.output, line) }
            }
            switch sub {
            case "clone":  await runner.cloneAsync(args, emit: emitLine)
            case "push":   await runner.pushAsync(args, emit: emitLine)
            case "pull":   await runner.pullAsync(args, emit: emitLine)
            case "fetch":  await runner.fetchAsync(args, emit: emitLine)
            default:       append(.output, "git: comando no reconocido: \(sub)")
            }
            isRunning = false
            refreshFiles()
            prompt()
        }
    }

    private func emit(_ out: [String]) {
        for l in out {
            if l == "\u{0C}" { lines.removeAll(); continue }
            append(.output, l)
        }
    }

    private func append(_ kind: TermLine.Kind, _ text: String) {
        lines.append(TermLine(kind: kind, text: text))
        if lines.count > 4000 { lines.removeFirst(lines.count - 4000) }
    }

    func clearTerminal() { lines.removeAll(); printBanner() }

    func refreshFiles() {
        files = (try? shell.fs.list(shell.fs.cwd)) ?? []
    }

    func open(_ url: URL) {
        guard !shell.fs.isDir(url) else {
            _ = shell.fs.changeDir(url); refreshFiles(); return
        }
        openFileURL = url
        editorText = (try? shell.fs.read(url)) ?? ""
        isDirty = false
    }

    func save() {
        guard let url = openFileURL else { return }
        try? shell.fs.write(editorText, to: url)
        isDirty = false
        refreshFiles()
    }

    func newFile(named name: String) {
        guard let url = shell.fs.resolve(name) else { return }
        let template: String
        switch url.pathExtension.lowercased() {
        case "bat", "cmd": template = "@echo off\necho Hola\n"
        case "py":         template = "print(\"Hola\")\n"
        default:           template = ""
        }
        try? shell.fs.write(template, to: url)
        refreshFiles()
        open(url)
    }

    func runCurrentFile() {
        guard let url = openFileURL else {
            append(.system, "No hay archivo abierto para ejecutar.")
            return
        }
        save()
        let name = url.lastPathComponent
        append(.input, "\u{25B6} run \(name)")
        let out = shell.run("run \(name)")
        emit(out)
        prompt()
        refreshFiles()
    }
}

struct TermLine: Identifiable {
    enum Kind { case system, prompt, input, output }
    let id = UUID()
    let kind: Kind
    let text: String

    var color: Color {
        switch kind {
        case .system: return .cyan
        case .prompt: return .green
        case .input:  return .white
        case .output: return Color(white: 0.82)
        }
    }
}
