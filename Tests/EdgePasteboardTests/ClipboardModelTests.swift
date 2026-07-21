import AppKit
import XCTest
@testable import EdgePasteboard

final class ClipboardModelTests: XCTestCase {
    func testAutomaticPasteAuthorizationAcceptsEitherSystemPermission() {
        XCTAssertTrue(AutomaticPasteAuthorization.isGranted(
            postEventAccess: { true },
            accessibilityAccess: { false }
        ))
        XCTAssertTrue(AutomaticPasteAuthorization.isGranted(
            postEventAccess: { false },
            accessibilityAccess: { true }
        ))
        XCTAssertFalse(AutomaticPasteAuthorization.isGranted(
            postEventAccess: { false },
            accessibilityAccess: { false }
        ))
    }

    func testClipboardKindsHaveStablePresentationMetadata() {
        XCTAssertEqual(ClipboardKind.allCases.map(\.rawValue), [
            "text", "code", "link", "image", "file"
        ])
        XCTAssertEqual(ClipboardKind.code.symbolName, "chevron.left.forwardslash.chevron.right")
        XCTAssertEqual(ClipboardKind.file.title, L10n.text("clipboard.kind.file"))
    }

    func testSupportedLocalizationsResolveAndUnsupportedLanguageFallsBack() {
        let expected: [String: String] = [
            "en": "Check for Updates…",
            "zh-Hans": "检查更新…",
            "zh-HK": "檢查更新…",
            "zh-TW": "檢查更新…"
        ]

        for (language, value) in expected {
            XCTAssertEqual(
                L10n.text("menu.check-for-updates", language: language),
                value,
                "Unexpected translation for \(language)"
            )
        }
        XCTAssertEqual(
            L10n.text("menu.check-for-updates", language: "fr"),
            expected["zh-Hans"]
        )
    }

    func testLanguagePreferencePersistsAndSynchronizesAppleLanguages() throws {
        let suiteName = "EdgePasteboardTests.AppLanguage.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(
            AppLanguageSettings.selectedLanguage(in: defaults, domainName: suiteName),
            .system
        )

        AppLanguageSettings.setLanguage(.english, in: defaults)
        XCTAssertEqual(
            AppLanguageSettings.selectedLanguage(in: defaults, domainName: suiteName),
            .english
        )
        XCTAssertEqual(defaults.stringArray(forKey: "AppleLanguages"), ["en"])

        AppLanguageSettings.setLanguage(.traditionalChineseHongKong, in: defaults)
        XCTAssertEqual(
            AppLanguageSettings.selectedLanguage(in: defaults, domainName: suiteName),
            .traditionalChineseHongKong
        )
        XCTAssertEqual(defaults.stringArray(forKey: "AppleLanguages"), ["zh-HK"])

        defaults.set(["zh-Hant-TW"], forKey: AppLanguageSettings.appleLanguagesKey)
        XCTAssertEqual(
            AppLanguageSettings.selectedLanguage(in: defaults, domainName: suiteName),
            .traditionalChineseTaiwan
        )

