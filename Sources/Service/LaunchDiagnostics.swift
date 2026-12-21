import Foundation
import UIKit

/// Small, token-free diagnostic written before Minecraft starts its own logger.
/// Overwritten for each stage; never records argv, account data, or file paths.
@MainActor
enum LaunchDiagnostics {
    static let fileName = "launcher-diagnostics.txt"

    static func write(meta: InstanceMeta, stage: String, resultCode: Int32? = nil) {
        let dir = meta.dir
        let major = GameLauncher.requiredJavaMajor(instanceDir: dir, mcVersion: meta.mcVersion)
        let installed = JavaInstallStore.installed().map { String($0.majorVersion) }.joined(separator: ", ")
        let renderer = RendererStore.resolve(for: meta)
        let usesLwjgl34 = GameLauncher.needsLwjgl34(instanceDir: dir, mcVersion: meta.mcVersion)
        // Version/loader are metadata from the instance file. Do not allow it to
        // inject additional lines or accidentally include long arbitrary text.
        func safe(_ value: String) -> String {
            String(value.prefix(80)).replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\r", with: " ")
        }
        var lines = [
            "Luxe launch diagnostics",
            "Stage: \(stage)",
            "Minecraft version: \(safe(meta.mcVersion))",
            "Loader: \(safe(meta.loaderType ?? "vanilla"))",
            "Renderer: \(renderer.rawValue)",
            "Java required: \(major)",
            "Java installed: \(installed.isEmpty ? "none" : installed)",
            "LWJGL 3.4 stack: \(usesLwjgl34)",
            "JIT enabled: \(JITStatus.shared.isEnabled)",
            "iOS: \(UIDevice.current.systemVersion)",
        ]
        if let resultCode { lines.append("JVM result code: \(resultCode)") }
        let url = Paths.external.appending(path: fileName)
        do {
            try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        } catch {
            // Diagnostics must never prevent a launch.
            print("[Luxe] Could not write launch diagnostics.")
        }
    }
}
