import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

@MainActor
enum ClipboardCardMetrics {
    static let cornerRadius: CGFloat = 12
    static let innerCornerRadius: CGFloat = 8
    static let horizontalInset: CGFloat = 12
    static let verticalInset: CGFloat = 10
    static let footerBottom: CGFloat = 9
    static let sourceIconSize: CGFloat = 20
    static let contentSpacing: CGFloat = 7
}

@MainActor
final class SourceApplicationIconProvider {
    private struct SendableImage: @unchecked Sendable {
        let image: NSImage?
    }

    static let shared = SourceApplicationIconProvider()

    private let cache = NSCache<NSString, NSImage>()
    private var pendingIdentifiers: [String] = []
    private var completions: [String: [(NSImage) -> Void]] = [:]
    private var isResolving = false

    private init() {
        cache.countLimit = 48
    }

    func image(bundleIdentifier: String?, onLoad: @escaping (NSImage) -> Void) -> NSImage {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty else {
            return fallbackImage()
        }
        let key = bundleIdentifier as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        completions[bundleIdentifier, default: []].append(onLoad)
        if !pendingIdentifiers.contains(bundleIdentifier) {
            pendingIdentifiers.append(bundleIdentifier)
            resolveNextIfNeeded()
        }
        return fallbackImage()
    }

    private func fallbackImage() -> NSImage {
        NSImage(
            systemSymbolName: "app",
            accessibilityDescription: L10n.text("accessibility.unknown-source-application")
        ) ?? NSImage()
    }

    private func resolveNextIfNeeded() {
        guard !isResolving, let bundleIdentifier = pendingIdentifiers.first else { return }
        isResolving = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(35))
            guard let self else { return }
            let loaded = await Task.detached(priority: .utility) {
                guard let applicationURL = NSWorkspace.shared.urlForApplication(
                    withBundleIdentifier: bundleIdentifier
                ) else { return SendableImage(image: nil) }
                let workspaceIcon = NSWorkspace.shared.icon(forFile: applicationURL.path)
                return SendableImage(image: (workspaceIcon.copy() as? NSImage) ?? workspaceIcon)
            }.value
            let image = loaded.image ?? fallbackImage()
            image.size = NSSize(width: 32, height: 32)
            cache.setObject(image, forKey: bundleIdentifier as NSString)
            let callbacks = completions.removeValue(forKey: bundleIdentifier) ?? []
            pendingIdentifiers.removeAll { $0 == bundleIdentifier }
            isResolving = false
            callbacks.forEach { $0(image) }
            resolveNextIfNeeded()
        }
    }
}

@MainActor
final class FileIconProvider {
    static let shared = FileIconProvider()

    private struct SendableImage: @unchecked Sendable {
        let image: NSImage?
    }

    private let cache = NSCache<NSString, NSImage>()
    private var callbacks: [String: [(NSImage) -> Void]] = [:]
    private var pending = Set<String>()

    private init() {
        cache.countLimit = 32
    }

    func image(for path: String?, onLoad: @escaping (NSImage) -> Void) -> NSImage {
        let fallback = fallbackImage(for: path)
        guard let path, !path.isEmpty else { return fallback }
        let pathExtension = URL(fileURLWithPath: path).pathExtension.lowercased()
        let key = pathExtension.isEmpty ? "public.data" : pathExtension
        if let image = cache.object(forKey: key as NSString) { return image }
        callbacks[key, default: []].append(onLoad)
        guard pending.insert(key).inserted else { return fallback }

        Task { @MainActor [weak self] in
            let loaded = await Task.detached(priority: .utility) {
                let type = UTType(filenameExtension: pathExtension) ?? .data
                return SendableImage(image: NSWorkspace.shared.icon(for: type))
            }.value
            guard let self else { return }
            let image = loaded.image ?? fallback
            image.size = NSSize(width: 48, height: 48)
            cache.setObject(image, forKey: key as NSString)
            pending.remove(key)
            let waiting = callbacks.removeValue(forKey: key) ?? []
            waiting.forEach { $0(image) }
        }
        return fallback
    }

    private func fallbackImage(for path: String?) -> NSImage {
        let pathExtension = path.map { URL(fileURLWithPath: $0).pathExtension.lowercased() } ?? ""
        let symbolName: String
        switch pathExtension {
        case "app": symbolName = "app"
        case "pdf": symbolName = "doc.richtext"
        case "png", "jpg", "jpeg", "heic", "gif", "tiff": symbolName = "photo"
        case "zip", "gz", "tar", "7z": symbolName = "archivebox"
        case "mov", "mp4", "m4v": symbolName = "film"
        case "mp3", "m4a", "wav": symbolName = "waveform"
        default: symbolName = "doc"
        }
        return NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: L10n.text("clipboard.kind.file")
        ) ?? NSImage()
    }
}

@MainActor
final class ImageThumbnailCache {
    private final class ThumbnailBox {
        let image: CGImage

        init(_ image: CGImage) {
            self.image = image
        }
    }

    private struct SendableThumbnail: @unchecked Sendable {
        let image: CGImage?
    }

    static let shared = ImageThumbnailCache()

    private let cache = NSCache<NSString, ThumbnailBox>()
    private var callbacks: [String: [(CGImage?) -> Void]] = [:]
    private var pending = Set<String>()

    private init() {
        cache.countLimit = 48
        cache.totalCostLimit = 32 * 1_024 * 1_024
    }

    func image(for item: ClipboardItem) -> CGImage? {
        let key = item.id.uuidString as NSString
        return cache.object(forKey: key)?.image
    }

    func requestImage(for item: ClipboardItem, completion: @escaping (CGImage?) -> Void) {
        let identifier = item.id.uuidString
        if let cached = cache.object(forKey: identifier as NSString)?.image {
            completion(cached)
            return
        }
        callbacks[identifier, default: []].append(completion)
        guard pending.insert(identifier).inserted else { return }

        Task { @MainActor [weak self] in
            let thumbnail = await Task.detached(priority: .userInitiated) {
                return SendableThumbnail(
                    image: ClipboardImagePreviewLoader.thumbnail(for: item)
                )
            }.value
            guard let self else { return }
            if let image = thumbnail.image {
                let cost = image.bytesPerRow * image.height
                cache.setObject(ThumbnailBox(image), forKey: identifier as NSString, cost: cost)
            }
            pending.remove(identifier)
            let waiting = callbacks.removeValue(forKey: identifier) ?? []
            waiting.forEach { $0(thumbnail.image) }
        }
    }

    func removeAllImages() {
        cache.removeAllObjects()
    }
}

enum ClipboardImagePreviewLoader {
    static func thumbnail(
        for item: ClipboardItem,
        maximumPixelSize: Int = 640
    ) -> CGImage? {
        if item.kind == .image {
            guard let data = ClipboardImageStorage.data(for: item),
                  let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            return thumbnail(from: source, maximumPixelSize: maximumPixelSize)
        }
        guard item.isPreviewableImageFile, let filePath = item.filePath else { return nil }

        var url = URL(fileURLWithPath: filePath)
        if let bookmark = item.fileBookmarkData {
            var stale = false
            if let resolved = try? URL(
                resolvingBookmarkData: bookmark,
                options: [.withSecurityScope, .withoutUI],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            ) {
                url = resolved
            }
        }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return thumbnail(from: source, maximumPixelSize: maximumPixelSize)
    }

    private static func thumbnail(
        from source: CGImageSource,
        maximumPixelSize: Int
    ) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelSize
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
