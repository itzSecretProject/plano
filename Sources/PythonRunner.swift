import Foundation

protocol PythonRunner {
    var isAvailable: Bool { get }
    func run(code: String, file: String, emit: @escaping (String) -> Void)
}

final class RealPythonRunner: PythonRunner {
    var isAvailable: Bool { true }

    private static var initialized = false
    private static let lock = NSLock()

    init() { RealPythonRunner.boot() }

    private static func boot() {
        lock.lock(); defer { lock.unlock() }
        guard !initialized else { return }
        initialized = true

        if let res = Bundle.main.resourceURL {
            let stdlib = res.appendingPathComponent("python3.13").path
            setenv("PYTHONHOME", stdlib, 1)
            setenv("PYTHONPATH", stdlib, 1)
        }
        setenv("PYTHONDONTWRITEBYTECODE", "1", 1)

        Py_Initialize()

        PyRun_SimpleString("""
import sys, io

class _PlanoIO(io.TextIOBase):
    def __init__(self):
        self._buf = []
    def write(self, s):
        self._buf.append(s)
        return len(s)
    def flush(self):
        pass
    def drain(self):
        v = ''.join(self._buf)
        self._buf.clear()
        return v

sys._plano_out = _PlanoIO()
sys._plano_err = _PlanoIO()
""")
    }

    func run(code: String, file: String, emit: @escaping (String) -> Void) {
        PyRun_SimpleString("""
import sys
sys.stdout = sys._plano_out
sys.stderr = sys._plano_err
""")

        let mainMod = PyImport_AddModule("__main__")
        let globals = PyModule_GetDict(mainMod)

        let result = (code as NSString).utf8String.flatMap {
            PyRun_StringFlags($0, Int32(Py_file_input), globals, globals, nil)
        }

        if result == nil { PyErr_Print() } else { Py_DecRef(result) }

        PyRun_SimpleString("""
import sys
sys.stdout = sys.__stdout__ if sys.__stdout__ else sys._plano_out
sys.stderr = sys.__stderr__ if sys.__stderr__ else sys._plano_err
""")

        let outStr = drainCapture("sys._plano_out.drain()")
        let errStr = drainCapture("sys._plano_err.drain()")
        let combined = outStr + errStr

        if combined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            emit("(sin salida)")
        } else {
            combined.components(separatedBy: "\n").forEach { emit($0) }
        }
    }

    private func drainCapture(_ expr: String) -> String {
        let mainMod = PyImport_AddModule("__main__")
        let globals = PyModule_GetDict(mainMod)
        guard
            let cExpr = (expr as NSString).utf8String,
            let obj = PyRun_StringFlags(cExpr, Int32(Py_eval_input), globals, globals, nil)
        else { return "" }
        defer { Py_DecRef(obj) }
        guard let cStr = PyUnicode_AsUTF8(obj) else { return "" }
        return String(cString: cStr)
    }
}

struct StubPythonRunner: PythonRunner {
    var isAvailable: Bool { false }
    func run(code: String, file: String, emit: @escaping (String) -> Void) {
        emit("[python] Runtime no disponible.")
    }
}
