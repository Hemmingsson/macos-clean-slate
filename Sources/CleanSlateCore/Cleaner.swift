import Foundation

/// How archived items are grouped into dated subfolders of the destination.
public enum Grouping: String, CaseIterable, Sendable {
    case none, day, week, month, year

    /// Name of the subfolder for `date`, or nil when items are not grouped.
    /// Matches the original Clean: "2025 November 12", "2025 Week 46", "2025 November", "2025".
    public func folderName(for date: Date, calendar: Calendar = .current) -> String? {
        switch self {
        case .none: return nil
        case .day: return Self.format(date, "yyyy MMMM dd", calendar)
        case .week:
            var iso = Calendar(identifier: .iso8601)
            iso.timeZone = calendar.timeZone
            return Self.format(date, "YYYY 'Week' ww", iso)
        case .month: return Self.format(date, "yyyy MMMM", calendar)
        case .year: return Self.format(date, "yyyy", calendar)
        }
    }

    private static func format(_ date: Date, _ pattern: String, _ calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

/// How often automatic cleaning runs.
public enum Frequency: String, CaseIterable, Sendable {
    case hourly, daily, weekly, monthly

    /// True when `now` falls in a later hour/day/week/month than `last`.
    public func isDue(last: Date, now: Date, calendar: Calendar = .current) -> Bool {
        guard now > last else { return false }
        let granularity: Calendar.Component = switch self {
        case .hourly: .hour
        case .daily: .day
        case .weekly: .weekOfYear
        case .monthly: .month
        }
        return !calendar.isDate(last, equalTo: now, toGranularity: granularity)
    }
}

public struct CleanResult: Sendable {
    /// New locations of the items that were moved.
    public var moved: [URL] = []
    /// Top-level items that were deliberately left alone.
    public var skipped: [URL] = []
    /// Human-readable, per-item or per-run errors.
    public var errors: [String] = []
}

/// Moves the top-level items of `source` into `destinationRoot`, optionally inside a dated subfolder.
/// Never throws and never deletes: problems are reported in `CleanResult.errors`.
public struct Cleaner: Sendable {
    public var source: URL
    public var destinationRoot: URL
    public var grouping: Grouping
    public var skipLabeled: Bool

    public init(source: URL, destinationRoot: URL, grouping: Grouping, skipLabeled: Bool) {
        self.source = source
        self.destinationRoot = destinationRoot
        self.grouping = grouping
        self.skipLabeled = skipLabeled
    }

    /// Extensions of files that are still being downloaded.
    private static let inProgressExtensions: Set<String> = ["download", "crdownload", "part", "partial"]
    private static let resourceKeys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .labelNumberKey, .tagNamesKey]

    public func run(now: Date = Date()) -> CleanResult {
        var result = CleanResult()
        let fm = FileManager.default
        let src = source.resolvingSymlinksInPath()
        let dstRoot = destinationRoot.resolvingSymlinksInPath()
        let srcPath = Self.plainPath(src)
        let dstPath = Self.plainPath(dstRoot)

        if srcPath == dstPath {
            result.errors.append("Destination is the same as the source folder (\(srcPath)). Nothing was moved.")
            return result
        }
        if srcPath.hasPrefix(dstPath + "/") {
            result.errors.append("Source folder is inside the destination folder. Nothing was moved.")
            return result
        }

        let items: [URL]
        do {
            items = try fm.contentsOfDirectory(at: src, includingPropertiesForKeys: Array(Self.resourceKeys),
                                               options: [.skipsHiddenFiles])
        } catch {
            result.errors.append("Cannot read \(src.path): \(error.localizedDescription)")
            return result
        }

        let candidates = items.filter { item in
            if shouldSkip(item, destinationPath: dstPath) {
                result.skipped.append(item)
                return false
            }
            return true
        }
        guard !candidates.isEmpty else { return result }

        let target = grouping.folderName(for: now).map { dstRoot.appendingPathComponent($0, isDirectory: true) } ?? dstRoot
        do {
            try fm.createDirectory(at: target, withIntermediateDirectories: true)
        } catch {
            result.errors.append("Cannot create \(target.path): \(error.localizedDescription)")
            return result
        }

        for item in candidates {
            let destination = Self.uniqueDestination(for: item, in: target)
            do {
                try fm.moveItem(at: item, to: destination)
                result.moved.append(destination)
            } catch {
                result.errors.append("\(item.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return result
    }

    private func shouldSkip(_ item: URL, destinationPath: String) -> Bool {
        // The custom-folder-icon file is invisible but not a dotfile.
        if item.lastPathComponent == "Icon\r" { return true }
        // The destination itself, or a folder that contains it.
        let itemPath = Self.plainPath(item)
        if destinationPath == itemPath || destinationPath.hasPrefix(itemPath + "/") { return true }
        if Self.inProgressExtensions.contains(item.pathExtension.lowercased()) { return true }
        if skipLabeled, let values = try? item.resourceValues(forKeys: [.labelNumberKey, .tagNamesKey]) {
            return (values.labelNumber ?? 0) > 0 || !(values.tagNames ?? []).isEmpty
        }
        return false
    }

    /// Absolute path with no trailing slash, so directory URLs compare reliably.
    private static func plainPath(_ url: URL) -> String {
        var path = url.standardizedFileURL.path
        while path.count > 1, path.hasSuffix("/") { path.removeLast() }
        return path
    }

    /// Finder-style names for clashes: `Notes 2.txt`, `Foo 2.app` (packages keep their extension),
    /// `Folder 2` (plain folders keep dots in their name).
    static func uniqueDestination(for item: URL, in folder: URL) -> URL {
        let fm = FileManager.default
        let name = item.lastPathComponent
        let candidate = folder.appendingPathComponent(name)
        guard fm.fileExists(atPath: candidate.path) else { return candidate }

        let values = try? item.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        let isPlainFolder = (values?.isDirectory ?? false) && !(values?.isPackage ?? false)
        let ext = isPlainFolder ? "" : item.pathExtension
        let base = ext.isEmpty ? name : String(name.dropLast(ext.count + 1))

        var n = 2
        while true {
            let suffixed = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            if !fm.fileExists(atPath: suffixed.path) { return suffixed }
            n += 1
        }
    }
}
