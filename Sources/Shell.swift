import Foundation

final class Shell {

    let fs = FileSystem()
    var env: [String: String] = ["OS": "Plano-iOS", "USER": "mobile", "SHELL": "plano"]
    var python: PythonRunner = RealPythonRunner()
    lazy var git = GitRunner(fs: fs)

    func run(_ rawLine: String) -> [String] {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        guard !line.isEmpty else { return [] }

        let (cmd, args) = parse(line)
        switch cmd.lowercased() {
        case "git":
            var out: [String] = []
            let sync = git.dispatch(args) { out.append($0) }
            if sync { return out }
            return ["__GIT_ASYNC__:\(line)"]
        case "help":           return helpText()
        case "pwd":            return [fs.prompt]
        case "ls", "dir":      return list(args)
        case "cd":             return changeDir(args)
        case "cat", "type":    return cat(args)
        case "echo":           return [expand(args.joined(separator: " "))]
        case "mkdir", "md":    return mkdir(args)
        case "rm", "del":      return remove(args)
        case "touch":          return touch(args)
        case "cp", "copy":     return copy(args)
        case "mv", "move", "ren": return move(args)
        case "clear", "cls":   return ["\u{0C}"]
        case "set":            return setVar(args)
        case "env":            return env.map { "\($0.key)=\($0.value)" }.sorted()
        case "whoami":         return [env["USER"] ?? "mobile"]
        case "date":           return [DateFormatter.localizedString(from: Date(), dateStyle: .full, timeStyle: .medium)]
        case "run", "exec", "start", "python", "py", "python3":
            if SecurityGuard.shared.isCompromised && cmd.lowercased().hasPrefix("py") {
                return ["python: runtime unavailable"]
            }
            return runFile(args, forcePython: cmd.lowercased().hasPrefix("py"))
        default:
            return ["plano: \(cmd): command not found  (type 'help')"]
        }
    }

    private func parse(_ line: String) -> (String, [String]) {
        var tokens: [String] = []
        var cur = ""
        var inQuotes = false
        for ch in line {
            if ch == "\"" { inQuotes.toggle(); continue }
            if ch == " " && !inQuotes {
                if !cur.isEmpty { tokens.append(cur); cur = "" }
            } else {
                cur.append(ch)
            }
        }
        if !cur.isEmpty { tokens.append(cur) }
        guard let first = tokens.first else { return ("", []) }
        return (first, Array(tokens.dropFirst()))
    }

    func expand(_ s: String) -> String {
        var out = s
        for (k, v) in env {
            out = out.replacingOccurrences(of: "%\(k)%", with: v)
            out = out.replacingOccurrences(of: "$\(k)", with: v)
        }
        return out
    }

    private func list(_ args: [String]) -> [String] {
        let target = args.first.flatMap { fs.resolve($0) } ?? fs.cwd
        guard fs.exists(target) else { return ["ls: no existe: \(args.first ?? "")"] }
        guard let items = try? fs.list(target) else { return [] }
        if items.isEmpty { return ["(vacío)"] }
        return items.map { fs.isDir($0) ? "\($0.lastPathComponent)/" : $0.lastPathComponent }
    }

    private func changeDir(_ args: [String]) -> [String] {
        guard let p = args.first else { _ = fs.changeDir(fs.root); return [] }
        guard let url = fs.resolve(p) else { return ["cd: ruta inválida"] }
        return fs.changeDir(url) ? [] : ["cd: no existe: \(p)"]
    }

    private func cat(_ args: [String]) -> [String] {
        guard let p = args.first, let url = fs.resolve(p) else { return ["cat: falta archivo"] }
        guard fs.exists(url), !fs.isDir(url) else { return ["cat: no es un archivo: \(p)"] }
        guard let txt = try? fs.read(url) else { return ["cat: no se pudo leer"] }
        return txt.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    private func mkdir(_ args: [String]) -> [String] {
        guard let p = args.first, let url = fs.resolve(p) else { return ["mkdir: falta nombre"] }
        do { try fs.makeDir(url); return [] } catch { return ["mkdir: \(error.localizedDescription)"] }
    }

    private func remove(_ args: [String]) -> [String] {
        guard let p = args.first, let url = fs.resolve(p) else { return ["rm: falta archivo"] }
        guard fs.exists(url) else { return ["rm: no existe: \(p)"] }
        do { try fs.remove(url); return [] } catch { return ["rm: \(error.localizedDescription)"] }
    }

    private func touch(_ args: [String]) -> [String] {
        guard let p = args.first, let url = fs.resolve(p) else { return ["touch: falta archivo"] }
        if !fs.exists(url) { try? fs.write("", to: url) }
        return []
    }

    private func copy(_ args: [String]) -> [String] {
        guard args.count >= 2, let s = fs.resolve(args[0]), let d = fs.resolve(args[1]) else {
            return ["cp: uso: cp origen destino"]
        }
        guard let txt = try? fs.read(s) else { return ["cp: no se pudo leer origen"] }
        do { try fs.write(txt, to: d); return [] } catch { return ["cp: \(error.localizedDescription)"] }
    }

    private func move(_ args: [String]) -> [String] {
        guard args.count >= 2, let s = fs.resolve(args[0]), let d = fs.resolve(args[1]) else {
            return ["mv: uso: mv origen destino"]
        }
        do { try FileManager.default.moveItem(at: s, to: d); return [] }
        catch { return ["mv: \(error.localizedDescription)"] }
    }

    private func setVar(_ args: [String]) -> [String] {
        let joined = args.joined(separator: " ")
        guard let eq = joined.firstIndex(of: "=") else {
            if joined.isEmpty { return env.map { "\($0.key)=\($0.value)" }.sorted() }
            return ["set: uso: set VAR=valor"]
        }
        let key = String(joined[..<eq]).trimmingCharacters(in: .whitespaces)
        let val = String(joined[joined.index(after: eq)...])
        env[key] = expand(val)
        return []
    }

    private func runFile(_ args: [String], forcePython: Bool) -> [String] {
        guard let p = args.first, let url = fs.resolve(p) else { return ["run: falta archivo"] }
        guard fs.exists(url), !fs.isDir(url) else { return ["run: no existe: \(p)"] }
        guard let code = try? fs.read(url) else { return ["run: no se pudo leer"] }
        let ext = url.pathExtension.lowercased()

        if forcePython || ext == "py" {
            var out: [String] = []
            python.run(code: code, file: url.lastPathComponent) { out.append($0) }
            return out
        }
        if ext == "bat" || ext == "cmd" {
            return BatchInterpreter(shell: self).execute(script: code, name: url.lastPathComponent)
        }
        if ext == "sh" {
            return code.split(separator: "\n", omittingEmptySubsequences: false).flatMap { run(String($0)) }
        }
        return ["run: extensión no soportada: .\(ext)  (.bat .py .sh)"]
    }

    private func helpText() -> [String] {
        [
            "Plano shell",
            "  ls / dir [ruta]       listar",
            "  cd <ruta>             cambiar carpeta",
            "  pwd                   ruta actual",
            "  cat / type <arch>     ver contenido",
            "  echo <texto>          imprimir",
            "  mkdir <dir>           crear carpeta",
            "  rm / del <arch>       borrar",
            "  cp / mv               copiar / mover",
            "  touch <arch>          crear archivo vacío",
            "  set VAR=valor         variable de entorno",
            "  run <arch>            ejecutar .bat .py .sh",
            "  git help              comandos git",
            "  clear / cls           limpiar pantalla",
        ]
    }
}
