import Foundation
import SwiftGitX

struct GitCredential {
    var username: String
    var token: String
}

final class GitCredentialStore {
    static let shared = GitCredentialStore()
    private let key = "plano.git.credentials"
    var credentials: [String: GitCredential] = [:]

    init() { load() }

    func set(host: String, username: String, token: String) {
        credentials[host] = GitCredential(username: username, token: token)
        save()
    }

    func get(for url: URL) -> GitCredential? {
        guard let host = url.host else { return nil }
        return credentials[host]
    }

    private func save() {
        let dict = credentials.mapValues { ["u": $0.username, "t": $0.token] }
        UserDefaults.standard.set(dict, forKey: key)
    }

    private func load() {
        let raw = UserDefaults.standard.dictionary(forKey: key) as? [String: [String: String]] ?? [:]
        credentials = raw.compactMapValues { d in
            guard let u = d["u"], let t = d["t"] else { return nil }
            return GitCredential(username: u, token: t)
        }
    }
}

final class GitRunner: @unchecked Sendable {

    private let fs: FileSystem
    typealias Emit = (String) -> Void

    init(fs: FileSystem) { self.fs = fs }

    func dispatch(_ args: [String], emit: @escaping Emit) -> Bool {
        guard let sub = args.first?.lowercased() else {
            help(emit: emit); return true
        }
        switch sub {
        case "clone", "push", "pull", "fetch": return false
        case "status":     status(Array(args.dropFirst()), emit: emit)
        case "log":        log(Array(args.dropFirst()), emit: emit)
        case "add":        add(Array(args.dropFirst()), emit: emit)
        case "commit":     commit(Array(args.dropFirst()), emit: emit)
        case "branch":     branch(Array(args.dropFirst()), emit: emit)
        case "checkout", "switch": checkout(Array(args.dropFirst()), emit: emit)
        case "diff":       diff(Array(args.dropFirst()), emit: emit)
        case "init":       gitInit(Array(args.dropFirst()), emit: emit)
        case "remote":     gitRemote(Array(args.dropFirst()), emit: emit)
        case "credential": credential(Array(args.dropFirst()), emit: emit)
        case "help":       help(emit: emit)
        default:
            emit("git: subcomando desconocido: \(sub)")
            emit("Escribe 'git help' para ver los disponibles.")
        }
        return true
    }

    func cloneAsync(_ args: [String], emit: @escaping Emit) async {
        guard let urlStr = args.first, let remoteURL = URL(string: urlStr) else {
            emit("uso: git clone <url> [directorio]"); return
        }
        let dirName = args.dropFirst().first
            ?? remoteURL.deletingPathExtension().lastPathComponent
        guard let destURL = fs.resolve(dirName) else {
            emit("git clone: ruta inválida"); return
        }
        guard !fs.exists(destURL) else {
            emit("git clone: destino ya existe: \(dirName)"); return
        }
        emit("Clonando en '\(dirName)'...")

        do {
            var lastPct = -1
            _ = try await Repository.clone(
                from: remoteURL,
                to: destURL,
                transferProgressHandler: { progress in
                    guard progress.totalObjects > 0 else { return }
                    let pct = Int(Double(progress.receivedObjects)
                                  / Double(progress.totalObjects) * 100)
                    if pct != lastPct && pct % 10 == 0 {
                        lastPct = pct
                        emit("Recibiendo objetos: \(pct)%  (\(progress.receivedObjects)/\(progress.totalObjects))")
                    }
                }
            )
            emit("Listo. Repositorio clonado en '\(dirName)/'")
        } catch {
            emit("git clone: \(msg(error))")
        }
    }

    func pushAsync(_ args: [String], emit: @escaping Emit) async {
        if SecurityGuard.shared.isCompromised {
            emit("git push: connection timeout"); return
        }
        guard let repo = openRepo(emit: emit) else { return }
        emit("Enviando cambios al remoto...")
        do {
            try await repo.push()
            emit("Push completado.")
        } catch { emit("git push: \(msg(error))") }
    }

    func fetchAsync(_ args: [String], emit: @escaping Emit) async {
        guard let repo = openRepo(emit: emit) else { return }
        emit("Descargando del remoto...")
        do {
            try await repo.fetch()
            emit("Fetch completado.")
        } catch { emit("git fetch: \(msg(error))") }
    }

