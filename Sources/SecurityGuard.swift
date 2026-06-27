import Foundation
import UIKit
import MachO

// Multi-layer runtime protection. Checks run once at boot; result cached.
// Degradation is silent — no crash, no alert, no log — behavior shifts subtly.
final class SecurityGuard {

    static let shared = SecurityGuard()
    private(set) var isCompromised = false

    private init() {}

    func runChecks() {
        // All checks must pass for a clean environment.
        // Order matters: cheapest first.
        isCompromised = jailbreakFilesPresent()
                     || sandboxEscapeSucceeds()
                     || debuggerAttached()
                     || suspiciousDylibLoaded()
                     || bundleIntegrityViolated()
    }

    // MARK: - Layer 1: Jailbreak filesystem artifacts

    private func jailbreakFilesPresent() -> Bool {
        let paths = [
            "/Applications/Cydia.app",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/bin/bash",
            "/usr/sbin/sshd",
            "/etc/apt",
            "/private/var/lib/apt",
            "/var/cache/apt",
            "/usr/bin/ssh",
            "/usr/libexec/sftp-server",
            "/private/var/mobile/Library/SBSettings/Themes",
            "/Library/MobileSubstrate/DynamicLibraries/Veency.plist",
            "/private/var/stash",
        ]
        return paths.contains { FileManager.default.fileExists(atPath: $0) }
    }

    // MARK: - Layer 2: Sandbox escape attempt

    private func sandboxEscapeSucceeds() -> Bool {
        // A real iOS sandbox cannot write outside the app container.
        let probe = "/private/plano_probe_\(Int.random(in: 100000...999999))"
        do {
            try "x".write(toFile: probe, atomically: true, encoding: .utf8)
            try FileManager.default.removeItem(atPath: probe)
            return true     // write succeeded outside sandbox → jailbroken
        } catch {
            return false    // expected on stock iOS
        }
    }

    // MARK: - Layer 3: Debugger detection via sysctl

    private func debuggerAttached() -> Bool {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        let ret = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        guard ret == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    // MARK: - Layer 4: Frida / Substrate dylib injection

    private func suspiciousDylibLoaded() -> Bool {
        let suspicious = ["frida", "cynject", "substrate", "cycript", "substitute", "libhooker"]
        let count = _dyld_image_count()
        for i in 0..<count {
            guard let raw = _dyld_get_image_name(i) else { continue }
            let name = String(cString: raw).lowercased()
            if suspicious.contains(where: { name.contains($0) }) { return true }
        }
        return false
    }

    // MARK: - Layer 5: Bundle identity / signing integrity

    private func bundleIntegrityViolated() -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return true }
        // Accept both dev and release signing; only reject obviously forged IDs.
        let legit = id.hasPrefix("com.") && id.contains("plano")
        return !legit
    }
}
