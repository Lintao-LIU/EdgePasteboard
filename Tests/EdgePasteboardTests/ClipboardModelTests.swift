import AppKit
import XCTest
@testable import EdgePasteboard

final class ClipboardModelTests: XCTestCase {
    func testClipboardKindsHaveStablePresentationMetadata() {
        XCTAssertEqual(ClipboardKind.allCases.map(\.rawValue), [
            "text", "code", "link", "image", "file"
        ])
        XCTAssertEqual(ClipboardKind.code.symbolName, "chevron.left.forwardslash.chevron.right")
        XCTAssertEqual(ClipboardKind.file.title, "文件")
    }

    func testDemoContentIncludesDeterministicClipboardKinds() {
        let items = DemoContent.items(now: Date(timeIntervalSince1970: 1_700_000_000))

        XCTAssertFalse(items.isEmpty)
        XCTAssertEqual(items.first?.title, "随时找回刚刚复制的内容")
        XCTAssertTrue(items.contains(where: { $0.kind == .file }))
        XCTAssertTrue(items.contains(where: { $0.kind == .image }))
        XCTAssertTrue(items.contains(where: \.isPinned))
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
        let items = DemoContent.items(now: Date(timeIntervalSince1970: 1_700_000_000))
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
        let items = DemoContent.items(now: Date(timeIntervalSince1970: 1_700_000_000))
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
        XCTAssertTrue(buttonTitles.contains("暂不启用"))

        permissionGranted = true
        controller.refreshIfVisible()

        views = controller.window?.contentView.map(descendants) ?? []
        let labels = views.compactMap { ($0 as? NSTextField)?.stringValue }
        buttonTitles = views.compactMap { ($0 as? NSButton)?.title }

        XCTAssertTrue(labels.contains("✓ 已授权，自动粘贴已启用。"))
        XCTAssertTrue(buttonTitles.contains("继续"))
        XCTAssertFalse(buttonTitles.contains("暂不启用"))
    }

    @MainActor
    private func descendants(of view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(descendants)
    }
}