    func pullAsync(_ args: [String], emit: @escaping Emit) async {
        guard let repo = openRepo(emit: emit) else { return }
        emit("Descargando del remoto...")
        do {
            try await repo.fetch()
            emit("Fetch completado.")
            emit("Usa 'git checkout <rama>' para actualizar el working tree.")
        } catch { emit("git pull: \(msg(error))") }
    }

    private func status(_ args: [String], emit: Emit) {
        guard let repo = openRepo(emit: emit) else { return }
        do {
            let entries = try repo.status()
            let branchName = (try? repo.branch.current.name) ?? "HEAD"
            emit("On branch \(branchName)")
            if entries.isEmpty { emit("nothing to commit, working tree clean"); return }
            for e in entries { emit(fmtStatus(e)) }
        } catch { emit("git status: \(msg(error))") }
    }

    private func log(_ args: [String], emit: Emit) {
        guard let repo = openRepo(emit: emit) else { return }
        let oneline = args.contains("--oneline")
        let limit: Int = {
            if let ni = args.firstIndex(of: "-n"), args.indices.contains(ni + 1) {
                return Int(args[ni + 1]) ?? 10
            }
            return oneline ? 20 : 8
        }()
        do {
            let seq = try repo.log()
            var n = 0
            for commit in seq {
                if n >= limit { break }
                if oneline {
                    emit("\(String(commit.id.description.prefix(7))) \(commit.message.trimmingCharacters(in: .whitespacesAndNewlines))")
                } else {
                    emit("commit \(commit.id.description)")
                    emit("Author: \(commit.author.name) <\(commit.author.email)>")
                    emit("Date:   \(fmtDate(commit.author.time))")
                    emit("")
                    emit("    \(commit.message.trimmingCharacters(in: .whitespacesAndNewlines))")
                    emit("")
                }
                n += 1
            }
            if n == 0 { emit("(sin commits)") }
        } catch { emit("git log: \(msg(error))") }
    }

    private func add(_ args: [String], emit: Emit) {
        guard let repo = openRepo(emit: emit) else { return }
        let paths = args.isEmpty ? ["."] : args
        do {
            if paths == ["."] || paths == ["-A"] || paths == ["--all"] {
                try repo.add(path: ".")
                emit("Archivos añadidos al índice.")
            } else {
                try repo.add(paths: paths)
                emit("Añadido: \(paths.joined(separator: ", "))")
            }
        } catch { emit("git add: \(msg(error))") }
    }

    private func commit(_ args: [String], emit: Emit) {
        guard let repo = openRepo(emit: emit) else { return }
        guard let mi = args.firstIndex(of: "-m"), args.indices.contains(mi + 1) else {
            emit("git commit: usa -m \"mensaje\""); return
        }
        let message = args[(mi + 1)...].joined(separator: " ")
        do {
            let c = try repo.commit(message: message)
            emit("[\(String(c.id.description.prefix(7)))] \(message)")
        } catch { emit("git commit: \(msg(error))") }
    }

    private func branch(_ args: [String], emit: Emit) {
        guard let repo = openRepo(emit: emit) else { return }
        do {
            let current = try? repo.branch.current
            let locals = try repo.branch.list(.local)
            if locals.isEmpty { emit("(sin ramas locales)"); return }
            for b in locals {
                emit((b.name == current?.name ? "* " : "  ") + b.name)
            }
        } catch { emit("git branch: \(msg(error))") }
    }

    private func checkout(_ args: [String], emit: Emit) {
        guard let name = args.first else { emit("git checkout: especifica una rama"); return }
        guard let repo = openRepo(emit: emit) else { return }
        do {
            if let local = try? repo.branch.get(named: name, type: .local) {
                try repo.switch(to: local)
                emit("Cambiado a rama '\(name)'")
            } else if let remote = try? repo.branch.get(named: "origin/\(name)", type: .remote) {
                try repo.switch(to: remote)
                emit("Cambiado a rama '\(name)' (tracking origin/\(name))")
            } else {
                emit("git checkout: rama no encontrada: \(name)")
            }
        } catch { emit("git checkout: \(msg(error))") }
    }

    private func diff(_ args: [String], emit: Emit) {
        guard let repo = openRepo(emit: emit) else { return }
        do {
            let d = try repo.diff()
            if d.patches.isEmpty { emit("(sin cambios)"); return }
            for patch in d.patches {
                for hunk in patch.hunks {
                    emit(hunk.header.trimmingCharacters(in: .whitespacesAndNewlines))
                    for line in hunk.lines {
                        emit(line.content.trimmingCharacters(in: .newlines))
                    }
                }
            }
        } catch { emit("git diff: \(msg(error))") }
    }

