import Foundation

final class BatchInterpreter {

    private let shell: Shell
    private var echoOn = true
    private var output: [String] = []

    init(shell: Shell) { self.shell = shell }

    func execute(script: String, name: String) -> [String] {
        output = []
        let rawLines = script.components(separatedBy: "\n")

        var labels: [String: Int] = [:]
        for (i, l) in rawLines.enumerated() {
            let t = l.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix(":") && !t.hasPrefix("::") {
                let labelName = String(t.dropFirst()).trimmingCharacters(in: .whitespaces).lowercased()
                labels[labelName] = i
            }
        }

        var ip = 0
        var steps = 0

        while ip < rawLines.count {
            steps += 1
            if steps > 10_000 {
                output.append("[bat] detenido: demasiados pasos")
                break
            }

            var line = rawLines[ip].trimmingCharacters(in: .whitespaces)
            ip += 1
            if line.isEmpty { continue }

            var silent = false
            if line.hasPrefix("@") {
                silent = true
                line.removeFirst()
                line = line.trimmingCharacters(in: .whitespaces)
            }

            let lower = line.lowercased()
            if lower.hasPrefix("rem ") || lower == "rem" || line.hasPrefix("::") { continue }
            if line.hasPrefix(":") { continue }

            if echoOn && !silent { output.append(shell.fs.prompt + ">" + line) }

            if lower == "echo off" { echoOn = false; continue }
            if lower == "echo on"  { echoOn = true;  continue }

            if lower.hasPrefix("echo") {
                let rest = String(line.dropFirst(4))
                if rest == "." || rest.isEmpty { output.append(""); continue }
                output.append(shell.expand(rest.trimmingCharacters(in: .whitespaces)))
                continue
            }

            if lower.hasPrefix("set ") { _ = shell.run(line); continue }
            if lower == "cls" || lower == "clear" { output.append("\u{0C}"); continue }
            if lower == "pause" {
                output.append("Presiona una tecla para continuar . . . (ignorado en Plano)")
                continue
            }

            if lower.hasPrefix("goto ") {
                let target = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces).lowercased()
                if target == ":eof" || target == "eof" { break }
                if let dest = labels[target] { ip = dest + 1 }
                else { output.append("[bat] etiqueta no encontrada: \(target)") }
                continue
            }

            if lower.hasPrefix("call ") {
                let arg = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                output.append(contentsOf: shell.run("run \(arg)"))
                continue
            }

            if lower.hasPrefix("if ") { handleIf(String(line.dropFirst(3))); continue }

            output.append(contentsOf: shell.run(shell.expand(line)))
        }

        return output
    }

    private func handleIf(_ expr: String) {
        var e = expr.trimmingCharacters(in: .whitespaces)
        var negate = false
        if e.lowercased().hasPrefix("not ") { negate = true; e = String(e.dropFirst(4)) }

        if e.lowercased().hasPrefix("exist ") {
            let rest = String(e.dropFirst(6))
            let parts = splitCondAndCommand(rest)
            let path = parts.0.trimmingCharacters(in: .whitespaces)
            let exists = (shell.fs.resolve(path).map { shell.fs.exists($0) }) ?? false
            if exists != negate { runInline(parts.1) }
            return
        }

        if let range = e.range(of: "==") {
            let left = shell.expand(String(e[..<range.lowerBound]))
                .trimmingCharacters(in: CharacterSet(charactersIn: " \""))
            let after = String(e[range.upperBound...])
            let parts = splitCondAndCommand(after)
            let right = shell.expand(parts.0)
                .trimmingCharacters(in: CharacterSet(charactersIn: " \""))
            if (left == right) != negate { runInline(parts.1) }
            return
        }

        output.append("[bat] if no soportado: \(expr)")
    }

    private func splitCondAndCommand(_ s: String) -> (String, String) {
        let trimmed = s.trimmingCharacters(in: .whitespaces)
        if let sp = trimmed.firstIndex(of: " ") {
            return (String(trimmed[..<sp]), String(trimmed[trimmed.index(after: sp)...]))
        }
        return (trimmed, "")
    }

    private func runInline(_ command: String) {
        let c = command.trimmingCharacters(in: .whitespaces)
        guard !c.isEmpty else { return }
        if c.lowercased().hasPrefix("echo") {
            let rest = String(c.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            output.append(shell.expand(rest))
        } else {
            output.append(contentsOf: shell.run(shell.expand(c)))
        }
    }
}
