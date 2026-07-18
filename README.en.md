# Edge Pasteboard

[简体中文](README.md) | [English](README.en.md) | [繁體中文（香港）](README.zh-HK.md) | [繁體中文（台灣）](README.zh-TW.md)

A native, lightweight clipboard history utility for macOS. It stays quietly in
the menu bar until you press `⇧⌘V`, then brings your recent clipboard items in
from the edge of the screen.

![Edge Pasteboard bottom tray](Documentation/Images/tray-bottom.png)

## Download

[Download the latest release from Gitee](https://gitee.com/beyondego/EdgePasteboard/releases)

Releases that support in-app updates include both installation and update
assets:

- `EdgePasteboard-<version>-macOS.dmg`: installer
- `EdgePasteboard-<version>-macOS.dmg.sha256`: SHA-256 checksum for the installer
- `EdgePasteboard-<version>-macOS.zip`: in-app update archive; do not extract it manually
- `EdgePasteboard-<version>-macOS.zip.sha256`: SHA-256 checksum for the update archive

Edge Pasteboard requires macOS 14 or later. The public test builds on Gitee are
not yet signed with an Apple Developer ID or notarized. If macOS blocks the app
on first launch, right-click it and choose Open. If it is still blocked, open
System Settings > Privacy & Security and choose Open Anyway.

After downloading the DMG and its checksum file, verify the download in
Terminal:

```bash
shasum -a 256 -c EdgePasteboard-0.2.2-macOS.dmg.sha256
```

Current public test builds use ad-hoc code signing. Because their code identity
changes with every build, macOS may ask you to grant clipboard or Accessibility
permission again after an update. This is a limitation of the test signing
method. Updates can retain these permissions reliably once every release is
signed with the same Developer ID certificate.

## What's new in v0.2.2

- Keeps the native macOS Liquid Glass menu bar appearance and follows system appearance and accessibility settings
- Regroups the menu around primary actions, preferences, and help so common commands are easier to find
- Uses stable titles for history recording, automatic paste, sound effects, and launch at login, with native checkmarks showing their current state
- Moves Clear History... into the History submenu and refreshes permissions and other dynamic states whenever the menu opens
- Uses native single-selection behavior for language, dock position, and history settings

See [CHANGELOG.en.md](CHANGELOG.en.md) for the complete release history.

## Why I built it

The project started with a very ordinary frustration: when moving between a
browser, terminal, IDE, and chat window, something I had just copied would often
be overwritten by the next copy. Some existing tools do a lot, but bring
accounts, sync, subscriptions, and layers of settings with them. Others put a
heavy window in the middle of the work.

I wanted a more direct tool: keep track of what was recently copied on this Mac,
appear quickly, work well from the keyboard, require no account, and send no
clipboard data elsewhere. Edge Pasteboard is still young, but it is first and
foremost a small utility I want to use every day, not a showcase built to collect
features.

## What it can do

- Records text, code, links, images, and files, and detects their content type
- Opens the history tray from the bottom, top, left, or right edge of the screen
- Searches history and filters items by content type
- Supports selection and pasting with arrow keys, Return, and number shortcuts
- Pins frequently used items; pinned items ignore age and count limits
- Lets you set retention time and item count; defaults are 30 days and 200 recent items
- Offers optional auto-paste; without Accessibility permission it still restores an item to the system clipboard
- Can launch at login, pause recording at any time, and clear all history in one step
- Checks Gitee Releases manually from the menu bar, then installs and relaunches after confirmation
- Provides its full interface in Simplified Chinese, English, Traditional Chinese (Hong Kong), and Traditional Chinese (Taiwan); it follows the macOS system or per-app language setting and falls back to Simplified Chinese for unsupported languages
- Uses native Liquid Glass on macOS 26 and system blur materials on earlier releases

![Edge Pasteboard side tray](Documentation/Images/tray-side.png)

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| `⇧⌘V` | Show or hide the clipboard tray |
| `←` / `→` | Move between items |
| `Return` | Restore the selected item; auto-paste when Accessibility permission is enabled |
| `⌥Return` | Paste as plain text |
| `⌘1` ... `⌘9` | Select one of the first nine items |
| `⌘P` | Pin or unpin the selected item |
| `Delete` | Delete the selected item |
| `Esc` | Dismiss the tray |

## Privacy and data

Edge Pasteboard has no account, cloud sync, or network upload feature. Clipboard
history and images stay on your Mac:

```text
~/Library/Application Support/EdgePasteboard/
```

The history file is versioned and includes a previous-version backup and
quarantine recovery for damaged data. Images are deduplicated by content hash,
with limits of 32 MiB / 80 million pixels per image and 512 MiB for all stored
image history. Deleting, clearing, or automatically expiring a record also
removes its associated image file.

macOS clipboard permission is used to build history. Accessibility permission
is required only when you explicitly enable Auto Paste. You can pause recording
from the menu bar or clear all history whenever you choose.

## Build from source

You need macOS, Xcode 26 (or another Swift 6.2-compatible toolchain), and Apple
Command Line Tools.

```bash
git clone https://gitee.com/beyondego/EdgePasteboard.git
cd EdgePasteboard
swift test
./build_app.sh
open dist/EdgePasteboard.app
```

The app is written in Swift and AppKit. In-app updates use a pinned Sparkle 2
release. See [VERIFICATION.md](Documentation/VERIFICATION.md) for release build,
test, and installer checks, and [ARCHITECTURE.md](Documentation/ARCHITECTURE.md)
for the module structure.

## Package a release

Maintainers can run:

```bash
MARKETING_VERSION=0.2.2 \
CURRENT_PROJECT_VERSION=8 \
UPDATE_APPCAST=1 \
Scripts/build_dmg.sh
```

The script performs a Release build, signs nested code, creates and mounts the
DMG for a self-check, and generates a DMG, an OTA ZIP, and both `.sha256` files
under `dist/` for upload to Gitee Release Assets. `UPDATE_APPCAST=1` also uses
the EdDSA private key in the keychain to update `appcast.xml` at the repository
root. See [UPDATES.md](Documentation/UPDATES.md) for the full release order and
key backup requirements.

After configuring Developer ID and notarization credentials, build a package
suitable for public distribution with:

```bash
NOTARYTOOL_PROFILE=EdgePasteboard-Notary Scripts/build_dmg.sh
```

See [SIGNING.md](SIGNING.md) for code signing, notarization, and the boundaries
of a future separate App Store target.

## Feedback and contributions

The project prioritizes making the core experience dependable before expanding
its feature set. Bugs, improvement ideas, and contributions are welcome in
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues). Reproduction
steps, the macOS version, and screenshots are usually the most useful details.
Pull Requests are welcome too; please read [CONTRIBUTING.md](CONTRIBUTING.md) and
run `swift test` before submitting. Report security issues privately as
described in [SECURITY.md](SECURITY.md).

## License

Edge Pasteboard is released under the [MIT License](LICENSE). You may use,
modify, and distribute the code, including in commercial projects, as long as
the original copyright and license notice are retained.