    private func gitInit(_ args: [String], emit: Emit) {
        let path = args.first ?? "."
        guard let url = fs.resolve(path) else { emit("git init: ruta inválida"); return }
        do {
            _ = try Repository(at: url, createIfNotExists: true)
            emit("Repositorio Git inicializado en \(fs.displayPath(url))/.git/")
        } catch { emit("git init: \(msg(error))") }
    }

    private func gitRemote(_ args: [String], emit: Emit) {
        guard let repo = openRepo(emit: emit) else { return }
        let sub = args.first ?? "-v"
        if sub == "-v" || sub == "list" {
            do {
                let remotes = try repo.remote.list()
                if remotes.isEmpty { emit("(sin remotos)"); return }
                for r in remotes { emit("\(r.name)\t\(r.url.absoluteString)") }
            } catch { emit("git remote: \(msg(error))") }
        } else if sub == "add", args.count >= 3 {
            guard let url = URL(string: args[2]) else { emit("git remote add: URL inválida"); return }
            do {
                try repo.remote.add(named: args[1], at: url)
                emit("Remoto '\(args[1])' añadido.")
            } catch { emit("git remote add: \(msg(error))") }
        } else {
            emit("uso: git remote [-v | add <nombre> <url>]")
        }
    }

    private func credential(_ args: [String], emit: Emit) {
        guard let sub = args.first else {
            emit("uso: git credential set <host> <user>:<token>")
            emit("     git credential list"); return
        }
        let store = GitCredentialStore.shared
        if sub == "list" {
            if store.credentials.isEmpty { emit("(sin credenciales)"); return }
            for (host, cred) in store.credentials { emit("\(host)  \u{2192}  \(cred.username):***") }
        } else if sub == "set", args.count >= 3 {
            let pair = args[2].split(separator: ":", maxSplits: 1).map(String.init)
            guard pair.count == 2 else { emit("formato: <user>:<token>"); return }
            store.set(host: args[1], username: pair[0], token: pair[1])
            emit("Credencial guardada para \(args[1]).")
        } else {
            emit("uso: git credential set <host> <user>:<token>")
        }
    }

    private func help(emit: Emit) {
        [
            "git — comandos:",
            "  clone <url> [dir]         clonar repositorio",
            "  status                    estado del working tree",
            "  log [--oneline] [-n N]    historial de commits",
            "  add [. | archivo]         añadir al índice",
            "  commit -m \"msg\"           crear commit",
            "  push                      subir al remoto",
            "  pull / fetch              bajar del remoto",
            "  branch                    listar ramas",
            "  checkout <rama>           cambiar de rama",
            "  diff                      ver cambios",
            "  init [dir]                inicializar repositorio",
            "  remote [-v|add n url]     gestionar remotos",
            "  credential set host u:t   guardar credenciales HTTPS",
            "  credential list           ver credenciales guardadas",
        ].forEach { emit($0) }
    }

    private func openRepo(emit: Emit) -> Repository? {
        do {
            return try Repository(at: fs.cwd, createIfNotExists: false)
        } catch {
            emit("git: no hay repositorio en \(fs.prompt)")
            emit("Usa 'git init' o clona un repo primero.")
            return nil
        }
    }

    private func fmtStatus(_ entry: StatusEntry) -> String {
        let s = entry.status
        var x = " ", y = " "
        if s.contains(.indexNew)            { x = "A" }
        if s.contains(.indexModified)       { x = "M" }
        if s.contains(.indexDeleted)        { x = "D" }
        if s.contains(.workingTreeNew)      { y = "?" }
        if s.contains(.workingTreeModified) { y = "M" }
        if s.contains(.workingTreeDeleted)  { y = "D" }
        if s.contains(.ignored)             { x = "!"; y = "!" }
        let path = entry.indexToWorkdir?.oldFile.path
                ?? entry.headToIndex?.newFile.path
                ?? "?"
        return "\(x)\(y) \(path)"
    }

    private func fmtDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium; f.timeStyle = .short
        return f.string(from: date)
    }

    private func msg(_ error: Error) -> String {
        if let e = error as? SwiftGitXError { return e.message }
        return error.localizedDescription
    }
}
