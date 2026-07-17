import AppKit
import Foundation

enum PasteboardAccessState: Equatable, Sendable {
    case available
    case needsUserAction
    case denied

    var title: String {
        switch self {
        case .available: "剪贴板访问：已允许"
        case .needsUserAction: "剪贴板访问：需要允许"
        case .denied: "剪贴板访问：已拒绝"
        }
    }

    var detail: String {
        switch self {
        case .available: "复制的内容会仅保存在这台 Mac。"
        case .needsUserAction: "允许后才能自动生成剪贴板历史。"
        case .denied: "请在系统设置中允许剪贴板访问。"
        }
    }
}

private struct ClipboardCaptureContext: Sendable {
    let sourceName: String
    let sourceBundleIdentifier: String?
    let createdAt: Date
}

private enum ClipboardSnapshot: Sendable {
    case file(URL, ClipboardCaptureContext)
    case image(Data, fileExtension: String, ClipboardCaptureContext)
    case text(String, ClipboardCaptureContext)
}

private struct ClipboardCaptureResult: Sendable {
    let item: ClipboardItem?
    let evictedImageFileNames: Set<String>
    let failure: ClipboardImageStoreFailure?
}

@MainActor
final class ClipboardMonitor: NSObject {
    var onItemsChanged: (([ClipboardItem]) -> Void)?
    var onAccessStateChanged: ((PasteboardAccessState) -> Void)?
    var onItemCaptured: ((ClipboardItem) -> Void)?
    var onCaptureRejected: ((String) -> Void)?
    var onHistoryRecovery: ((HistoryRecoveryStatus) -> Void)?
    private(set) var items: [ClipboardItem]
    private(set) var isPaused = false
    private(set) var historyRetention: HistoryRetention
    private(set) var historyDisplayLimit: HistoryDisplayLimit

    private let store: HistoryStore
    private let pasteboard: NSPasteboard
    private var timer: Timer?
    private var historyLoadTask: Task<Void, Never>?
    private var captureTask: Task<Void, Never>?
    private var captureSequence = 0
    private var lastChangeCount: Int
    private var nextHistoryPolicyCleanup = Date().addingTimeInterval(3_600)
    private let usesDemoContent: Bool

    private(set) var accessState: PasteboardAccessState = .needsUserAction

    private func resolvedAccessState() -> PasteboardAccessState {
        guard #available(macOS 15.4, *) else { return .available }
        switch pasteboard.accessBehavior {
        case .alwaysAllow:
            return .available
        case .alwaysDeny:
            return .denied
        case .default, .ask:
            return .needsUserAction
        @unknown default:
            return .needsUserAction
        }
    }

    init(
        pasteboard: NSPasteboard = .general,
        store: HistoryStore = HistoryStore(),
        historyRetention: HistoryRetention = HistoryPreferences.retention(),
        historyDisplayLimit: HistoryDisplayLimit = HistoryPreferences.displayLimit()
    ) {
        self.pasteboard = pasteboard
        self.store = store
        self.historyRetention = historyRetention
        self.historyDisplayLimit = historyDisplayLimit
        usesDemoContent = ProcessInfo.processInfo.environment["EDGE_PASTEBOARD_DEMO"] == "1"
        if usesDemoContent {
            items = DemoContent.items(imageData: Self.makeDemoImageData())
        } else {
            items = []
        }
        lastChangeCount = pasteboard.changeCount
        super.init()
    }

