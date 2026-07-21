# Edge Pasteboard v1.0.0

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.zh-TW.md)

This is the first public release of Edge Pasteboard. It is a native,
lightweight macOS clipboard history utility that keeps recent copies on this
Mac, appears quickly, works well from the keyboard, and requires no account.

## This release

- Supports history for text, code, links, images, and files, with automatic content classification.
- Opens from the edge of the screen with search, type filters, keyboard selection, pinning, and retention policies.
- Includes optional automatic paste, launch at login, pause recording, local image storage, and cleanup.
- Uses the native macOS Liquid Glass menu and supports Simplified Chinese, English, Traditional Chinese (Hong Kong), and Traditional Chinese (Taiwan).
- Provides manual updates from Gitee Releases, verified with EdDSA and installed through Sparkle.

## Download

For a first-time installation, download these assets from this Release:

- `EdgePasteboard-1.0.0-macOS.dmg`
- `EdgePasteboard-1.0.0-macOS.dmg.sha256`

Place both files in the same directory and verify the installer in Terminal:

```bash
shasum -a 256 -c EdgePasteboard-1.0.0-macOS.dmg.sha256
```

`EdgePasteboard-1.0.0-macOS.zip` and its `.sha256` file are used by the in-app
updater. You do not need to download or extract them for a normal installation.

## Install or upgrade

For a first-time installation, open the DMG and drag the app into Applications.
If v0.2.2 is already installed, choose Check for Updates... from the menu bar.
After confirmation, Sparkle downloads, replaces, and relaunches the app while
preserving clipboard history and settings.

The installer is not signed with an Apple Developer ID or notarized. If macOS
blocks it on first launch, right-click the app and choose Open. If it is still
blocked, open System Settings > Privacy & Security and choose Open Anyway.

The test build uses ad-hoc code signing, so macOS may ask you to grant clipboard
or Accessibility permission again after an update. If Automatic Paste is not
available, remove the old entry under System Settings > Privacy & Security >
Accessibility, add `/Applications/EdgePasteboard.app` again, and enable it.

## System requirements

- macOS 14 or later
- macOS 26 uses native system Liquid Glass; earlier releases use their corresponding native menu appearance

Report problems and suggestions in
[GitHub Issues](https://github.com/Lintao-LIU/EdgePasteboard/issues) or
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues).
