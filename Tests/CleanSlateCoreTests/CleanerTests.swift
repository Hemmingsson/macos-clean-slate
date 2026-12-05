import Foundation
import Testing
@testable import CleanSlateCore

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
    utc.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

/// A fresh temporary `src` (fake Desktop) and `dst` (archive) pair.
private struct Sandbox {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    var src: URL { root.appendingPathComponent("src") }
    var dst: URL { root.appendingPathComponent("dst") }

    init() throws {
        try FileManager.default.createDirectory(at: src, withIntermediateDirectories: true)
    }

    func file(_ name: String, in folder: URL? = nil) throws {
        try Data("x".utf8).write(to: (folder ?? src).appendingPathComponent(name))
    }

    func folder(_ name: String, in parent: URL? = nil) throws {
        try FileManager.default.createDirectory(at: (parent ?? src).appendingPathComponent(name), withIntermediateDirectories: true)
    }

    func names(in folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }

    func cleaner(_ grouping: Grouping = .none, skipLabeled: Bool = false) -> Cleaner {
        Cleaner(source: src, destinationRoot: dst, grouping: grouping, skipLabeled: skipLabeled)
    }
}

@Suite struct GroupingTests {
    @Test func folderNamesMatchTheOriginalApp() {
        let d = date(2025, 5, 7)
        #expect(Grouping.day.folderName(for: d, calendar: utc) == "2025 May 07")
        #expect(Grouping.month.folderName(for: d, calendar: utc) == "2025 May")
        #expect(Grouping.year.folderName(for: d, calendar: utc) == "2025")
        #expect(Grouping.none.folderName(for: d, calendar: utc) == nil)
    }

    @Test func weekUsesISOWeekYear() {
        // 2024-12-30 is in ISO week 1 of 2025.
        #expect(Grouping.week.folderName(for: date(2024, 12, 30), calendar: utc) == "2025 Week 01")
    }
}

@Suite struct FrequencyTests {
    @Test func dueOnlyInALaterPeriod() {
        #expect(!Frequency.daily.isDue(last: date(2025, 1, 1, 9), now: date(2025, 1, 1, 23), calendar: utc))
        #expect(Frequency.daily.isDue(last: date(2025, 1, 1, 23), now: date(2025, 1, 2, 0), calendar: utc))
        #expect(Frequency.hourly.isDue(last: date(2025, 1, 1, 9), now: date(2025, 1, 1, 10), calendar: utc))
        #expect(!Frequency.monthly.isDue(last: date(2025, 1, 1), now: date(2025, 1, 31), calendar: utc))
        #expect(Frequency.monthly.isDue(last: date(2025, 1, 31), now: date(2025, 2, 1), calendar: utc))
    }

    @Test func neverDueBeforeLastClean() {
        #expect(!Frequency.hourly.isDue(last: date(2025, 1, 2), now: date(2025, 1, 1), calendar: utc))
    }
}

@Suite struct CleanerTests {
    @Test func movesItemsIntoDatedFolderAndSkipsDownloads() throws {
        let box = try Sandbox()
        try box.file("Notes.txt")
        try box.file("movie.mp4.crdownload")
        try box.folder("Project")

        let result = box.cleaner(.month).run(now: date(2026, 12, 5))

        #expect(result.errors.isEmpty)
        #expect(result.moved.count == 2)
        #expect(box.names(in: box.src) == ["movie.mp4.crdownload"])
        #expect(box.names(in: box.dst.appendingPathComponent("2026 December")) == ["Notes.txt", "Project"])
    }

    @Test func nameClashesGetFinderStyleNumbers() throws {
        let box = try Sandbox()
        try box.folder("dst", in: box.root)
        try box.file("Notes.txt", in: box.dst)
        try box.folder("Tool.app", in: box.dst)
        try box.folder("v1.2", in: box.dst)
        try box.file("Notes.txt")
        try box.folder("Tool.app")
        try box.folder("v1.2")

        let result = box.cleaner().run()

        #expect(result.errors.isEmpty)
        #expect(box.names(in: box.dst) == ["Notes 2.txt", "Notes.txt", "Tool 2.app", "Tool.app", "v1.2", "v1.2 2"])
    }

    @Test func skipsTaggedItemsWhenAsked() throws {
        let box = try Sandbox()
        try box.file("keep.txt")
        try box.file("move.txt")
        var tagged = box.src.appendingPathComponent("keep.txt")
        var values = URLResourceValues()
        values.labelNumber = 2
        try tagged.setResourceValues(values)

        _ = box.cleaner(skipLabeled: true).run()

        #expect(box.names(in: box.src) == ["keep.txt"])
        #expect(box.names(in: box.dst) == ["move.txt"])
    }

    @Test func refusesWhenDestinationIsSourceOrContainsIt() throws {
        let box = try Sandbox()
        try box.file("a.txt")

        let same = Cleaner(source: box.src, destinationRoot: box.src, grouping: .none, skipLabeled: false).run()
        let parent = Cleaner(source: box.src, destinationRoot: box.root, grouping: .none, skipLabeled: false).run()

        #expect(same.errors.count == 1 && same.moved.isEmpty)
        #expect(parent.errors.count == 1 && parent.moved.isEmpty)
        #expect(box.names(in: box.src) == ["a.txt"])
    }

    @Test func skipsTheArchiveFolderWhenItLivesOnTheDesktop() throws {
        let box = try Sandbox()
        try box.file("a.txt")
        let archive = box.src.appendingPathComponent("Archive")
        let result = Cleaner(source: box.src, destinationRoot: archive, grouping: .none, skipLabeled: false).run()

        #expect(result.errors.isEmpty)
        #expect(box.names(in: box.src) == ["Archive"])
        #expect(box.names(in: archive) == ["a.txt"])
    }
}
