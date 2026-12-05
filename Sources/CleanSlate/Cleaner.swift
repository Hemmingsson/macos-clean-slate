import Foundation

/// How cleaned items are grouped into dated subfolders of the destination.
enum Grouping: String, CaseIterable, Sendable {
    case none, day, week, month, year

    /// Name of the subfolder for `date`, or nil when items are not grouped.
    func folderName(for date: Date, calendar: Calendar = .current) -> String? {
        switch self {
        case .none:
            return nil
        case .day:
            let c = calendar.dateComponents([.year, .month, .day], from: date)
            return String(format: "%04ld-%02ld-%02ld", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        case .week:
            var iso = Calendar(identifier: .iso8601)
            iso.timeZone = calendar.timeZone
            let c = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
            return String(format: "%04ld-W%02ld", c.yearForWeekOfYear ?? 0, c.weekOfYear ?? 0)
        case .month:
            let c = calendar.dateComponents([.year, .month], from: date)
            return String(format: "%04ld-%02ld", c.year ?? 0, c.month ?? 0)
        case .year:
            let c = calendar.dateComponents([.year], from: date)
            return String(format: "%04ld", c.year ?? 0)
        }
    }
}

/// How often automatic cleaning runs.
enum Frequency: String, CaseIterable, Sendable {
    case hourly, daily, weekly, monthly

    /// True when `now` is in a later period than `last` at this frequency's granularity.
    func isDue(last: Date, now: Date, calendar: Calendar = .current) -> Bool {
        guard now > last else { return false }
        let granularity: Calendar.Component
        switch self {
        case .hourly: granularity = .hour
        case .daily: granularity = .day
        case .weekly: granularity = .weekOfYear
        case .monthly: granularity = .month
        }
        return !calendar.isDate(last, equalTo: now, toGranularity: granularity)
    }
}

struct CleanResult: Sendable {
    /// New locations of the items that were moved.
    var moved: [URL] = []
    /// Top-level items that were deliberately left alone.
    var skipped: [URL] = []
    /// Human-readable, per-item or per-run errors.
    var errors: [String] = []
}

/// Moves the top-level items of `source` into `destinationRoot` (optionally inside a dated subfolder).
/// Pure Foundation, no UI, never throws: problems are reported in `CleanResult.errors`.
struct Cleaner: Sendable {
    var source: URL
    var destinationRoot: URL
    var grouping: Grouping
    var skipLabeled: Bool

    private static let inProgressExtensions: Set<String> = ["download", "crdownload", "part", "partial"]

    func run(now: Date = Date()) -> CleanResult {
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
            items = try fm.contentsOfDirectory(
                at: src,
                includingPropertiesForKeys: [.isDirectoryKey, .labelNumberKey, .tagNamesKey],
                options: [.skipsHiddenFiles]
            )
        } catch {
            result.errors.append("Cannot read \(src.path): \(error.localizedDescription)")
            return result
        }

        var candidates: [URL] = []
        for item in items {
            let name = item.lastPathComponent
            if name.hasPrefix(".") || name == "Icon\r" || name == ".localized" {
                result.skipped.append(item)
                continue
            }
            // Skip the destination itself, and any folder that contains it.
            let itemPath = Self.plainPath(item)
            if dstPath == itemPath || dstPath.hasPrefix(itemPath + "/") {
                result.skipped.append(item)
                continue
            }
            if Self.inProgressExtensions.contains(item.pathExtension.lowercased()) {
                result.skipped.append(item)
                continue
            }
            if skipLabeled, let values = try? item.resourceValues(forKeys: [.labelNumberKey, .tagNamesKey]) {
                if (values.labelNumber ?? 0) > 0 || !(values.tagNames ?? []).isEmpty {
                    result.skipped.append(item)
                    continue
                }
            }
            candidates.append(item)
        }

        guard !candidates.isEmpty else { return result }

        let target: URL
        if let folder = grouping.folderName(for: now) {
            target = dstRoot.appendingPathComponent(folder, isDirectory: true)
        } else {
            target = dstRoot
        }

        do {
            try fm.createDirectory(at: target, withIntermediateDirectories: true)
        } catch {
            result.errors.append("Cannot create \(target.path): \(error.localizedDescription)")
            return result
        }

        for item in candidates {
            let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            let destination = uniqueDestination(for: item, in: target, isDirectory: isDir)
            do {
                try fm.moveItem(at: item, to: destination)
                result.moved.append(destination)
            } catch {
                result.errors.append("\(item.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return result
    }

    /// Absolute path with no trailing slash, so directory URLs compare reliably.
    private static func plainPath(_ url: URL) -> String {
        var path = url.standardizedFileURL.path
        while path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }

    /// `name.ext` -> `name 2.ext`, `name 3.ext`, ... (folders: `name 2`, `name 3`).
    private func uniqueDestination(for item: URL, in folder: URL, isDirectory: Bool) -> URL {
        let fm = FileManager.default
        let name = item.lastPathComponent
        var candidate = folder.appendingPathComponent(name, isDirectory: isDirectory)
        guard fm.fileExists(atPath: candidate.path) else { return candidate }

        let ext = isDirectory ? "" : item.pathExtension
        let base = isDirectory ? name : item.deletingPathExtension().lastPathComponent
        var n = 2
        repeat {
            let suffixed = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
            candidate = folder.appendingPathComponent(suffixed, isDirectory: isDirectory)
            n += 1
        } while fm.fileExists(atPath: candidate.path)
        return candidate
    }
}
