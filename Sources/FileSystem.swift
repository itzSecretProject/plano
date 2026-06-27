import Foundation

final class FileSystem {

    let root: URL
    private(set) var cwd: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = docs.appendingPathComponent("home", isDirectory: true)
        cwd = root
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        seedIfNeeded()
    }

    func displayPath(_ url: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        let p = url.standardizedFileURL.path
        if p == rootPath { return "/" }
        if p.hasPrefix(rootPath) { return String(p.dropFirst(rootPath.count)) }
        return p
    }

    var prompt: String { displayPath(cwd) }

    func resolve(_ path: String) -> URL? {
        var base: URL = path.hasPrefix("/") ? root : cwd
        let cleaned = path.hasPrefix("/") ? String(path.dropFirst()) : path
        var url = base
        for part in cleaned.split(separator: "/", omittingEmptySubsequences: true) {
            switch part {
            case ".":  continue
            case "..": if url.standardizedFileURL.path != root.standardizedFileURL.path { url.deleteLastPathComponent() }
            default:   url.appendPathComponent(String(part))
            }
        }
        url.standardize()
        guard url.path == root.path || url.path.hasPrefix(root.path + "/") || url.path.hasPrefix(root.path) else {
            return nil
        }
        return url
    }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    func isDir(_ url: URL) -> Bool {
        var d: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &d)
        return d.boolValue
    }

    func list(_ url: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: url,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles])
            .sorted { $0.lastPathComponent.lowercased() < $1.lastPathComponent.lowercased() }
    }

    func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.data(using: .utf8)?.write(to: url)
    }

    func makeDir(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func remove(_ url: URL) throws { try FileManager.default.removeItem(at: url) }

    func changeDir(_ url: URL) -> Bool {
        guard exists(url), isDir(url) else { return false }
        cwd = url
        return true
    }

    private func seedIfNeeded() {
        let flag = root.appendingPathComponent(".seeded")
        guard !FileManager.default.fileExists(atPath: flag.path) else { return }

        let bat = """
        @echo off
        rem -- Tu primer script .bat en iOS --
        echo Hola desde Plano!
        set NOMBRE=Adam
        echo Bienvenido, %NOMBRE%
        echo Fecha de hoy:
        date
        """
        let py = """
        print("Hola desde Python en iOS!")
        for i in range(3):
            print("linea", i)
        """
        let readme = """
        Bienvenido a Plano.

        Comandos basicos: help
        Ejecutar archivo: run hola.bat
        Git:              git clone <url>
        """
        try? write(bat, to: root.appendingPathComponent("hola.bat"))
        try? write(py, to: root.appendingPathComponent("script.py"))
        try? write(readme, to: root.appendingPathComponent("README.txt"))
        FileManager.default.createFile(atPath: flag.path, contents: nil)
    }
}
