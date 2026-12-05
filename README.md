<div align="center">

<img src="assets/icon.png" width="128" alt="Clean">

# Clean

Clean your desktop with one click, <br>
or automatically every day.

<a href="https://github.com/Hemmingsson/macos-clean/releases/latest"><img src="https://img.shields.io/github/v/tag/Hemmingsson/macos-clean?label=latest" alt="Latest version"></a>
<img src="https://img.shields.io/badge/macOS-14%2B-111111" alt="macOS 14 or later">
<img src="https://img.shields.io/badge/Swift-native-F05138" alt="Native Swift app">

</div>

<br>
<br>

A tiny menu bar app that moves everything on your Desktop into a folder, sorted by month.
Nothing is deleted. The useful file you need next week is still one click away, and your
Desktop starts every day empty.

A native re-creation of [Clean](https://apps.apple.com/app/clean/id418412301) by Median Tech,
a little app I've used for over a decade. The original hasn't been updated since 2015 and
is Intel-only, so it now needs Rosetta. This version is rebuilt in SwiftUI and runs natively
on Apple Silicon and Intel.

<p align="center">
  <a href="docs/demo.mp4"><img src="docs/demo.webp" width="100%" alt="Clean moving the files on a Desktop into a dated folder"></a><br>
  <small>Demo</small>
</p>

<table>
  <tr>
    <td align="center" valign="top" width="33%">
      <img src="docs/status.png" alt="Status tab with Start & Hide and Clean now"><br>
      <small>Status</small>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/settings.png" alt="Settings tab with folder, grouping, frequency and label options"><br>
      <small>Settings</small>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/info.png" alt="Info tab with version and Check for Updates"><br>
      <small>Info</small>
    </td>
  </tr>
</table>

## Install

macOS 14+ on Apple Silicon or Intel.

1. Download [Clean.zip](https://github.com/Hemmingsson/macos-clean/releases/latest/download/Clean.zip).
2. Unzip and move **Clean.app** to Applications.
3. Open it. The first time, macOS may say it can't verify the developer: open
   **System Settings → Privacy & Security** and click **Open Anyway**.
4. Allow access to your Desktop and Documents folders when asked.

Updates install from inside the app. [Release notes](https://github.com/Hemmingsson/macos-clean/releases/latest)

## Use

Pick your settings and click **Start & Hide**. Clean leaves the Dock, lives in the menu bar
from then on and starts with your Mac.

- **Clean now** from the menu bar or the window
- Items go to `~/Documents/Desktop`, grouped by day, week, month or year
- Clean every hour, day, week or month. Missed cleans catch up after sleep or restart
- In-progress downloads stay put. Turn on **Skip items with labels** to keep tagged files
- Name clashes become `Notes 2.txt`. Nothing is overwritten or deleted
- **Quit** keeps the schedule for next login, **Quit & Stop cleaning** turns it off

Choose **Preferences…** in the menu bar to change settings. Prefer no icon? Untick
**Show menu bar icon** and open Clean again to show the window.

## Development

```sh
./scripts/build.sh --install
```

Swift Package, no Xcode project. See [development](docs/development.md).

## License

[MIT](LICENSE). Not affiliated with Median Tech. Uses [Sparkle](https://sparkle-project.org)
([license](Resources/ThirdPartyLicenses/Sparkle.txt)).