    func start() {
        guard timer == nil else { return }
        let timer = Timer(
            timeInterval: 0.8,
            target: self,
            selector: #selector(pollTimerFired),
            userInfo: nil,
            repeats: true
        )
        timer.tolerance = 0.28
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        onItemsChanged?(items)
        onAccessStateChanged?(accessState)
        refreshHistoryInBackgroundIfNeeded()
        Task { @MainActor [weak self] in
            await Task.yield()
            self?.refreshAccessState()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        historyLoadTask?.cancel()
        historyLoadTask = nil
        captureTask?.cancel()
        captureTask = nil
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        lastChangeCount = pasteboard.changeCount
    }

    func clearAll() {
        let previous = items
        items.removeAll()
        removeUnreferencedImages(previousItems: previous, retainedItems: items)
        persistAndNotify()
    }

    func remove(id: UUID) {
        let previous = items
        items.removeAll { $0.id == id }
        removeUnreferencedImages(previousItems: previous, retainedItems: items)
        persistAndNotify()
    }

    func togglePin(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let previous = items
        items[index].isPinned.toggle()
        items = applyHistoryPolicy(to: items)
        removeUnreferencedImages(previousItems: previous, retainedItems: items)
        persistAndNotify()
    }

    func setHistoryRetention(_ retention: HistoryRetention) {
        guard retention != historyRetention else { return }
        historyRetention = retention
        HistoryPreferences.setRetention(retention)
        applyCurrentHistoryPolicy()
    }

    func setHistoryDisplayLimit(_ limit: HistoryDisplayLimit) {
        guard limit != historyDisplayLimit else { return }
        historyDisplayLimit = limit
        HistoryPreferences.setDisplayLimit(limit)
        applyCurrentHistoryPolicy()
    }

    func restore(
        _ item: ClipboardItem,
        plainText: Bool,
        completion: @escaping @MainActor () -> Void
    ) {
        if plainText || item.kind == .text || item.kind == .code || item.kind == .link {
            pasteboard.clearContents()
            pasteboard.setString(item.content, forType: .string)
            lastChangeCount = pasteboard.changeCount
            completion()
            return
        }

        if item.kind == .file {
            let bookmark = item.fileBookmarkData
            let filePath = item.filePath
            Task { @MainActor [weak self] in
                let resolved = await Task.detached(priority: .userInitiated) {
                    Self.resolveFileForRestore(bookmark: bookmark, filePath: filePath)
                }.value
                guard let self else { return }
                pasteboard.clearContents()
                if let url = resolved.url, resolved.isAvailable {
                let didAccess = url.startAccessingSecurityScopedResource()
                pasteboard.writeObjects([url as NSURL])
                if didAccess { url.stopAccessingSecurityScopedResource() }
                } else {
                    pasteboard.setString(filePath ?? item.content, forType: .string)
                }
                lastChangeCount = pasteboard.changeCount
                completion()
            }
            return
        }

        if item.kind == .image {
            Task { @MainActor [weak self] in
                let data = await Task.detached(priority: .userInitiated) {
                    ClipboardImageStorage.data(for: item)
                }.value
                guard let self else { return }
                pasteboard.clearContents()
                guard let data else {
                    pasteboard.setString(item.content, forType: .string)
                    lastChangeCount = pasteboard.changeCount
                    completion()
                    return
                }
                let fileExtension = item.imageFileName.map {
                URL(fileURLWithPath: $0).pathExtension.lowercased()
                }
                let type: NSPasteboard.PasteboardType = fileExtension == "tiff" || fileExtension == "tif"
                    ? .tiff
                    : .png
                pasteboard.setData(data, forType: type)
                lastChangeCount = pasteboard.changeCount
                completion()
            }
            return
        }

        pasteboard.clearContents()
        pasteboard.setString(item.content, forType: .string)
        lastChangeCount = pasteboard.changeCount
        completion()
    }

    nonisolated private static func resolveFileForRestore(
        bookmark: Data?,
        filePath: String?
    ) -> (url: URL?, isAvailable: Bool) {
        var resolvedURL: URL?
        if let bookmark {
            var stale = false
            resolvedURL = try? URL(
                resolvingBookmarkData: bookmark,
                options: [.withSecurityScope, .withoutUI],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            )
        }
        if resolvedURL == nil, let filePath {
            resolvedURL = URL(fileURLWithPath: filePath)
        }
        return (resolvedURL, resolvedURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false)
    }

    /// Called only from an explicit user action. Reading once here lets macOS show
    /// its pasteboard prompt without turning the background timer into a prompt loop.
    func requestAccessFromUser() {
        guard accessState != .available else {
            onAccessStateChanged?(.available)
            return
        }
        guard accessState != .denied else {
            onAccessStateChanged?(.denied)
            return
        }
        _ = pasteboard.types
        refreshAccessState()
        if accessState == .available {
            lastChangeCount = -1
            poll()
        }
    }

    func refreshAccessState() {
        let state = resolvedAccessState()
        guard state != accessState else { return }
        accessState = state
        onAccessStateChanged?(state)
    }

    @objc private func pollTimerFired() {
        pruneExpiredHistoryIfNeeded()
        poll()
    }

    private func poll() {
        guard !isPaused else { return }
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        refreshAccessState()
        guard accessState == .available else { return }

        let typeNames = Set(pasteboard.types?.map(\.rawValue) ?? [])
        let ignoredTypes: Set<String> = [
            "org.nspasteboard.TransientType",
            "org.nspasteboard.ConcealedType",
            "org.nspasteboard.AutoGeneratedType"
        ]
        guard typeNames.isDisjoint(with: ignoredTypes) else { return }

        guard let snapshot = makeSnapshot(from: pasteboard) else { return }
        let previousCaptureTask = captureTask
        captureSequence += 1
        let sequence = captureSequence
        captureTask = Task { @MainActor [weak self] in
            await previousCaptureTask?.value
            guard !Task.isCancelled else { return }
            guard let self else { return }
            let protectedImageFileNames = Set(
                self.items.filter(\.isPinned).compactMap(\.imageFileName)
            )
            let result = await Task.detached(priority: .utility) {
                Self.makeItem(from: snapshot, protectedImageFileNames: protectedImageFileNames)
            }.value
            if let failure = result.failure {
                onCaptureRejected?(failure.userMessage)
            }
            insertAndPersist(result)
            if captureSequence == sequence { captureTask = nil }
        }
    }

    private func insertAndPersist(_ result: ClipboardCaptureResult) {
        let previous = items
        if !result.evictedImageFileNames.isEmpty {
            items.removeAll { item in
                item.imageFileName.map(result.evictedImageFileNames.contains) ?? false
            }
        }
        guard let item = result.item else {
            if items != previous {
                removeUnreferencedImages(previousItems: previous, retainedItems: items)
                persistAndNotify()
            }
            return
        }
        items.removeAll { $0.fingerprint == item.fingerprint }
        items.append(item)
        items = applyHistoryPolicy(to: items)
        removeUnreferencedImages(previousItems: previous, retainedItems: items)
        persistAndNotify()
        onItemCaptured?(item)
    }

    private func makeSnapshot(from pasteboard: NSPasteboard) -> ClipboardSnapshot? {
        let source = NSWorkspace.shared.frontmostApplication
        let context = ClipboardCaptureContext(
            sourceName: source?.localizedName ?? "未知应用",
            sourceBundleIdentifier: source?.bundleIdentifier,
            createdAt: Date()
        )

        if let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL], let url = urls.first {
            return .file(url, context)
        }

        let imagePayload: (data: Data, fileExtension: String)? = {
            if let data = pasteboard.data(forType: .png) { return (data, "png") }
            if let data = pasteboard.data(forType: .tiff) { return (data, "tiff") }
            return nil
        }()
        if let imagePayload {
            return .image(
                imagePayload.data,
                fileExtension: imagePayload.fileExtension,
                context
            )
        }

        guard let text = pasteboard.string(forType: .string)?
            .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }

