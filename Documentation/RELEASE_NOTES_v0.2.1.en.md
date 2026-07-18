# Edge Pasteboard v0.2.1

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.zh-TW.md)

This release brings language selection into the app. You no longer need to
change the app language in System Settings; choose it directly from the menu
bar whenever you need to.

## What's new

- Added a Language submenu to the menu bar.
- Added five choices: Follow System, Simplified Chinese, English, Traditional Chinese (Hong Kong), and Traditional Chinese (Taiwan).
- Relaunches the app automatically after a language change so menus, the clipboard panel, and messages update immediately.
- Keeps the Sparkle update interface in sync with the selected language instead of mixing it with the system language during a manual update.
- Updates remain manually initiated from the menu bar, with background checks and silent installation disabled.

## Download

For a first-time installation, download these assets from this Release:

- `EdgePasteboard-0.2.1-macOS.dmg`
- `EdgePasteboard-0.2.1-macOS.dmg.sha256`

Place both files in the same directory and verify the installer in Terminal:

```bash
shasum -a 256 -c EdgePasteboard-0.2.1-macOS.dmg.sha256
```

`EdgePasteboard-0.2.1-macOS.zip` is used by the in-app updater. You do not need
to download or extract it for a normal installation.

## Install or upgrade

For a first-time installation, open the DMG and drag the app into Applications.
If v0.2.0 is already installed, choose Check for Updates... from the menu bar.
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
- Native Liquid Glass requires macOS 26; earlier releases use system blur materials

Report problems and suggestions in
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues).
