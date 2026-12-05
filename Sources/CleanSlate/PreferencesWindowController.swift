import AppKit
import SwiftUI

/// The "Clean Slate Preferences" window: a titled NSWindow with a `.preference` NSToolbar whose
/// selectable items swap the SwiftUI content and resize the window (top-left fixed).
@MainActor
final class PreferencesWindowController: NSObject, NSToolbarDelegate, NSWindowDelegate {
    static let shared = PreferencesWindowController()

    static let contentWidth: CGFloat = 360

    enum Tab: String, CaseIterable {
        case status, settings, info

        var title: String {
            switch self {
            case .status: return "Status"
            case .settings: return "Settings"
            case .info: return "Info"
            }
        }

        var identifier: NSToolbarItem.Identifier {
            NSToolbarItem.Identifier(rawValue)
        }

        var image: NSImage? {
            switch self {
            case .status:
                return NSImage(systemSymbolName: "lightswitch.on", accessibilityDescription: title)
                    ?? NSImage(systemSymbolName: "power", accessibilityDescription: title)
            case .settings:
                return NSImage(systemSymbolName: "gearshape.fill", accessibilityDescription: title)
            case .info:
                let config = NSImage.SymbolConfiguration(paletteColors: [.white, .systemBlue])
                let image = NSImage(systemSymbolName: "info.circle.fill", accessibilityDescription: title)?
                    .withSymbolConfiguration(config)
                image?.isTemplate = false
                return image
            }
        }
    }

    private let window: NSWindow
    private let toolbar: NSToolbar
    private var currentTab: Tab = .status

    private override init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: PreferencesWindowController.contentWidth, height: 100),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        toolbar = NSToolbar(identifier: "CleanPreferencesToolbar")
        super.init()

        window.title = "Clean Slate Preferences"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.toolbarStyle = .preference

        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        window.toolbar = toolbar

        select(.status, animated: false)
    }

    // MARK: - Showing

    func show() {
        // A regular app (Dock icon + app menu) while the window is open.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if !window.isVisible {
            window.center()
        }
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        window.close()
    }

    /// After Start & Hide the app leaves the Dock and lives in the menu bar only.
    func windowWillClose(_ notification: Notification) {
        if AppModel.shared.autoCleanEnabled {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func select(_ tab: Tab, animated: Bool = true) {
        currentTab = tab
        toolbar.selectedItemIdentifier = tab.identifier

        let hosting = contentView(for: tab)
        hosting.layoutSubtreeIfNeeded()
        let contentSize = NSSize(width: Self.contentWidth, height: hosting.fittingSize.height)
        window.contentView = hosting
        let oldFrame = window.frame
        var newFrame = window.frameRect(forContentRect: NSRect(origin: .zero, size: contentSize))
        newFrame.origin = NSPoint(x: oldFrame.minX, y: oldFrame.maxY - newFrame.height)

        if animated && window.isVisible {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                self.window.animator().setFrame(newFrame, display: true)
            }
        } else {
            window.setFrame(newFrame, display: true)
        }
    }

    private func contentView(for tab: Tab) -> NSView {
        switch tab {
        case .status:
            return NSHostingView(rootView: StatusView(model: AppModel.shared, onHide: { [weak self] in
                self?.close()
            }))
        case .settings:
            return NSHostingView(rootView: SettingsView(model: AppModel.shared))
        case .info:
            return NSHostingView(rootView: InfoView())
        }
    }

    // MARK: - NSToolbarDelegate

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        Tab.allCases.map(\.identifier)
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        Tab.allCases.map(\.identifier)
    }

    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        Tab.allCases.map(\.identifier)
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        guard let tab = Tab(rawValue: itemIdentifier.rawValue) else { return nil }
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.label = tab.title
        item.paletteLabel = tab.title
        item.toolTip = tab.title
        item.image = tab.image
        item.target = self
        item.action = #selector(tabItemClicked(_:))
        return item
    }

    @objc private func tabItemClicked(_ sender: NSToolbarItem) {
        guard let tab = Tab(rawValue: sender.itemIdentifier.rawValue) else { return }
        select(tab)
    }
}