        return .text(text, context)
    }

    nonisolated private static func makeItem(
        from snapshot: ClipboardSnapshot,
        protectedImageFileNames: Set<String>
    ) -> ClipboardCaptureResult {
        switch snapshot {
        case let .file(url, context):
            let bookmark = try? url.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            let item = ClipboardItem(
                id: UUID(), kind: .file, title: url.lastPathComponent,
                content: url.lastPathComponent, sourceApplication: context.sourceName,
                sourceBundleIdentifier: context.sourceBundleIdentifier,
                createdAt: context.createdAt, imagePNGData: nil, filePath: url.path,
                fileBookmarkData: bookmark, isPinned: false
            )
            return ClipboardCaptureResult(item: item, evictedImageFileNames: [], failure: nil)
        case let .image(data, fileExtension, context):
            let result = ClipboardImageStorage.store(
                data,
                fileExtension: fileExtension,
                protectedFileNames: protectedImageFileNames
            )
            guard let reference = result.reference else {
                return ClipboardCaptureResult(
                    item: nil,
                    evictedImageFileNames: result.evictedFileNames,
                    failure: result.failure
                )
            }
            let item = ClipboardItem(
                id: UUID(), kind: .image, title: "图片", content: "图片",
                sourceApplication: context.sourceName,
                sourceBundleIdentifier: context.sourceBundleIdentifier,
                createdAt: context.createdAt,
                imagePNGData: nil,
                imageFileName: reference.fileName,
                imageContentHash: reference.contentHash,
                imageByteCount: reference.byteCount,
                filePath: nil,
                isPinned: false
            )
            return ClipboardCaptureResult(
                item: item,
                evictedImageFileNames: result.evictedFileNames,
                failure: nil
            )
        case let .text(text, context):
            let kind = ClipboardClassifier.kind(for: text)
            let firstLine = text.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? text
            let item = ClipboardItem(
                id: UUID(), kind: kind,
                title: String(firstLine.prefix(72)), content: String(text.prefix(20_000)),
                sourceApplication: context.sourceName,
                sourceBundleIdentifier: context.sourceBundleIdentifier,
                createdAt: context.createdAt, imagePNGData: nil, filePath: nil, isPinned: false
            )
            return ClipboardCaptureResult(item: item, evictedImageFileNames: [], failure: nil)
        }
    }

    private static func makeDemoImageData() -> Data? {
        let size = NSSize(width: 640, height: 360)
        let image = NSImage(size: size)
        image.lockFocus()

        let bounds = NSRect(origin: .zero, size: size)
        NSGradient(colors: [
            NSColor(calibratedRed: 0.18, green: 0.67, blue: 0.98, alpha: 1),
            NSColor(calibratedRed: 0.28, green: 0.23, blue: 0.78, alpha: 1),
            NSColor(calibratedRed: 0.54, green: 0.18, blue: 0.74, alpha: 1)
        ])?.draw(in: bounds, angle: -22)

        for index in 0..<3 {
            let rect = NSRect(
                x: 112 + CGFloat(index * 34),
                y: 70 + CGFloat(index * 18),
                width: 360,
                height: 190
            )
            NSColor.white.withAlphaComponent(0.12 + CGFloat(index) * 0.10).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 28, yRadius: 28).fill()
        }
        let title = "Edge Pasteboard" as NSString
        title.draw(
            at: NSPoint(x: 24, y: 304),
            withAttributes: [
                .font: NSFont.systemFont(ofSize: 24, weight: .semibold),
                .foregroundColor: NSColor.white
            ]
        )
        image.unlockFocus()

        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }

    private func persistAndNotify() {
        store.save(items)
        onItemsChanged?(items)
    }

    private func applyCurrentHistoryPolicy() {
        let previous = items
        items = applyHistoryPolicy(to: items)
        removeUnreferencedImages(previousItems: previous, retainedItems: items)
        persistAndNotify()
    }

    private func applyHistoryPolicy(
        to candidates: [ClipboardItem],
        now: Date = Date()
    ) -> [ClipboardItem] {
        HistoryPolicy.applying(
            to: candidates,
            retention: historyRetention,
            displayLimit: historyDisplayLimit,
            now: now
        )
    }

    private func pruneExpiredHistoryIfNeeded(now: Date = Date()) {
        guard now >= nextHistoryPolicyCleanup else { return }
        nextHistoryPolicyCleanup = now.addingTimeInterval(3_600)
        let previous = items
        items = applyHistoryPolicy(to: items, now: now)
        guard items != previous else { return }
        removeUnreferencedImages(previousItems: previous, retainedItems: items)
        persistAndNotify()
    }

    private func removeUnreferencedImages(
        previousItems: [ClipboardItem],
        retainedItems: [ClipboardItem]
    ) {
        let retainedNames = Set(retainedItems.compactMap(\.imageFileName))
        let removedNames = Set(previousItems.compactMap(\.imageFileName)).subtracting(retainedNames)
        guard !removedNames.isEmpty else { return }
        let cleanupRequestedAt = Date()
        Task.detached(priority: .utility) {
            ClipboardImageStorage.removeFiles(
                named: removedNames,
                modifiedNoLaterThan: cleanupRequestedAt
            )
        }
    }

    private func refreshHistoryInBackgroundIfNeeded() {
        guard !usesDemoContent, historyLoadTask == nil else { return }
        let store = store
        historyLoadTask = Task { @MainActor [weak self] in
            let result = await Task.detached(priority: .utility) {
                store.loadResult()
            }.value
            guard let self, !Task.isCancelled else { return }

            let loaded = result.items
            var fingerprints = Set(items.map(\.fingerprint))
            let history = loaded.filter { fingerprints.insert($0.fingerprint).inserted }
            items.append(contentsOf: history)
            let beforePolicy = items
            items = applyHistoryPolicy(to: items)
            removeUnreferencedImages(previousItems: beforePolicy, retainedItems: items)
            historyLoadTask = nil
            onItemsChanged?(items)
            if beforePolicy != items { store.save(items) }
            if let recoveryStatus = result.recoveryStatus {
                onHistoryRecovery?(recoveryStatus)
            }
        }
    }

    private func resolveFileURL(for item: ClipboardItem) -> URL? {
        if let bookmark = item.fileBookmarkData {
            var stale = false
            if let url = try? URL(
                resolvingBookmarkData: bookmark,
                options: [.withSecurityScope, .withoutUI],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            ) {
                if stale,
                   let index = items.firstIndex(where: { $0.id == item.id }),
                   let refreshed = try? url.bookmarkData(
                    options: [.withSecurityScope],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                   ) {
                    items[index].fileBookmarkData = refreshed
                    store.save(items)
                }
                return url
            }
        }
        return item.filePath.map { URL(fileURLWithPath: $0) }
    }
}
