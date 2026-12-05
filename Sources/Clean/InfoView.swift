import AppKit
import SwiftUI

/// Info tab: app icon, name, version and a short description.
struct InfoView: View {
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }

    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .padding(.bottom, 4)

            Text("Clean")
                .font(.system(size: 13, weight: .bold))

            Text("Version \(Self.version)")
                .font(.system(size: 11))

            Text("Clean your desktop with one click or clean automatically every day.")
                .font(.system(size: 11))
                .multilineTextAlignment(.center)

            Text("Created by Mattias Hemmingsson")
                .font(.system(size: 11, weight: .medium))
                .padding(.top, 4)

            Text("Re-created in SwiftUI for modern macOS.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            CheckForUpdatesView(updater: Updates.shared.updater)
                .glassButton()
                .controlSize(.small)
                .padding(.top, 6)
        }
        .padding(20)
        .frame(width: PreferencesWindowController.contentWidth)
    }
}
