import AppKit
import SwiftUI

struct CleanApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var model = AppModel.shared

    /// The menu bar icon is shown only while automatic cleaning is on (and the user hasn't
    /// turned it off in Settings). Removing the icon with ⌘-drag never turns cleaning off.
    private var showsMenuBarIcon: Binding<Bool> {
        Binding(get: { model.autoCleanEnabled && model.showMenuBarIcon }, set: { _ in })
    }

    var body: some Scene {
        MenuBarExtra(isInserted: showsMenuBarIcon) {
            MenuContent(model: AppModel.shared)
        } label: {
            Image(systemName: "rectangle")
        }
        .menuBarExtraStyle(.menu)
        .commands {
            CommandGroup(after: .appInfo) {
                CheckForUpdatesView(updater: Updates.shared.updater)
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    PreferencesWindowController.shared.show()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandGroup(replacing: .newItem) {}
        }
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
        Button("Preferences…") {
            PreferencesWindowController.shared.show()
        }
        .keyboardShortcut(",", modifiers: .command)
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
        if AppModel.shared.autoCleanEnabled {
            // Started & hidden: live in the menu bar only.
            NSApp.setActivationPolicy(.accessory)
        } else {
            PreferencesWindowController.shared.show()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        PreferencesWindowController.shared.show()
        return true
    }
}
