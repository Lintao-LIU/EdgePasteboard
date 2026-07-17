# Edge Pasteboard v0.2.0

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.zh-TW.md)

This release makes the entire Edge Pasteboard interface available in the
language you are comfortable using. Menus, first-run guidance, the clipboard
panel, search and filters, time and count labels, permission prompts, and error
messages are now localized.

## What's new

- Added complete interface support for Simplified Chinese, English, Traditional Chinese (Hong Kong), and Traditional Chinese (Taiwan).
- Follows the macOS system or per-app language setting and falls back to Simplified Chinese for unsupported languages.
- Added the same four languages to the README and changelog, with language navigation at the top of each document.
- Localized Check for Updates... and its related messages while keeping all Gitee access user-initiated.
- Continues to verify updates with EdDSA and install them through Sparkle, with background checks and silent updates disabled.

## Download

For a first-time installation, download these assets from this Release:

- `EdgePasteboard-0.2.0-macOS.dmg`
- `EdgePasteboard-0.2.0-macOS.dmg.sha256`

Place both files in the same directory and verify the installer in Terminal:

```bash
shasum -a 256 -c EdgePasteboard-0.2.0-macOS.dmg.sha256
```

`EdgePasteboard-0.2.0-macOS.zip` is used by the in-app updater. You do not need
to download or extract it for a normal installation.

## Install or upgrade

For a first-time installation, open the DMG and drag the app into Applications.
If v0.1.4 is already installed, choose Check for Updates... from the menu bar.
After confirmation, Sparkle downloads, replaces, and relaunches the app while
preserving clipboard history and settings.

v0.1.3 and earlier do not include the in-app updater. Download the DMG from this
Release and replace the old app manually.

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
