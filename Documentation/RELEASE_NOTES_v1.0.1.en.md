# Edge Pasteboard v1.0.1

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.zh-TW.md)

This patch release fixes clipboard card mouse interaction and long-text preview behavior.

## Fixed

- Fixed the text cursor remaining after the pointer moved over a text preview.
- Fixed text previews capturing mouse events and preventing other cards from being selected.
- Fixed long text entering an interactive state and covering the copy time at the bottom of a card.
- Kept long previews to four lines with the full content available through a tooltip, while preserving a stable card height.

## Download

For a first-time installation or a manual upgrade, download:

- `EdgePasteboard-1.0.1-macOS.dmg`
- `EdgePasteboard-1.0.1-macOS.dmg.sha256`

Verify the installer with:

```bash
shasum -a 256 -c EdgePasteboard-1.0.1-macOS.dmg.sha256
```

`EdgePasteboard-1.0.1-macOS.zip` and its `.sha256` file are used by the in-app updater. You do not need to download or extract them for a normal installation.

## Install or upgrade

For a first-time installation, open the DMG and drag the app into Applications. If v1.0.0 is already installed, choose Check for Updates... from the menu bar. Sparkle will download, replace, and relaunch the app while preserving clipboard history and settings.

The installer still uses ad-hoc signing and is not signed with an Apple Developer ID or notarized. If macOS blocks it on first launch, right-click the app and choose Open. If it is still blocked, open System Settings > Privacy & Security and choose Open Anyway. macOS may ask for clipboard or Accessibility permission again after an update.

## System requirements

- macOS 14 or later
- macOS 26 uses native system Liquid Glass; earlier releases use their corresponding native menu appearance
