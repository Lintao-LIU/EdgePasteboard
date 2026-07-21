# Changelog

[简体中文](CHANGELOG.md) | [English](CHANGELOG.en.md) | [繁體中文（香港）](CHANGELOG.zh-HK.md) | [繁體中文（台灣）](CHANGELOG.zh-TW.md)

This file records user-facing changes in each public Edge Pasteboard release.
Version numbers follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.1] - 2026-07-21

This patch release fixes clipboard card mouse interaction and long-text
preview behavior.

### Fixed

- Fixed the text cursor remaining after the pointer moved over a text preview.
- Fixed text previews capturing mouse events and preventing other cards from being selected.
- Fixed long text entering an interactive state and covering the copy time at the bottom of a card.
- Kept long previews to four lines with the full content available through a tooltip, while preserving a stable card height.

## [1.0.0] - 2026-07-21

The first public release. Edge Pasteboard is a native, lightweight macOS
clipboard history utility with text, code, link, image, and file history;
an edge tray; search and filters; keyboard controls; pinning; local storage;
optional automatic paste; four interface languages; and manual updates from
Gitee.

### Changed

- Uses the native macOS Liquid Glass menu and groups it around primary actions, preferences, and help.
- Uses stable toggle titles with native checkmarks; permission and other dynamic states refresh when the menu opens.
- Uses native single-selection behavior for language, dock position, and history settings; Clear History... lives in the History submenu.

## [0.2.2] - 2026-07-18

### Changed

- The menu bar keeps the native macOS Liquid Glass presentation and is regrouped around primary actions, preferences, and help.
- Toggle items now use stable titles with native checkmarks for state; Clear History now lives in the History submenu.
- Permission, login, and other dynamic states refresh whenever the menu opens; language, dock position, and history settings use single-selection semantics.

## [0.2.1] - 2026-07-18

### Added

- Added a Language submenu to the menu bar with five choices: Follow System, Simplified Chinese, English, Traditional Chinese (Hong Kong), and Traditional Chinese (Taiwan).

### Changed

- Changing the language now relaunches the app automatically and keeps the Sparkle update interface in sync with the selected language.

## [0.2.0] - 2026-07-18

### Added

- Added complete interface support for Simplified Chinese, English, Traditional Chinese (Hong Kong), and Traditional Chinese (Taiwan). The app follows the macOS system or per-app language setting and falls back to Simplified Chinese for unsupported languages.
- Added matching language versions of the README and changelog, with language navigation at the top of each document.

### Changed

- Menus, first-run guidance, the clipboard panel, status messages, and error messages now use the current app language.
- Localized Check for Updates... and its related messages. Updates remain manually initiated, with background checks and silent installation disabled.
- Fixed truncated English dock-position labels and kept the 320 pt side toolbar from overlapping in all four languages.

## [0.1.4] - 2026-07-17

### Added

- Added Check for Updates... to the menu bar, using Sparkle 2 to manually check Gitee, verify and install an update, and relaunch the app.
- Extended the release process with an EdDSA-signed OTA ZIP, SHA-256 files, and a signed appcast.

### Changed

- Background checks and silent updates remain disabled. The app contacts the update source only when the user asks it to.

## [0.1.3] - 2026-07-17

### Fixed

- Changed the tray to a normally activating overlay that explicitly accepts mouse input, preventing card clicks from passing through to the desktop or another app.
- Focus changes inside the panel no longer dismiss it; a single click on a card only changes the selection.

## [0.1.2] - 2026-07-17

### Fixed

- Fixed mouse clicks inside Liquid Glass cards being mistaken for outside clicks and dismissing the tray.
- Cards now use native click-count handling: a single click changes selection, while a double-click or Return pastes.

## [0.1.1] - 2026-07-17

### Improved

- Uses `NSGlassEffectContainerView` on macOS 26 to organize the tray and independent glass card surfaces, improving background color response, card depth, and selection feedback.
- Plain text, link, and code cards now wrap naturally up to four lines and truncate on the final line.
- Restored the system window shadow for the tray; macOS 14 through 25 use the more suitable popover material as a fallback.

### Fixed

- Removed the delay caused by making the double-click gesture wait on a single click, so mouse selection now responds immediately.

## [0.1.0] - 2026-07-17

The first public test release, with history for text, code, links, images, and
files; the edge tray; search and filters; keyboard controls; pinning; retention
policies; local image storage; optional auto-paste; and first-run guidance.

This release also completed the source module split, MIT License, public build
instructions, signing guidance, and release verification documentation.
