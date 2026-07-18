# Edge Pasteboard v0.2.2

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.zh-TW.md)

This release makes the menu bar feel more like a native macOS tool. It keeps
the system Liquid Glass presentation, removes repetitive wording, and makes
everyday settings easier to find and confirm.

## What's new

- Keeps the native macOS Liquid Glass menu, including system handling for appearance, reduced transparency, and increased contrast.
- Regroups the menu around primary actions, preferences, and help so common commands are easier to find.
- Uses stable titles for clipboard recording, automatic paste, sound effects, and launch at login, with native checkmarks showing their current state.
- Moves Clear History... into the History submenu, away from help and update commands.
- Refreshes permissions, launch-at-login, and other dynamic states whenever the menu opens.
- Uses native single-selection behavior for language, dock position, history retention, and item limits.

## Download

For a first-time installation, download these assets from this Release:

- `EdgePasteboard-0.2.2-macOS.dmg`
- `EdgePasteboard-0.2.2-macOS.dmg.sha256`

Place both files in the same directory and verify the installer in Terminal:

```bash
shasum -a 256 -c EdgePasteboard-0.2.2-macOS.dmg.sha256
```

`EdgePasteboard-0.2.2-macOS.zip` is used by the in-app updater. You do not need
to download or extract it for a normal installation.

## Install or upgrade

For a first-time installation, open the DMG and drag the app into Applications.
If v0.2.1 is already installed, choose Check for Updates... from the menu bar.
After confirmation, Sparkle downloads, replaces, and relaunches the app while
preserving clipboard history and settings.

The current public test build is not signed with an Apple Developer ID or
notarized. If macOS blocks it on first launch, right-click the app and choose
Open. If it is still blocked, open System Settings > Privacy & Security and
choose Open Anyway.

The test build uses ad-hoc code signing, so macOS may ask you to grant clipboard
or Accessibility permission again after an update. If Automatic Paste is not
available, remove the old entry under System Settings > Privacy & Security >
Accessibility, add `/Applications/EdgePasteboard.app` again, and enable it.

## System requirements

- macOS 14 or later
- macOS 26 uses native system Liquid Glass; earlier releases use their corresponding native menu appearance

Report problems and suggestions in
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues).
