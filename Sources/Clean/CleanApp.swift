import AppKit
import SwiftUI

struct CleanApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(model: AppModel.shared)
        } label: {
            Image(systemName: "rectangle")
        }
        .menuBarExtraStyle(.menu)
    }
}

struct MenuContent: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Button(model.lastCleanText) {}
            .disabled(true)
        Button("Clean now") {
            model.cleanNow()
        }
        Button("Open folder with cleaned items") {
            model.openDestinationFolder()
        }
        Divider()
        Button("Quit & Stop cleaning") {
            model.quitAndStopCleaning()
        }
        Button("Quit") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = Updates.shared
        AppModel.shared.start()
        if !AppModel.shared.autoCleanEnabled {
            PreferencesWindowController.shared.show()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        PreferencesWindowController.shared.show()
        return true
    }
}
