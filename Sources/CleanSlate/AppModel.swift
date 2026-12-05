import AppKit
import CleanSlateCore
import Combine
import Foundation

/// Shared app state: persisted preferences, the auto-clean scheduler and the UI-facing clean actions.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    private enum Key {
        static let destination = "DestinationPath"
        static let grouping = "Grouping"
        static let frequency = "Frequency"
        static let skipLabeled = "SkipLabeled"
        static let autoClean = "AutoCleanEnabled"
        static let lastClean = "LastCleanDate"
        static let sourceFolder = "SourceFolder"
        static let showMenuBarIcon = "ShowMenuBarIcon"
    }

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f
    }()

    @Published var destinationPath: String {
        didSet { UserDefaults.standard.set(destinationPath, forKey: Key.destination) }
    }
    @Published var grouping: Grouping {
        didSet { UserDefaults.standard.set(grouping.rawValue, forKey: Key.grouping) }
    }
    @Published var frequency: Frequency {
        didSet { UserDefaults.standard.set(frequency.rawValue, forKey: Key.frequency) }
    }
    @Published var skipLabeled: Bool {
        didSet { UserDefaults.standard.set(skipLabeled, forKey: Key.skipLabeled) }
    }
    @Published var showMenuBarIcon: Bool {
        didSet { UserDefaults.standard.set(showMenuBarIcon, forKey: Key.showMenuBarIcon) }
    }
    @Published var autoCleanEnabled: Bool {
        didSet { UserDefaults.standard.set(autoCleanEnabled, forKey: Key.autoClean) }
    }
    @Published private(set) var lastCleanDate: Date? {
        didSet { UserDefaults.standard.set(lastCleanDate, forKey: Key.lastClean) }
    }
    /// Ticks every 30 s so relative times in the menu stay current.
    @Published private(set) var now = Date()
    private var isCleaning = false

    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?

    private init() {
        let defaults = UserDefaults.standard
        destinationPath = defaults.string(forKey: Key.destination) ?? "~/Documents/Desktop"
        grouping = defaults.string(forKey: Key.grouping).flatMap(Grouping.init(rawValue:)) ?? .month
        frequency = defaults.string(forKey: Key.frequency).flatMap(Frequency.init(rawValue:)) ?? .daily
        skipLabeled = defaults.bool(forKey: Key.skipLabeled)
        autoCleanEnabled = defaults.bool(forKey: Key.autoClean)
        showMenuBarIcon = defaults.object(forKey: Key.showMenuBarIcon) as? Bool ?? true
        lastCleanDate = defaults.object(forKey: Key.lastClean) as? Date
    }

    // MARK: - Derived values

    var sourceURL: URL {
        if let custom = UserDefaults.standard.string(forKey: Key.sourceFolder), !custom.isEmpty {
            return URL(fileURLWithPath: (custom as NSString).expandingTildeInPath, isDirectory: true)
        }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Desktop", isDirectory: true)
    }

    /// The archive folder. `~` is expanded; a relative path is taken relative to the home folder.
    var destinationURL: URL {
        let path = (destinationPath as NSString).expandingTildeInPath
        let home = FileManager.default.homeDirectoryForCurrentUser
        return URL(fileURLWithPath: path, isDirectory: true, relativeTo: path.hasPrefix("/") ? nil : home)
            .absoluteURL
    }

    var lastCleanText: String {
        guard let last = lastCleanDate else { return "Last clean: never" }
        let reference = max(now, Date())
        if reference.timeIntervalSince(last) < 60 { return "Last clean: just now" }
        return "Last clean: " + Self.relativeFormatter.localizedString(for: last, relativeTo: reference)
    }

    private func makeCleaner() -> Cleaner {
        Cleaner(source: sourceURL, destinationRoot: destinationURL, grouping: grouping, skipLabeled: skipLabeled)
    }

    // MARK: - Scheduling

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        tick()
    }

    /// Refreshes `now` and runs an automatic clean if one is due.
    func tick() {
        now = Date()
        guard autoCleanEnabled else { return }
        let due = lastCleanDate.map { frequency.isDue(last: $0, now: now) } ?? true
        if due {
            Task { await runClean(interactive: false) }
        }
    }

    // MARK: - Actions

    /// "Start & Hide": enable auto-cleaning and register the login item.
    func startAndHide() {
        if lastCleanDate == nil {
            lastCleanDate = Date()
        }
        autoCleanEnabled = true
        LoginItem.register()
    }

    func cleanNow() {
        Task { await runClean(interactive: true) }
    }

    /// "Quit & Stop cleaning": disable auto-cleaning, drop the login item, quit.
    func quitAndStopCleaning() {
        autoCleanEnabled = false
        LoginItem.unregister()
        NSApp.terminate(nil)
    }

    func openDestinationFolder() {
        let url = destinationURL
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        } catch {
            showErrors(["Cannot create \(url.path): \(error.localizedDescription)"])
            return
        }
        NSWorkspace.shared.open(url)
    }

    /// Runs the cleaner off the main thread. Interactive runs alert on errors; automatic runs only log them.
    private func runClean(interactive: Bool) async {
        guard !isCleaning else { return }
        isCleaning = true
        let cleaner = makeCleaner()
        let date = Date()
        let result = await Task.detached(priority: .utility) { cleaner.run(now: date) }.value
        isCleaning = false
        lastCleanDate = date
        now = Date()

        if !result.errors.isEmpty {
            if interactive {
                showErrors(result.errors)
            } else {
                for error in result.errors {
                    NSLog("Clean Slate: %@", error)
                }
            }
        }
    }

    private func showErrors(_ errors: [String]) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Some items could not be cleaned"
        var text = errors.prefix(10).joined(separator: "\n")
        if errors.count > 10 {
            text += "\n…and \(errors.count - 10) more"
        }
        alert.informativeText = text
        alert.runModal()
    }
}
