# Development

Swift Package (SwiftUI + AppKit), no Xcode project needed. Xcode 16+ toolchain, macOS 14+ target.

```sh
./scripts/build.sh            # universal "build/Clean Slate.app" (arm64 + x86_64)
./scripts/build.sh --install  # also copies it to ~/Applications
swift test                    # engine tests (CleanSlateCore)
swift build                   # debug build; Sparkle is off in Debug
```

## Layout

| Path | What |
| --- | --- |
| `Sources/CleanSlateCore/Cleaner.swift` | The cleaning engine (pure Foundation): folder names, schedule rules, skip rules, name clashes |
| `Tests/CleanSlateCoreTests/` | Engine tests (Swift Testing), run in temporary folders |
| `Sources/CleanSlate/Entry.swift` | `@main`: starts the app, or runs `--clean-once` headlessly |
| `Sources/CleanSlate/AppModel.swift` | Settings, schedule, catch-up after wake/launch |
| `Sources/CleanSlate/CleanApp.swift` | Menu bar item and app delegate |
| `Sources/CleanSlate/PreferencesWindowController.swift` | The Clean Slate Preferences window and its toolbar tabs |
| `Sources/CleanSlate/*View.swift` | Status, Settings and Info tabs |
| `Sources/CleanSlate/LoginItem.swift` | Start at login (`SMAppService`, LaunchAgent fallback) |
| `Sources/CleanSlate/Updates.swift` | Sparkle updater and "Check for Updates…" |
| `tools/make_icon.swift` | Draws the app icon |
| `video/` | HyperFrames source for `docs/demo.mp4` |

## Running the engine without touching your Desktop

```sh
"Clean Slate.app/Contents/MacOS/CleanSlate" --clean-once --source /tmp/src --dest /tmp/dst [--group none|day|week|month|year] [--skip-labels]
```

The GUI also accepts `-SourceFolder /tmp/src -DestinationPath /tmp/dst` as launch arguments.

## Releases

Maintainer only. Needs `gh` logged in and the Sparkle EdDSA private key in Keychain
(account `macos-clean-slate`), or an exported key file passed as `SPARKLE_KEY_FILE`. A Developer ID Application certificate and a `notarytool`
profile (`clean-slate-notary`) are used when present; otherwise the build is ad-hoc signed.

| Command | What it does |
| --- | --- |
| `./scripts/release.sh --preflight` | Check prerequisites |
| `./scripts/release.sh --prepare` | Build, zip, sign the update and write `dist/appcast.xml` |
| `./scripts/release.sh` | All of the above, then publish the GitHub release |

Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`, add
`dist/CleanSlate-<version>.md` release notes and a `CHANGELOG.md` entry first.
The update feed is `releases/latest/download/appcast.xml`; the public key is
`SUPublicEDKey` in `Resources/Info.plist`.