        AppLanguageSettings.setLanguage(.system, in: defaults)
        XCTAssertEqual(
            AppLanguageSettings.selectedLanguage(in: defaults, domainName: suiteName),
            .system
        )
        XCTAssertNil(
            defaults.persistentDomain(forName: suiteName)?[AppLanguageSettings.appleLanguagesKey]
        )
    }

    @MainActor
    func testLanguageMenuContainsEveryLanguageAndMarksSelection() throws {
        let delegate = AppDelegate()
        delegate.configureStatusItem()
        defer {
            if let statusItem = delegate.statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
            }
        }
        let rootMenu = try XCTUnwrap(delegate.statusItem?.menu)
        let languageRoot = try XCTUnwrap(
            rootMenu.items.first { $0.title == L10n.text("menu.language") }
        )
        let menu = try XCTUnwrap(languageRoot.submenu)
        delegate.updateLanguageMenu(.traditionalChineseTaiwan)

        XCTAssertEqual(menu.selectionMode, .selectOne)
        XCTAssertEqual(menu.items.count, AppLanguagePreference.allCases.count)
        XCTAssertEqual(
            menu.items.compactMap { $0.representedObject as? String },
            AppLanguagePreference.allCases.map(\.rawValue)
        )
        XCTAssertEqual(
            menu.items.filter { $0.state == .on }.first?.representedObject as? String,
            AppLanguagePreference.traditionalChineseTaiwan.rawValue
        )
        XCTAssertTrue(menu.items.allSatisfy { $0.target === delegate })
        XCTAssertTrue(menu.items.allSatisfy { $0.action == #selector(AppDelegate.changeLanguage(_:)) })
    }

    @MainActor
    func testStatusMenuKeepsNativeGlassPresentationAndClearHierarchy() throws {
        let delegate = AppDelegate()
        delegate.configureStatusItem()
        defer {
            if delegate.monitor.isPaused {
                delegate.togglePause()
            }
            if let statusItem = delegate.statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
            }
        }

        let rootMenu = try XCTUnwrap(delegate.statusItem?.menu)
        XCTAssertEqual(rootMenu.presentationStyle, .regular)
        XCTAssertTrue(rootMenu.delegate === delegate)
        XCTAssertTrue(rootMenu.items.allSatisfy { $0.view == nil })
        XCTAssertEqual(rootMenu.items.filter(\.isSeparatorItem).count, 4)

        XCTAssertFalse(rootMenu.items.contains {
            $0.title == L10n.text("menu.clear-history")
        })
        let historyRoot = try XCTUnwrap(rootMenu.items.first {
            $0.title == L10n.text("menu.history")
        })
        let historyMenu = try XCTUnwrap(historyRoot.submenu)
        XCTAssertEqual(historyMenu.items.filter(\.isSeparatorItem).count, 1)
        XCTAssertTrue(historyMenu.items.contains {
            $0.title == L10n.text("menu.clear-history")
        })
        XCTAssertEqual(historyMenu.items[0].submenu?.selectionMode, .selectOne)
        XCTAssertEqual(historyMenu.items[1].submenu?.selectionMode, .selectOne)
        XCTAssertEqual(historyMenu.items[0].submenu?.items.filter { $0.state == .on }.count, 1)
        XCTAssertEqual(historyMenu.items[1].submenu?.items.filter { $0.state == .on }.count, 1)

        let positionRoot = try XCTUnwrap(rootMenu.items.first {
            $0.title == L10n.text("menu.dock-position")
        })
        XCTAssertEqual(positionRoot.submenu?.selectionMode, .selectOne)
        XCTAssertEqual(positionRoot.submenu?.items.filter { $0.state == .on }.count, 1)

        let recordingItem = try XCTUnwrap(delegate.recordingItem)
        XCTAssertEqual(recordingItem.title, L10n.text("menu.record-clipboard-history"))
        XCTAssertEqual(recordingItem.state, .on)
        delegate.togglePause()
        XCTAssertEqual(recordingItem.title, L10n.text("menu.record-clipboard-history"))
        XCTAssertEqual(recordingItem.state, .off)

        XCTAssertEqual(delegate.pasteboardAccessItem?.state, .off)
        XCTAssertEqual(delegate.operationSoundsItem?.title, L10n.text("menu.operation-sounds"))
    }

    @MainActor
    func testSideToolbarFitsNarrowPanelWithoutOverlappingControls() {
        let controller = ClipboardTrayViewController()
        controller.loadView()
        controller.view.frame = NSRect(x: 0, y: 0, width: 320, height: 500)
        controller.setPosition(.left)
        controller.view.layoutSubtreeIfNeeded()

        let toolbar = controller.view.subviews.compactMap { $0 as? NSStackView }.first
        let visibleControls = toolbar?.arrangedSubviews.filter { !$0.isHidden } ?? []
        XCTAssertEqual(visibleControls.count, 4)

        for (left, right) in zip(visibleControls, visibleControls.dropFirst()) {
            XCTAssertLessThanOrEqual(left.frame.maxX, right.frame.minX)
        }
        XCTAssertGreaterThanOrEqual(visibleControls.first?.frame.minX ?? -1, 0)
        XCTAssertLessThanOrEqual(
            visibleControls.last?.frame.maxX ?? .greatestFiniteMagnitude,
            toolbar?.bounds.maxX ?? 0
        )
    }

    func testClassifierRecognizesLinkCodeAndText() {
        XCTAssertEqual(
            ClipboardClassifier.kind(for: "https://developer.apple.com/design/"),
            .link
        )
        XCTAssertEqual(
            ClipboardClassifier.kind(for: "import AppKit\nstruct Card {\n    let title: String\n}"),
            .code
        )
        XCTAssertEqual(ClipboardClassifier.kind(for: "随时找回刚刚复制的内容"), .text)
    }

    func testClipboardItemDecodesLegacyPayloadWithoutBookmark() throws {
        let legacyJSON = """
        {
          "id": "00000000-0000-0000-0000-000000000001",
          "kind": "file",
          "title": "Legacy.txt",
          "content": "/Users/Shared/Legacy.txt",
          "sourceApplication": "Finder",
          "sourceBundleIdentifier": "com.apple.finder",
          "createdAt": 0,
          "imagePNGData": null,
          "filePath": "/Users/Shared/Legacy.txt",
          "isPinned": false
        }
        """

        let item = try JSONDecoder().decode(ClipboardItem.self, from: Data(legacyJSON.utf8))

        XCTAssertEqual(item.displayTitle, "Legacy.txt")
        XCTAssertNil(item.fileBookmarkData)
        XCTAssertFalse(item.isPinned)
    }

    func testHistoryPreferencesUsePrivacyConsciousDefaultsAndPersistChoices() throws {
        let suiteName = "EdgePasteboardTests.HistoryPreferences.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(HistoryPreferences.retention(in: defaults), .thirtyDays)
        XCTAssertEqual(HistoryPreferences.displayLimit(in: defaults), .twoHundred)

        HistoryPreferences.setRetention(.sevenDays, in: defaults)
        HistoryPreferences.setDisplayLimit(.fifty, in: defaults)

        XCTAssertEqual(HistoryPreferences.retention(in: defaults), .sevenDays)
        XCTAssertEqual(HistoryPreferences.displayLimit(in: defaults), .fifty)
    }

    func testHistoryPolicyExpiresAndLimitsUnpinnedItemsButPreservesPinnedItems() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let pinnedOld = makeTextItem(
            content: "置顶",
            createdAt: now.addingTimeInterval(-90 * 86_400),
            isPinned: true
        )
        let expired = makeTextItem(
            content: "已过期",
            createdAt: now.addingTimeInterval(-31 * 86_400)
        )
        let recent = (0..<80).map { index in
            makeTextItem(
                content: "记录 \(index)",
                createdAt: now.addingTimeInterval(TimeInterval(-index))
            )
        }

        let filtered = HistoryPolicy.applying(
            to: [expired, pinnedOld] + recent,
            retention: .thirtyDays,
            displayLimit: .fifty,
            now: now
        )

        XCTAssertEqual(filtered.count, 51)
        XCTAssertEqual(filtered.first?.id, pinnedOld.id)
        XCTAssertFalse(filtered.contains(where: { $0.id == expired.id }))
        XCTAssertEqual(filtered.filter { !$0.isPinned }.count, 50)
    }

    func testImageStorageDeduplicatesByContentAndUsesPrivatePermissions() throws {
        let directory = temporaryDirectory(named: "ImageDedup")
        defer { try? FileManager.default.removeItem(at: directory) }
        let payload = try makePNGData(width: 12, height: 9)

        let first = ClipboardImageStorage.store(payload, at: directory)
        let second = ClipboardImageStorage.store(payload, at: directory)
        let firstReference = try XCTUnwrap(first.reference)
        let secondReference = try XCTUnwrap(second.reference)

        XCTAssertEqual(firstReference.fileName, secondReference.fileName)
        XCTAssertEqual(firstReference.contentHash, secondReference.contentHash)
        XCTAssertEqual(firstReference.byteCount, payload.count)
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertEqual(files.count, 1)
        let attributes = try FileManager.default.attributesOfItem(
            atPath: directory.appendingPathComponent(firstReference.fileName).path
        )
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)
    }

    func testImageStorageRejectsOversizedPayloadBeforeWriting() {
        let directory = temporaryDirectory(named: "OversizedImage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let payload = Data(count: ClipboardImageStorage.maximumSingleImageBytes + 1)

        let result = ClipboardImageStorage.store(payload, at: directory)

        XCTAssertNil(result.reference)
        XCTAssertEqual(result.failure, .tooLarge)
    }

    func testImageStorageEvictsLeastRecentlyUsedUnprotectedPayload() throws {
        let directory = temporaryDirectory(named: "ImageQuota")
        defer { try? FileManager.default.removeItem(at: directory) }
        let firstPayload = try makePNGData(width: 11, height: 7)
        let secondPayload = try makePNGData(width: 13, height: 8)
        let limit = firstPayload.count + secondPayload.count - 1
        let first = ClipboardImageStorage.store(
            firstPayload,
            at: directory,
            storageLimitBytes: limit
        )
        let firstReference = try XCTUnwrap(first.reference)

        let second = ClipboardImageStorage.store(
            secondPayload,
            at: directory,
            storageLimitBytes: limit
        )

        XCTAssertNotNil(second.reference)
        XCTAssertTrue(second.evictedFileNames.contains(firstReference.fileName))
        XCTAssertFalse(ClipboardImageStorage.fileExists(firstReference.fileName, at: directory))
    }

    func testHistoryStoreWritesVersionedEnvelopeAndRestoresBackup() throws {
        let directory = temporaryDirectory(named: "HistoryBackup")
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HistoryStore(directoryURL: directory)
        let first = makeTextItem(content: "第一版", createdAt: Date(timeIntervalSince1970: 10))
        let second = makeTextItem(content: "第二版", createdAt: Date(timeIntervalSince1970: 20))

        store.save([first])
        store.flush()
        store.save([second])
        store.flush()

        let historyURL = directory.appendingPathComponent("history.json")
        let backupURL = directory.appendingPathComponent("history.backup.json")
        let encoded = try Data(contentsOf: historyURL)
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: encoded) as? [String: Any]
        )
        XCTAssertEqual(object["schemaVersion"] as? Int, 2)
        let directoryMode = try FileManager.default.attributesOfItem(atPath: directory.path)
        let historyMode = try FileManager.default.attributesOfItem(atPath: historyURL.path)
        let backupMode = try FileManager.default.attributesOfItem(atPath: backupURL.path)
        XCTAssertEqual((directoryMode[.posixPermissions] as? NSNumber)?.intValue, 0o700)
        XCTAssertEqual((historyMode[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        XCTAssertEqual((backupMode[.posixPermissions] as? NSNumber)?.intValue, 0o600)

        try Data("broken".utf8).write(to: historyURL, options: .atomic)
        let recovered = store.loadResult()

        XCTAssertEqual(recovered.recoveryStatus, .restoredBackup)
        XCTAssertEqual(recovered.items.map(\.content), ["第一版"])
        let quarantined = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasPrefix("history-corrupt-") }
        XCTAssertEqual(quarantined.count, 1)
    }

    func testHistoryStoreMigratesLegacyArrayWithoutLosingItems() throws {
        let directory = temporaryDirectory(named: "HistoryMigration")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let legacyItem = makeTextItem(content: "旧历史", createdAt: Date(timeIntervalSince1970: 30))
        let legacyData = try JSONEncoder().encode([legacyItem])
        let historyURL = directory.appendingPathComponent("history.json")
        try legacyData.write(to: historyURL, options: .atomic)

        let store = HistoryStore(directoryURL: directory)
        let loaded = store.loadResult()

        XCTAssertNil(loaded.recoveryStatus)
        XCTAssertEqual(loaded.items.map(\.content), ["旧历史"])
        let migratedObject = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(contentsOf: historyURL)) as? [String: Any]
        )
        XCTAssertEqual(migratedObject["schemaVersion"] as? Int, 2)
    }

    func testHistoryStoreQuarantinesUnrecoverableHistoryAndImages() throws {
        let directory = temporaryDirectory(named: "HistoryCorruption")
        let imageDirectory = directory.appendingPathComponent("Images", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: imageDirectory, withIntermediateDirectories: true)
        try Data("broken".utf8).write(
            to: directory.appendingPathComponent("history.json"),
            options: .atomic
        )
        try Data([1, 2, 3]).write(to: imageDirectory.appendingPathComponent("orphan.png"))

        let result = HistoryStore(directoryURL: directory).loadResult()
        let contents = try FileManager.default.contentsOfDirectory(atPath: directory.path)

        XCTAssertEqual(result.recoveryStatus, .startedEmptyAfterCorruption)
        XCTAssertTrue(result.items.isEmpty)
        XCTAssertTrue(contents.contains(where: { $0.hasPrefix("history-corrupt-") }))
        XCTAssertTrue(contents.contains(where: { $0.hasPrefix("Images-corrupt-") }))
        XCTAssertTrue(FileManager.default.fileExists(atPath: imageDirectory.path))
    }

    func testImageFileKeepsFileSemanticsAndGeneratesPreview() throws {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 8,
            pixelsHigh: 6,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bitmapFormat: [],
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("EdgePasteboardPreview-\(UUID().uuidString).png")
        try data.write(to: url, options: .atomic)
        defer { try? FileManager.default.removeItem(at: url) }

        let item = ClipboardItem(
            id: UUID(),
            kind: .file,
            title: url.lastPathComponent,
            content: url.lastPathComponent,
            sourceApplication: "Finder",
            sourceBundleIdentifier: "com.apple.finder",
            createdAt: Date(),
            imagePNGData: nil,
            filePath: url.path,
            isPinned: false
        )

        XCTAssertEqual(item.kind, .file)
        XCTAssertTrue(item.isPreviewableImageFile)
        let thumbnail = ClipboardImagePreviewLoader.thumbnail(for: item, maximumPixelSize: 64)
        XCTAssertEqual(thumbnail?.width, 8)
        XCTAssertEqual(thumbnail?.height, 6)
    }

    @MainActor
    func testClipboardCardHasNoGradientShadowOverlay() {
        let card = ClipboardCardItem()
        _ = card.view

        XCTAssertFalse(descendants(of: card.view).contains { $0.layer is CAGradientLayer })
    }

    @MainActor
    func testTextCardUsesFourLineTruncatedPreview() throws {
        let content = "一段足够长的纯文本内容，用于确认剪贴板卡片会充分利用正文区域，" +
            "而不是只显示第一行并在卡片下半部分留下大块空白。"
        let item = ClipboardItem(
            id: UUID(),
            kind: .text,
            title: content,
            content: content,
            sourceApplication: "Tests",
            sourceBundleIdentifier: nil,
            createdAt: Date(),
            imagePNGData: nil,
            filePath: nil,
            isPinned: false
        )
        let card = ClipboardCardItem()
        card.view.frame = NSRect(x: 0, y: 0, width: 244, height: 120)
        card.configure(with: item, shortcut: 1)
        card.view.layoutSubtreeIfNeeded()

        let label = try XCTUnwrap(descendants(of: card.view)
            .compactMap { $0 as? NSTextField }
            .first { $0.stringValue == content })
        XCTAssertEqual(label.maximumNumberOfLines, 4)
        XCTAssertEqual(label.lineBreakMode, .byWordWrapping)
        XCTAssertTrue(label.cell?.wraps == true)
        XCTAssertTrue(label.cell?.truncatesLastVisibleLine == true)
    }

    @MainActor
    func testTextCardPreviewDoesNotEnterTextInteractionMode() throws {
        let content = "一段很长的文本，用于确认点击正文不会进入文本编辑器或撑开卡片。"
        let item = ClipboardItem(
            id: UUID(),
            kind: .text,
            title: content,
            content: content,
            sourceApplication: "Tests",
            sourceBundleIdentifier: nil,
            createdAt: Date(),
            imagePNGData: nil,
            filePath: nil,
            isPinned: false
        )
        let card = ClipboardCardItem()
        card.view.frame = NSRect(x: 0, y: 0, width: 244, height: 120)
        card.configure(with: item, shortcut: 1)
        card.view.layoutSubtreeIfNeeded()

        let label = try XCTUnwrap(descendants(of: card.view)
            .compactMap { $0 as? NSTextField }
            .first { $0.stringValue == content })
        XCTAssertFalse(label.isEditable)
        XCTAssertFalse(label.isSelectable)
        XCTAssertTrue(label.refusesFirstResponder)
        XCTAssertFalse(label.acceptsFirstResponder)
        XCTAssertEqual(label.toolTip, content)
    }

    @MainActor
    func testNativeLiquidGlassUsesLayeredContainerAndCardSurface() throws {
        guard #available(macOS 26.0, *) else { return }

        let wrappedTray = GlassContainerFactory.make(contentView: NSView())
        let container = try XCTUnwrap(descendants(of: wrappedTray)
            .compactMap { $0 as? NSGlassEffectContainerView }
            .first)
        let trayGlass = try XCTUnwrap(descendants(of: container)
            .compactMap { $0 as? NSGlassEffectView }
            .first)
        XCTAssertEqual(container.spacing, 0)
        XCTAssertEqual(trayGlass.style, .clear)

        let card = ClipboardCardItem()
        let cardGlass = try XCTUnwrap(card.view as? NSGlassEffectView)
        XCTAssertEqual(cardGlass.style, .regular)
        XCTAssertNil(cardGlass.tintColor)

        card.isSelected = true
        XCTAssertNotNil(cardGlass.tintColor)
    }

    @MainActor
    func testCardSingleClickSelectsAndDoubleClickActivatesClickedItem() throws {
        let controller = ClipboardTrayViewController()
        _ = controller.view
        let items = makeTrayItems()
        var activatedItem: ClipboardItem?
        controller.onActivateItem = { item, _ in activatedItem = item }
        controller.update(items: items)

        let collectionView = try XCTUnwrap(
            descendants(of: controller.view).compactMap { $0 as? ClipboardCollectionView }.first
        )
        XCTAssertTrue(collectionView.acceptsFirstMouse(for: nil))

        let secondItem = IndexPath(item: 1, section: 0)
        collectionView.handleClick(at: secondItem, clickCount: 1)
        XCTAssertNil(activatedItem)

        collectionView.handleClick(at: secondItem, clickCount: 2)
        XCTAssertEqual(activatedItem?.id, items[1].id)
    }

    @MainActor
    func testPanelRecognizesInsideClickFromAuxiliaryEventWindow() {
        let panel = NSPanel(
            contentRect: NSRect(x: 100, y: 100, width: 400, height: 180),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let auxiliaryWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 20, height: 20),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        XCTAssertTrue(ClipboardPanelController.isPanelInteraction(
            eventWindow: auxiliaryWindow,
            panel: panel,
            screenLocation: NSPoint(x: 220, y: 150)
        ))
        XCTAssertFalse(ClipboardPanelController.isPanelInteraction(
            eventWindow: auxiliaryWindow,
            panel: panel,
            screenLocation: NSPoint(x: 40, y: 40)
        ))
    }

    @MainActor
    func testClipboardPanelUsesActivatingWindowStyle() {
        XCTAssertTrue(ClipboardPanel.interactiveStyleMask.contains(.borderless))
        XCTAssertFalse(ClipboardPanel.interactiveStyleMask.contains(.nonactivatingPanel))
    }

    @MainActor
    func testImageRestoreLoadsPayloadAndCompletes() async {
        let pasteboard = NSPasteboard(
            name: NSPasteboard.Name("EdgePasteboardTests.\(UUID().uuidString)")
        )
        let monitor = ClipboardMonitor(pasteboard: pasteboard)
        let payload = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])
        let item = ClipboardItem(
            id: UUID(),
            kind: .image,
            title: "测试图片",
            content: "图片",
            sourceApplication: "Tests",
            sourceBundleIdentifier: nil,
            createdAt: Date(),
            imagePNGData: payload,
            filePath: nil,
            isPinned: false
        )

        await withCheckedContinuation { continuation in
            monitor.restore(item, plainText: false) {
                continuation.resume()
            }
        }

        XCTAssertEqual(pasteboard.data(forType: .png), payload)
    }

    @MainActor
    func testReturnActivationUsesTheSelectedClipboardItem() {
        let controller = ClipboardTrayViewController()
        _ = controller.view
        let items = makeTrayItems()
        var activatedItem: ClipboardItem?
        var requestedPlainText = true
        controller.onActivateItem = { item, plainText in
            activatedItem = item
            requestedPlainText = plainText
        }

        controller.update(items: items)
        controller.activateSelected(plainText: false)

        XCTAssertEqual(activatedItem?.id, items[0].id)
        XCTAssertFalse(requestedPlainText)
    }

    @MainActor
    func testEveryPresentationResetsSelectionToNewestItem() {
        let controller = ClipboardTrayViewController()
        _ = controller.view
        let items = makeTrayItems()
        var activatedItem: ClipboardItem?
        controller.onActivateItem = { item, _ in activatedItem = item }

        controller.update(items: items)
        let searchField = descendants(of: controller.view)
            .compactMap { $0 as? NSSearchField }
            .first
        searchField?.stringValue = "Safari"
        controller.controlTextDidChange(Notification(
            name: NSControl.textDidChangeNotification,
            object: searchField
        ))
        controller.selectNext(delta: 1)
        controller.activateSelected(plainText: false)
        XCTAssertEqual(activatedItem?.id, items[2].id)

        controller.resetForPresentation()
        controller.activateSelected(plainText: false)
        XCTAssertEqual(searchField?.stringValue, "Safari")
        XCTAssertEqual(activatedItem?.id, items[0].id)
    }

    @MainActor
    func testCopyAndPasteSystemSoundsAreAvailable() {
        XCTAssertTrue(ClipboardSoundPlayer.requiredSystemSoundsAreAvailable)
    }

    @MainActor
    func testAutomaticPasteOnboardingRefreshesToCheckedStateWithoutSkip() {
        let controller = OnboardingWindowController()
        var permissionGranted = false
        controller.automaticPasteAvailable = { permissionGranted }
        controller.automaticPasteEnabled = { true }

        controller.show(step: 2)
        defer { controller.window?.close() }

        var views = controller.window?.contentView.map(descendants) ?? []
        var buttonTitles = views.compactMap { ($0 as? NSButton)?.title }
        XCTAssertTrue(buttonTitles.contains(L10n.text("onboarding.automatic-paste.not-now")))

        permissionGranted = true
        controller.refreshIfVisible()

        views = controller.window?.contentView.map(descendants) ?? []
        let labels = views.compactMap { ($0 as? NSTextField)?.stringValue }
        buttonTitles = views.compactMap { ($0 as? NSButton)?.title }

        XCTAssertTrue(labels.contains(L10n.text("onboarding.automatic-paste.authorized-enabled")))
        XCTAssertTrue(buttonTitles.contains(L10n.text("common.continue")))
        XCTAssertFalse(buttonTitles.contains(L10n.text("onboarding.automatic-paste.not-now")))
    }

    @MainActor
    func testPasteboardOnboardingUsesTheSameCheckedAuthorizationState() {
        let controller = OnboardingWindowController()
        var state = PasteboardAccessState.needsUserAction
        controller.pasteboardState = { state }

        controller.show(step: 1)
        defer { controller.window?.close() }

        state = .available
        controller.refreshIfVisible()

        let views = controller.window?.contentView.map(descendants) ?? []
        let labels = views.compactMap { ($0 as? NSTextField)?.stringValue }
        let buttonTitles = views.compactMap { ($0 as? NSButton)?.title }
        let status = views.first {
            $0.accessibilityIdentifier() == "pasteboardAuthorizationStatus"
        } as? NSTextField

        XCTAssertTrue(labels.contains(L10n.text("onboarding.clipboard-access.authorized")))
        XCTAssertTrue(buttonTitles.contains(L10n.text("common.continue")))
        XCTAssertFalse(buttonTitles.contains(L10n.text("common.set-up-later")))
        XCTAssertEqual(status?.textColor, .systemGreen)
    }

    private func makeTextItem(
        content: String,
        createdAt: Date,
        isPinned: Bool = false
    ) -> ClipboardItem {
        ClipboardItem(
            id: UUID(),
            kind: .text,
            title: content,
            content: content,
            sourceApplication: "Tests",
            sourceBundleIdentifier: nil,
            createdAt: createdAt,
            imagePNGData: nil,
            filePath: nil,
            isPinned: isPinned
        )
    }

    private func makeTrayItems() -> [ClipboardItem] {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        return [
            ClipboardItem(
                id: UUID(), kind: .text, title: "Newest", content: "Newest",
                sourceApplication: "Safari", sourceBundleIdentifier: "com.apple.Safari",
                createdAt: now, imagePNGData: nil, filePath: nil, isPinned: false
            ),
            ClipboardItem(
                id: UUID(), kind: .code, title: "Code", content: "let value = 1",
                sourceApplication: "Xcode", sourceBundleIdentifier: "com.apple.dt.Xcode",
                createdAt: now.addingTimeInterval(-1), imagePNGData: nil,
                filePath: nil, isPinned: false
            ),
            ClipboardItem(
                id: UUID(), kind: .link, title: "Link", content: "https://example.com",
                sourceApplication: "Safari", sourceBundleIdentifier: "com.apple.Safari",
                createdAt: now.addingTimeInterval(-2), imagePNGData: nil,
                filePath: nil, isPinned: false
            )
        ]
    }

    private func temporaryDirectory(named name: String) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("EdgePasteboardTests-\(name)-\(UUID().uuidString)", isDirectory: true)
    }

    private func makePNGData(width: Int, height: Int) throws -> Data {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bitmapFormat: [],
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
    }

    @MainActor
    private func descendants(of view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(descendants)
    }
}
