import Foundation
import ServiceManagement

/// Launch-at-login handling: SMAppService first, LaunchAgent plist as a fallback.
enum LoginItem {
    private static let bundleID = Bundle.main.bundleIdentifier ?? "lol.mattias.clean-slate"

    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(bundleID).plist")
    }

    static func register() {
        do {
            try SMAppService.mainApp.register()
        } catch {
            NSLog("SMAppService register failed, writing LaunchAgent instead: %@", error.localizedDescription)
            writeLaunchAgent()
        }
    }

    static func unregister() {
        try? SMAppService.mainApp.unregister()
        try? FileManager.default.removeItem(at: launchAgentURL)
    }

    private static func writeLaunchAgent() {
        let executable = Bundle.main.executableURL?.path ?? CommandLine.arguments[0]
        let plist: [String: Any] = [
            "Label": bundleID,
            "ProgramArguments": [executable],
            "RunAtLoad": true,
        ]
        do {
            try FileManager.default.createDirectory(
                at: launchAgentURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: launchAgentURL, options: .atomic)
        } catch {
            NSLog("Could not write LaunchAgent: %@", error.localizedDescription)
        }
    }
}
