# Development

Swift Package (SwiftUI + AppKit), no Xcode project needed. Xcode 16+ toolchain, macOS 14+ target.

```sh
./scripts/build.sh            # universal build/Clean.app (arm64 + x86_64)
./scripts/build.sh --install  # also copies it to ~/Applications
swift build                   # debug build; Sparkle is off in Debug
```

## Layout

| Path | What |
| --- | --- |
| `Sources/Clean/Cleaner.swift` | The cleaning engine (pure Foundation): grouping, skip rules, name clashes |
| `Sources/Clean/AppModel.swift` | Settings, schedule, catch-up after wake/launch |
| `Sources/Clean/CleanApp.swift` | Menu bar item and app delegate |
| `Sources/Clean/PreferencesWindowController.swift` | The Clean Preferences window and its toolbar tabs |
| `Sources/Clean/*View.swift` | Status, Settings and Info tabs |
| `Sources/Clean/LoginItem.swift` | Start at login (`SMAppService`, LaunchAgent fallback) |
| `Sources/Clean/UpdateConfig.swift` | Sparkle updater |
| `tools/make_icon.swift` | Draws the app icon |
| `video/` | HyperFrames source for `docs/demo.mp4` |

## Testing the engine without touching your Desktop

```sh
Clean.app/Contents/MacOS/Clean --clean-once --source /tmp/src --dest /tmp/dst [--group none|day|week|month|year] [--skip-labels]
```

The GUI also accepts `-SourceFolder /tmp/src -DestinationPath /tmp/dst` as launch arguments.

## Releases

Maintainer only. Needs `gh` logged in and the Sparkle EdDSA private key in Keychain
(account `macos-clean`). A Developer ID Application certificate and a `notarytool`
profile (`clean-notary`) are used when present; otherwise the build is ad-hoc signed.

| Command | What it does |
| --- | --- |
| `./scripts/release.sh --preflight` | Check prerequisites |
| `./scripts/release.sh --prepare` | Build, zip, sign the update and write `dist/appcast.xml` |
| `./scripts/release.sh` | All of the above, then publish the GitHub release |

Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`, add
`dist/Clean-<version>.md` release notes and a `CHANGELOG.md` entry first.
The update feed is `releases/latest/download/appcast.xml`; the public key is
`SUPublicEDKey` in `Resources/Info.plist`.
