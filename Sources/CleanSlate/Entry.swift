import CleanSlateCore
import Foundation

/// Process entry point. `--clean-once` runs the cleaning engine headlessly (for tests and scripting);
/// anything else starts the SwiftUI menu-bar app.
@main
enum Entry {
    @MainActor
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--clean-once") {
            exit(CLI.runOnce(arguments: args))
        }
        CleanApp.main()
    }
}

enum CLI {
    static let usage = "usage: CleanSlate --clean-once --source DIR --dest DIR [--group none|day|week|month|year] [--skip-labels]"

    static func runOnce(arguments: [String]) -> Int32 {
        var source: String?
        var dest: String?
        var group = Grouping.month
        var skipLabels = false

        var i = 1
        while i < arguments.count {
            let arg = arguments[i]
            switch arg {
            case "--clean-once":
                break
            case "--skip-labels":
                skipLabels = true
            case "--source", "--dest", "--group":
                guard i + 1 < arguments.count else {
                    return fail("missing value for \(arg)")
                }
                let value = arguments[i + 1]
                i += 1
                switch arg {
                case "--source":
                    source = value
                case "--dest":
                    dest = value
                default:
                    guard let g = Grouping(rawValue: value) else {
                        return fail("invalid --group '\(value)'")
                    }
                    group = g
                }
            default:
                return fail("unknown argument '\(arg)'")
            }
            i += 1
        }

        guard let source, let dest else {
            return fail("--source and --dest are required")
        }

        let cleaner = Cleaner(
            source: directoryURL(source),
            destinationRoot: directoryURL(dest),
            grouping: group,
            skipLabeled: skipLabels
        )
        let result = cleaner.run()
        print("moved: \(result.moved.count)")
        print("skipped: \(result.skipped.count)")
        for error in result.errors {
            print("error: \(error)")
        }
        return result.errors.isEmpty ? 0 : 1
    }

    private static func directoryURL(_ path: String) -> URL {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath, isDirectory: true)
    }

    private static func fail(_ message: String) -> Int32 {
        FileHandle.standardError.write(Data("error: \(message)\n\(usage)\n".utf8))
        return 2
    }
}
