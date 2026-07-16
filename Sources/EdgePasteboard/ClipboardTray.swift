import AppKit
import ApplicationServices
import ImageIO
import UniformTypeIdentifiers

enum EdgePosition: String, CaseIterable {
    case bottom
    case top
    case left
    case right

    var title: String {
        switch self {
        case .bottom: "底部"
        case .top: "顶部"
        case .left: "左侧"
        case .right: "右侧"
        }
    }

    var isHorizontal: Bool { self == .bottom || self == .top }
}

@MainActor
final class ClipboardPanel: NSPanel {
    var onResignKey: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        guard isVisible else { return }
        onResignKey?()
    }
}

@MainActor
enum GlassContainerFactory {
    static func make(contentView: NSView) -> NSView {
        if #available(macOS 26.0, *) {
            let glassView = NSGlassEffectView(frame: .zero)
            prepareRoundedHost(glassView)
            glassView.contentView = contentView
            glassView.cornerRadius = 18
            glassView.style = .regular
            if NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
                glassView.tintColor = NSColor.windowBackgroundColor.withAlphaComponent(0.88)
            }
            return wrap(glassView)
        }

        let materialView = NSVisualEffectView(frame: .zero)
        prepareRoundedHost(materialView)
        materialView.material = .sidebar
        materialView.blendingMode = .behindWindow
        materialView.state = .active
        if NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
            materialView.material = .windowBackground
            materialView.blendingMode = .withinWindow
        }
        attach(contentView, to: materialView)
        return wrap(materialView)
    }

    private static func prepareRoundedHost(_ host: NSView) {
        host.translatesAutoresizingMaskIntoConstraints = false
        host.wantsLayer = true
        host.layer?.cornerRadius = 18
        host.layer?.cornerCurve = .continuous
        host.layer?.masksToBounds = true
        host.layer?.borderWidth = 0
    }

    private static func wrap(_ roundedHost: NSView) -> NSView {
        let wrapper = NSView(frame: .zero)
        wrapper.translatesAutoresizingMaskIntoConstraints = true
        wrapper.autoresizingMask = [.width, .height]
        wrapper.wantsLayer = true
        wrapper.layer?.backgroundColor = NSColor.clear.cgColor
        wrapper.addSubview(roundedHost)
        NSLayoutConstraint.activate([
            roundedHost.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 1),
            roundedHost.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -1),
            roundedHost.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 1),
            roundedHost.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -1)
        ])
        return wrapper
    }

    private static func attach(_ contentView: NSView, to host: NSView) {
        contentView.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(contentView)
        NSLayoutConstraint.activate([
            contentView.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            contentView.topAnchor.constraint(equalTo: host.topAnchor),
            contentView.bottomAnchor.constraint(equalTo: host.bottomAnchor)
        ])
    }
}

@MainActor
private enum ClipboardCardMetrics {
    static let cornerRadius: CGFloat = 12
    static let innerCornerRadius: CGFloat = 8
    static let horizontalInset: CGFloat = 12
    static let verticalInset: CGFloat = 10
    static let footerBottom: CGFloat = 9
    static let sourceIconSize: CGFloat = 20
    static let contentSpacing: CGFloat = 7
}

@MainActor
private final class SourceApplicationIconProvider {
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
        NSImage(systemSymbolName: "app", accessibilityDescription: "未知来源应用") ?? NSImage()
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
private final class FileIconProvider {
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
        return NSImage(systemSymbolName: symbolName, accessibilityDescription: "文件") ?? NSImage()
    }
}

@MainActor
private final class ImageThumbnailCache {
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

@MainActor
private class ClipboardCardBodyView: NSView {
    func configure(with item: ClipboardItem) {}
    override func prepareForReuse() {
        super.prepareForReuse()
    }
}

@MainActor
private class TextualCardBodyView: ClipboardCardBodyView {
    private let symbolView = NSImageView()
    private let label = NSTextField(wrappingLabelWithString: "")
    private let symbolName: String
    private let textFont: NSFont

    init(symbolName: String, font: NSFont) {
        self.symbolName = symbolName
        textFont = font
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        symbolView.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
        symbolView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        symbolView.contentTintColor = .secondaryLabelColor
        symbolView.translatesAutoresizingMaskIntoConstraints = false

        label.font = font
        label.textColor = .labelColor
        label.maximumNumberOfLines = 3
        label.lineBreakMode = .byTruncatingTail
        label.alignment = .left
        label.translatesAutoresizingMaskIntoConstraints = false

        addSubview(symbolView)
        addSubview(label)
        NSLayoutConstraint.activate([
            symbolView.leadingAnchor.constraint(equalTo: leadingAnchor),
            symbolView.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            symbolView.widthAnchor.constraint(equalToConstant: 16),
            symbolView.heightAnchor.constraint(equalToConstant: 16),
            label.leadingAnchor.constraint(equalTo: symbolView.trailingAnchor, constant: 7),
            label.trailingAnchor.constraint(equalTo: trailingAnchor),
            label.topAnchor.constraint(equalTo: topAnchor),
            label.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func configure(with item: ClipboardItem) {
        label.stringValue = item.content
        label.font = textFont
        label.toolTip = item.content
        symbolView.image = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: item.kind.title
        )
        setAccessibilityLabel("\(item.kind.title)：\(item.content)")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        label.stringValue = ""
        label.toolTip = nil
    }
}

@MainActor
private final class ImageCardBodyView: ClipboardCardBodyView {
    private let imageLayer = CALayer()
    private let fallbackView = NSImageView()
    private var representedItemID: UUID?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = ClipboardCardMetrics.innerCornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.backgroundColor = NSColor.quaternaryLabelColor.withAlphaComponent(0.12).cgColor

        imageLayer.contentsGravity = .resizeAspectFill
        imageLayer.masksToBounds = true
        layer?.addSublayer(imageLayer)

        fallbackView.image = NSImage(
            systemSymbolName: "photo.on.rectangle",
            accessibilityDescription: "图片不可用"
        )
        fallbackView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 25, weight: .regular)
        fallbackView.contentTintColor = .secondaryLabelColor
        fallbackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fallbackView)
        NSLayoutConstraint.activate([
            fallbackView.centerXAnchor.constraint(equalTo: centerXAnchor),
            fallbackView.centerYAnchor.constraint(equalTo: centerYAnchor),
            fallbackView.widthAnchor.constraint(equalToConstant: 30),
            fallbackView.heightAnchor.constraint(equalToConstant: 30)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        imageLayer.frame = bounds
    }

    override func configure(with item: ClipboardItem) {
        representedItemID = item.id
        let image = ImageThumbnailCache.shared.image(for: item)
        imageLayer.contents = image
        fallbackView.isHidden = image != nil
        setAccessibilityLabel(image == nil ? "正在加载图片" : item.content)
        guard image == nil else { return }
        ImageThumbnailCache.shared.requestImage(for: item) { [weak self] image in
            guard let self, representedItemID == item.id else { return }
            imageLayer.contents = image
            fallbackView.isHidden = image != nil
            setAccessibilityLabel(image == nil ? "图片不可用" : item.content)
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        representedItemID = nil
        imageLayer.contents = nil
        fallbackView.isHidden = false
    }
}

@MainActor
private final class FileCardBodyView: ClipboardCardBodyView {
    private let iconView = NSImageView()
    private let nameLabel = NSTextField(wrappingLabelWithString: "")
    private let stateLabel = NSTextField(labelWithString: "")
    private var representedItemID: UUID?
    private var availabilityTask: Task<Void, Never>?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false

        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false

        nameLabel.font = .systemFont(ofSize: 13.5, weight: .medium)
        nameLabel.textColor = .labelColor
        nameLabel.maximumNumberOfLines = 2
        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        stateLabel.font = .systemFont(ofSize: 10.5)
        stateLabel.textColor = .secondaryLabelColor
        stateLabel.translatesAutoresizingMaskIntoConstraints = false

        let labels = NSStackView(views: [nameLabel, stateLabel])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 3
        labels.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(labels)
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 42),
            iconView.heightAnchor.constraint(equalToConstant: 42),
            labels.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 9),
            labels.trailingAnchor.constraint(equalTo: trailingAnchor),
            labels.centerYAnchor.constraint(equalTo: centerYAnchor),
            labels.topAnchor.constraint(greaterThanOrEqualTo: topAnchor),
            labels.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func configure(with item: ClipboardItem) {
        availabilityTask?.cancel()
        representedItemID = item.id
        let path = item.filePath
        let name = path.map { URL(fileURLWithPath: $0).lastPathComponent } ?? item.displayTitle
        iconView.image = FileIconProvider.shared.image(for: path) { [weak self] image in
            guard let self, representedItemID == item.id else { return }
            iconView.image = image
        }
        iconView.toolTip = path
        nameLabel.stringValue = name
        nameLabel.toolTip = path ?? name
        stateLabel.stringValue = ""
        stateLabel.isHidden = true
        setAccessibilityLabel("文件：\(name)")

        guard let path else { return }
        availabilityTask = Task { @MainActor [weak self] in
            let isAvailable = await Task.detached(priority: .utility) {
                FileManager.default.fileExists(atPath: path)
            }.value
            guard let self, !Task.isCancelled, representedItemID == item.id else { return }
            stateLabel.stringValue = isAvailable ? "" : "文件不可用"
            stateLabel.isHidden = isAvailable
            setAccessibilityLabel(isAvailable ? "文件：\(name)" : "文件：\(name)，文件不可用")
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        availabilityTask?.cancel()
        availabilityTask = nil
        representedItemID = nil
        iconView.image = nil
        iconView.toolTip = nil
        nameLabel.stringValue = ""
        nameLabel.toolTip = nil
        stateLabel.stringValue = ""
        stateLabel.isHidden = true
    }
}

@MainActor
private final class BottomReadabilityGradientView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        let gradient = CAGradientLayer()
        gradient.colors = [NSColor.clear.cgColor, NSColor.black.withAlphaComponent(0.62).cgColor]
        gradient.locations = [0, 1]
        layer = gradient
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        layer?.frame = bounds
    }
}

@MainActor
final class ClipboardCardItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("ClipboardCardItem")

    private let bodyHost = NSView()
    private let sourceIconView = NSImageView()
    private let timeLabel = NSTextField(labelWithString: "")
    private let shortcutLabel = NSTextField(labelWithString: "")
    private let pinView = NSImageView()
    private let imageGradient = BottomReadabilityGradientView()
    private var bodyView: ClipboardCardBodyView?
    private var currentKind: ClipboardKind?
    private var currentUsesImagePreview = false
    private var standardBodyConstraints: [NSLayoutConstraint] = []
    private var imageBodyConstraints: [NSLayoutConstraint] = []
    private var isImageCard = false
    private var representedItemID: UUID?

    override func loadView() {
        let root = NSView()
        root.wantsLayer = true
        root.layer?.cornerRadius = ClipboardCardMetrics.cornerRadius
        root.layer?.cornerCurve = .continuous
        root.layer?.borderWidth = 1
        root.layer?.masksToBounds = true
        view = root

        bodyHost.translatesAutoresizingMaskIntoConstraints = false

        sourceIconView.imageScaling = .scaleProportionallyUpOrDown
        sourceIconView.translatesAutoresizingMaskIntoConstraints = false
        sourceIconView.wantsLayer = true
        sourceIconView.layer?.cornerRadius = 4
        sourceIconView.layer?.cornerCurve = .continuous

        timeLabel.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
        timeLabel.textColor = .secondaryLabelColor
        timeLabel.translatesAutoresizingMaskIntoConstraints = false

        shortcutLabel.font = .monospacedSystemFont(ofSize: 10.5, weight: .semibold)
        shortcutLabel.textColor = .secondaryLabelColor
        shortcutLabel.alignment = .right
        shortcutLabel.translatesAutoresizingMaskIntoConstraints = false

        pinView.image = NSImage(systemSymbolName: "pin.fill", accessibilityDescription: "已置顶")
        pinView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 9, weight: .semibold)
        pinView.contentTintColor = .secondaryLabelColor
        pinView.translatesAutoresizingMaskIntoConstraints = false

        imageGradient.translatesAutoresizingMaskIntoConstraints = false
        imageGradient.isHidden = true

        root.addSubview(bodyHost)
        root.addSubview(imageGradient)
        root.addSubview(timeLabel)
        root.addSubview(shortcutLabel)
        root.addSubview(pinView)
        root.addSubview(sourceIconView)

        standardBodyConstraints = [
            bodyHost.leadingAnchor.constraint(
                equalTo: root.leadingAnchor,
                constant: ClipboardCardMetrics.horizontalInset
            ),
            bodyHost.trailingAnchor.constraint(equalTo: sourceIconView.leadingAnchor, constant: -8),
            bodyHost.topAnchor.constraint(
                equalTo: root.topAnchor,
                constant: ClipboardCardMetrics.verticalInset
            ),
            bodyHost.bottomAnchor.constraint(equalTo: timeLabel.topAnchor, constant: -7)
        ]
        imageBodyConstraints = [
            bodyHost.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 7),
            bodyHost.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -7),
            bodyHost.topAnchor.constraint(equalTo: root.topAnchor, constant: 7),
            bodyHost.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -7)
        ]

        NSLayoutConstraint.activate(standardBodyConstraints + [
            sourceIconView.topAnchor.constraint(equalTo: root.topAnchor, constant: 9),
            sourceIconView.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -10),
            sourceIconView.widthAnchor.constraint(equalToConstant: ClipboardCardMetrics.sourceIconSize),
            sourceIconView.heightAnchor.constraint(equalToConstant: ClipboardCardMetrics.sourceIconSize),
            timeLabel.leadingAnchor.constraint(
                equalTo: root.leadingAnchor,
                constant: ClipboardCardMetrics.horizontalInset
            ),
            timeLabel.bottomAnchor.constraint(
                equalTo: root.bottomAnchor,
                constant: -ClipboardCardMetrics.footerBottom
            ),
            timeLabel.trailingAnchor.constraint(lessThanOrEqualTo: pinView.leadingAnchor, constant: -5),
            shortcutLabel.trailingAnchor.constraint(
                equalTo: root.trailingAnchor,
                constant: -ClipboardCardMetrics.horizontalInset
            ),
            shortcutLabel.bottomAnchor.constraint(
                equalTo: root.bottomAnchor,
                constant: -ClipboardCardMetrics.footerBottom
            ),
            shortcutLabel.leadingAnchor.constraint(greaterThanOrEqualTo: pinView.trailingAnchor, constant: 5),
            pinView.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            pinView.centerYAnchor.constraint(equalTo: timeLabel.centerYAnchor),
            pinView.widthAnchor.constraint(equalToConstant: 11),
            pinView.heightAnchor.constraint(equalToConstant: 11),
            imageGradient.leadingAnchor.constraint(equalTo: bodyHost.leadingAnchor),
            imageGradient.trailingAnchor.constraint(equalTo: bodyHost.trailingAnchor),
            imageGradient.bottomAnchor.constraint(equalTo: bodyHost.bottomAnchor),
            imageGradient.heightAnchor.constraint(equalToConstant: 48)
        ])
        updateSelectionAppearance()
    }

    func configure(with item: ClipboardItem, shortcut: Int) {
        representedItemID = item.id
        let usesImagePreview = item.kind == .image || item.isPreviewableImageFile
        if currentKind != item.kind || currentUsesImagePreview != usesImagePreview {
            bodyView?.prepareForReuse()
            bodyView?.removeFromSuperview()
            bodyView = makeBodyView(for: item, usesImagePreview: usesImagePreview)
            currentKind = item.kind
            currentUsesImagePreview = usesImagePreview
            if let bodyView {
                bodyHost.addSubview(bodyView)
                NSLayoutConstraint.activate([
                    bodyView.leadingAnchor.constraint(equalTo: bodyHost.leadingAnchor),
                    bodyView.trailingAnchor.constraint(equalTo: bodyHost.trailingAnchor),
                    bodyView.topAnchor.constraint(equalTo: bodyHost.topAnchor),
                    bodyView.bottomAnchor.constraint(equalTo: bodyHost.bottomAnchor)
                ])
            }
        }

        setImageCard(usesImagePreview)
        bodyView?.configure(with: item)
        timeLabel.stringValue = item.relativeTime
        shortcutLabel.stringValue = shortcut <= 9 ? "⌘\(shortcut)" : ""
        shortcutLabel.isHidden = shortcut > 9
        pinView.isHidden = !item.isPinned

        sourceIconView.image = SourceApplicationIconProvider.shared.image(
            bundleIdentifier: item.sourceBundleIdentifier
        ) { [weak self] image in
            guard let self, representedItemID == item.id else { return }
            sourceIconView.image = image
        }
        let sourceName = item.sourceApplication.isEmpty ? "未知应用" : item.sourceApplication
        sourceIconView.toolTip = "来自 \(sourceName)"
        sourceIconView.setAccessibilityElement(true)
        sourceIconView.setAccessibilityLabel("来自\(sourceName)")

        let cardDescription = "\(item.kind.title)，\(item.displayTitle)，\(item.relativeTime)"
        view.setAccessibilityLabel(cardDescription)
        updateSelectionAppearance()
    }

    func releaseImageResources() {
        guard currentUsesImagePreview else { return }
        bodyView?.prepareForReuse()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        bodyView?.prepareForReuse()
        bodyView?.removeFromSuperview()
        bodyView = nil
        currentKind = nil
        currentUsesImagePreview = false
        representedItemID = nil
        sourceIconView.image = nil
        sourceIconView.toolTip = nil
        timeLabel.stringValue = ""
        shortcutLabel.stringValue = ""
        pinView.isHidden = true
        setImageCard(false)
    }

    override var isSelected: Bool {
        didSet { updateSelectionAppearance() }
    }

    private func makeBodyView(
        for item: ClipboardItem,
        usesImagePreview: Bool
    ) -> ClipboardCardBodyView {
        if usesImagePreview {
            return ImageCardBodyView(frame: .zero)
        }
        return switch item.kind {
        case .text:
            TextualCardBodyView(
                symbolName: item.kind.symbolName,
                font: .systemFont(ofSize: 13.5, weight: .medium)
            )
        case .code:
            TextualCardBodyView(
                symbolName: item.kind.symbolName,
                font: .monospacedSystemFont(ofSize: 12.5, weight: .regular)
            )
        case .link:
            TextualCardBodyView(
                symbolName: item.kind.symbolName,
                font: .systemFont(ofSize: 13, weight: .medium)
            )
        case .image:
            ImageCardBodyView(frame: .zero)
        case .file:
            FileCardBodyView(frame: .zero)
        }
    }

    private func setImageCard(_ imageCard: Bool) {
        guard imageCard != isImageCard else { return }
        isImageCard = imageCard
        if imageCard {
            NSLayoutConstraint.deactivate(standardBodyConstraints)
            NSLayoutConstraint.activate(imageBodyConstraints)
        } else {
            NSLayoutConstraint.deactivate(imageBodyConstraints)
            NSLayoutConstraint.activate(standardBodyConstraints)
        }
        imageGradient.isHidden = !imageCard
        timeLabel.textColor = imageCard ? .white : .secondaryLabelColor
        shortcutLabel.textColor = imageCard ? .white : .secondaryLabelColor
        pinView.contentTintColor = imageCard ? .white : .secondaryLabelColor
    }

    private func updateSelectionAppearance() {
        guard isViewLoaded else { return }
        if isSelected {
            view.layer?.borderWidth = 2
            view.layer?.borderColor = NSColor.controlAccentColor.cgColor
            view.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.12).cgColor
        } else {
            view.layer?.borderWidth = 1
            view.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.62).cgColor
            view.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.72).cgColor
        }
    }
}

@MainActor
private final class ClipboardEmptyStateView: NSView {
    let button = NSButton(title: "显示全部", target: nil, action: nil)
    private let symbolView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false

        symbolView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 27, weight: .regular)
        symbolView.contentTintColor = .secondaryLabelColor
        symbolView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = .systemFont(ofSize: 13, weight: .medium)
        titleLabel.textColor = .secondaryLabelColor
        titleLabel.alignment = .center

        button.controlSize = .small
        button.bezelStyle = .rounded
        button.setAccessibilityLabel("显示全部剪贴板记录")

        let stack = NSStackView(views: [symbolView, titleLabel, button])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            symbolView.widthAnchor.constraint(equalToConstant: 32),
            symbolView.heightAnchor.constraint(equalToConstant: 32),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func configure(query: String, kind: ClipboardKind?, historyIsEmpty: Bool) {
        if !query.isEmpty {
            symbolView.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)
            titleLabel.stringValue = "没有找到匹配内容"
        } else if let kind {
            symbolView.image = NSImage(systemSymbolName: kind.symbolName, accessibilityDescription: nil)
            titleLabel.stringValue = "没有\(kind.title)记录"
        } else {
            symbolView.image = NSImage(systemSymbolName: "clipboard", accessibilityDescription: nil)
            titleLabel.stringValue = "剪贴板历史为空"
        }
        button.isHidden = historyIsEmpty && query.isEmpty && kind == nil
        setAccessibilityLabel(titleLabel.stringValue)
    }
}

@MainActor
final class ClipboardTrayViewController: NSViewController,
    NSCollectionViewDataSource,
    NSCollectionViewDelegate,
    NSSearchFieldDelegate {

    var onActivateItem: ((ClipboardItem, Bool) -> Void)?
    var onDeleteItem: ((UUID) -> Void)?
    var onTogglePin: ((UUID) -> Void)?
    var onPositionChanged: ((EdgePosition) -> Void)?
    var onClose: (() -> Void)?
    var onVisibleItemCountChanged: ((Int) -> Void)?
    var onRequestPasteboardAccess: (() -> Void)?

    private let searchField = NSSearchField()
    private let kindControl = NSSegmentedControl(
        labels: ["全部", "文本", "图片", "链接", "文件", "代码"],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let kindPopup = NSPopUpButton()
    private let positionPopup = NSPopUpButton()
    private let privacyLabel = NSButton(title: "仅存储在本机", target: nil, action: nil)
    private let collectionView = NSCollectionView()
    private let scrollView = NSScrollView()
    private let emptyStateView = ClipboardEmptyStateView(frame: .zero)
    private let flowLayout = NSCollectionViewFlowLayout()
    private let toolbar = NSStackView()
    private let keyboardHint = NSTextField(labelWithString: "↩ 粘贴   ⌥↩ 纯文本   Esc 关闭")
    private var searchWidthConstraint: NSLayoutConstraint?

    private var allItems: [ClipboardItem] = []
    private var visibleItems: [ClipboardItem] = []
    private var currentPosition: EdgePosition = .bottom
    private var pasteboardAccessState: PasteboardAccessState = .available
    private var imagesWereReleased = false

    override func loadView() {
        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        view = root

        searchField.placeholderString = "搜索…"
        searchField.controlSize = .small
        searchField.delegate = self
        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchWidthConstraint = searchField.widthAnchor.constraint(equalToConstant: 170)
        searchWidthConstraint?.isActive = true

        kindControl.selectedSegment = 0
        kindControl.controlSize = .small
        kindControl.target = self
        kindControl.action = #selector(kindChanged)
        kindControl.translatesAutoresizingMaskIntoConstraints = false

        kindPopup.addItems(withTitles: ["全部", "文本", "图片", "链接", "文件", "代码"])
        kindPopup.controlSize = .small
        kindPopup.target = self
        kindPopup.action = #selector(kindChanged)
        kindPopup.isHidden = true
        kindPopup.widthAnchor.constraint(equalToConstant: 68).isActive = true

        positionPopup.addItems(withTitles: EdgePosition.allCases.map(\.title))
        positionPopup.controlSize = .small
        positionPopup.target = self
        positionPopup.action = #selector(positionChanged)
        positionPopup.widthAnchor.constraint(equalToConstant: 68).isActive = true

        privacyLabel.font = .systemFont(ofSize: 10.5)
        privacyLabel.controlSize = .small
        privacyLabel.bezelStyle = .inline
        privacyLabel.imagePosition = .imageLeading
        privacyLabel.target = self
        privacyLabel.action = #selector(requestPasteboardAccess)
        privacyLabel.setContentHuggingPriority(.required, for: .horizontal)
        updatePasteboardAccessPresentation()

        keyboardHint.font = .monospacedSystemFont(ofSize: 10.5, weight: .regular)
        keyboardHint.textColor = .secondaryLabelColor
        keyboardHint.alignment = .right

        toolbar.orientation = .horizontal
        toolbar.alignment = .centerY
        toolbar.spacing = 8
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        toolbar.addArrangedSubview(searchField)
        toolbar.addArrangedSubview(kindControl)
        toolbar.addArrangedSubview(kindPopup)
        toolbar.addArrangedSubview(NSView())
        toolbar.addArrangedSubview(privacyLabel)
        toolbar.addArrangedSubview(positionPopup)
        toolbar.addArrangedSubview(keyboardHint)

        flowLayout.scrollDirection = .horizontal
        flowLayout.itemSize = NSSize(width: 244, height: 120)
        flowLayout.minimumInteritemSpacing = 9
        flowLayout.minimumLineSpacing = 9
        flowLayout.sectionInset = NSEdgeInsetsZero

        collectionView.collectionViewLayout = flowLayout
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.isSelectable = true
        collectionView.allowsMultipleSelection = false
        collectionView.backgroundColors = [.clear]
        collectionView.register(
            ClipboardCardItem.self,
            forItemWithIdentifier: ClipboardCardItem.identifier
        )
        let doubleClick = NSClickGestureRecognizer(target: self, action: #selector(doubleClicked))
        doubleClick.numberOfClicksRequired = 2
        collectionView.addGestureRecognizer(doubleClick)

        scrollView.documentView = collectionView
        scrollView.hasHorizontalScroller = true
        scrollView.hasVerticalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        emptyStateView.button.target = self
        emptyStateView.button.action = #selector(showAll)
        emptyStateView.isHidden = true

        root.addSubview(toolbar)
        root.addSubview(scrollView)
        root.addSubview(emptyStateView)
        NSLayoutConstraint.activate([
            toolbar.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            toolbar.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            toolbar.topAnchor.constraint(equalTo: root.topAnchor, constant: 11),
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            scrollView.topAnchor.constraint(equalTo: toolbar.bottomAnchor, constant: 8),
            scrollView.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -12),
            emptyStateView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            emptyStateView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            emptyStateView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            emptyStateView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor)
        ])
    }

    func update(items: [ClipboardItem]) {
        allItems = items
        applyFilter()
    }

    /// Keeps filters intact while returning selection and scrolling to the first visible item.
    func resetForPresentation() {
        guard !visibleItems.isEmpty else { return }
        let first = IndexPath(item: 0, section: 0)
        let scrollPosition: NSCollectionView.ScrollPosition = currentPosition.isHorizontal
            ? .leadingEdge
            : .top
        collectionView.deselectAll(nil)
        collectionView.selectItems(at: [first], scrollPosition: scrollPosition)
        collectionView.scrollToItems(at: [first], scrollPosition: scrollPosition)
    }

    func setAutomaticPasteAvailable(_ isAvailable: Bool) {
        keyboardHint.stringValue = isAvailable
            ? "↩ 粘贴   ⌥↩ 纯文本   Esc 关闭"
            : "↩ 复制   授权后自动粘贴   Esc 关闭"
    }

    func setPasteboardAccessState(_ state: PasteboardAccessState) {
        pasteboardAccessState = state
        updatePasteboardAccessPresentation()
    }

    func setPosition(_ position: EdgePosition) {
        currentPosition = position
        positionPopup.selectItem(withTitle: position.title)
        let horizontal = position.isHorizontal
        flowLayout.scrollDirection = horizontal ? .horizontal : .vertical
        flowLayout.itemSize = horizontal
            ? NSSize(width: 244, height: 120)
            : NSSize(width: 292, height: 110)
        scrollView.hasHorizontalScroller = horizontal
        scrollView.hasVerticalScroller = !horizontal
        kindControl.isHidden = !horizontal
        kindPopup.isHidden = horizontal
        privacyLabel.imagePosition = horizontal ? .imageLeading : .imageOnly
        keyboardHint.isHidden = !horizontal
        searchWidthConstraint?.constant = horizontal ? 170 : 118
        updatePasteboardAccessPresentation()
        collectionView.collectionViewLayout?.invalidateLayout()
    }

    func releaseImageResources() {
        for item in collectionView.visibleItems() {
            (item as? ClipboardCardItem)?.releaseImageResources()
        }
        ImageThumbnailCache.shared.removeAllImages()
        imagesWereReleased = true
    }

    func restoreImageResourcesIfNeeded() {
        guard imagesWereReleased else { return }
        imagesWereReleased = false
        collectionView.reloadData()
        if !visibleItems.isEmpty {
            collectionView.selectItems(
                at: [IndexPath(item: 0, section: 0)],
                scrollPosition: []
            )
        }
    }

    func preferredSidePanelHeight(maximum: CGFloat) -> CGFloat {
        let cardCount = max(1, min(visibleItems.count, 5))
        let cardsHeight: CGFloat = visibleItems.isEmpty
            ? 150
            : CGFloat(cardCount) * 110 + CGFloat(max(0, cardCount - 1)) * 9
        return min(maximum, max(220, cardsHeight + 65))
    }

    func focusSearch() {
        view.window?.makeFirstResponder(searchField)
        searchField.selectText(nil)
    }

    func focusCards() {
        if visibleItems.isEmpty {
            view.window?.makeFirstResponder(emptyStateView.button)
        } else {
            view.window?.makeFirstResponder(collectionView)
        }
    }

    func selectNext(delta: Int) {
        guard !visibleItems.isEmpty else { return }
        let current = collectionView.selectionIndexPaths.first?.item ?? 0
        let next = min(max(0, current + delta), visibleItems.count - 1)
        let path = IndexPath(item: next, section: 0)
        collectionView.deselectAll(nil)
        collectionView.selectItems(
            at: [path],
            scrollPosition: currentPosition.isHorizontal ? .centeredHorizontally : .centeredVertically
        )
    }

    func activateSelected(plainText: Bool) {
        guard let index = collectionView.selectionIndexPaths.first?.item,
              visibleItems.indices.contains(index) else { return }
        onActivateItem?(visibleItems[index], plainText)
    }

    func activateShortcut(_ number: Int) {
        let index = number - 1
        guard visibleItems.indices.contains(index) else { return }
        onActivateItem?(visibleItems[index], false)
    }

    func deleteSelected() {
        guard let index = collectionView.selectionIndexPaths.first?.item,
              visibleItems.indices.contains(index) else { return }
        onDeleteItem?(visibleItems[index].id)
    }

    func togglePinSelected() {
        guard let index = collectionView.selectionIndexPaths.first?.item,
              visibleItems.indices.contains(index) else { return }
        onTogglePin?(visibleItems[index].id)
    }

    func isEditingSearch() -> Bool {
        view.window?.firstResponder is NSTextView
    }

    func controlTextDidChange(_ obj: Notification) {
        applyFilter()
    }

    func numberOfSections(in collectionView: NSCollectionView) -> Int { 1 }

    func collectionView(
        _ collectionView: NSCollectionView,
        numberOfItemsInSection section: Int
    ) -> Int {
        visibleItems.count
    }

    func collectionView(
        _ collectionView: NSCollectionView,
        itemForRepresentedObjectAt indexPath: IndexPath
    ) -> NSCollectionViewItem {
        let item = collectionView.makeItem(
            withIdentifier: ClipboardCardItem.identifier,
            for: indexPath
        )
        guard let card = item as? ClipboardCardItem else { return item }
        card.configure(with: visibleItems[indexPath.item], shortcut: indexPath.item + 1)
        return card
    }

    @objc private func doubleClicked() {
        activateSelected(plainText: false)
    }

    @objc private func kindChanged() {
        if currentPosition.isHorizontal {
            kindPopup.selectItem(at: kindControl.selectedSegment)
        } else {
            kindControl.selectedSegment = kindPopup.indexOfSelectedItem
        }
        applyFilter()
    }

    @objc private func positionChanged() {
        let index = positionPopup.indexOfSelectedItem
        guard EdgePosition.allCases.indices.contains(index) else { return }
        onPositionChanged?(EdgePosition.allCases[index])
    }

    @objc private func showAll() {
        searchField.stringValue = ""
        kindControl.selectedSegment = 0
        kindPopup.selectItem(at: 0)
        applyFilter()
        focusCards()
    }

    @objc private func requestPasteboardAccess() {
        guard pasteboardAccessState != .available else { return }
        onRequestPasteboardAccess?()
    }

    private func updatePasteboardAccessPresentation() {
        let symbolName: String
        let horizontalTitle: String
        switch pasteboardAccessState {
        case .available:
            symbolName = "checkmark.shield"
            horizontalTitle = "仅存储在本机"
        case .needsUserAction:
            symbolName = "hand.raised"
            horizontalTitle = "允许剪贴板访问"
        case .denied:
            symbolName = "exclamationmark.shield"
            horizontalTitle = "剪贴板访问已拒绝"
        }
        privacyLabel.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
        privacyLabel.title = currentPosition.isHorizontal ? horizontalTitle : ""
        privacyLabel.isEnabled = pasteboardAccessState != .available
        privacyLabel.toolTip = "\(pasteboardAccessState.title)。\(pasteboardAccessState.detail)"
        privacyLabel.setAccessibilityLabel(pasteboardAccessState.title)
        privacyLabel.setAccessibilityHelp(pasteboardAccessState.detail)
    }

    private func applyFilter() {
        let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let selectedKind: ClipboardKind? = {
            switch max(kindControl.selectedSegment, 0) {
            case 1: .text
            case 2: .image
            case 3: .link
            case 4: .file
            case 5: .code
            default: nil
            }
        }()

        visibleItems = allItems.filter { item in
            let matchesKind = selectedKind == nil || item.kind == selectedKind
            let matchesQuery = query.isEmpty
                || item.content.localizedCaseInsensitiveContains(query)
                || item.sourceApplication.localizedCaseInsensitiveContains(query)
            return matchesKind && matchesQuery
        }
        collectionView.reloadData()
        emptyStateView.isHidden = !visibleItems.isEmpty
        scrollView.isHidden = visibleItems.isEmpty
        if visibleItems.isEmpty {
            emptyStateView.configure(
                query: query,
                kind: selectedKind,
                historyIsEmpty: allItems.isEmpty
            )
        } else {
            collectionView.deselectAll(nil)
            collectionView.selectItems(at: [IndexPath(item: 0, section: 0)], scrollPosition: [])
        }
        onVisibleItemCountChanged?(visibleItems.count)
    }
}

@MainActor
final class ClipboardPanelController {
    let viewController = ClipboardTrayViewController()
    private let panel: ClipboardPanel
    private var localMonitor: Any?
    private var localMouseMonitor: Any?
    private var outsideClickMonitor: Any?
    private var imageReleaseTask: Task<Void, Never>?
    private var previousApplication: NSRunningApplication?
    private var isDismissing = false
    private(set) var position: EdgePosition

    var onActivateItem: ((ClipboardItem, Bool) -> Void)? {
        didSet { viewController.onActivateItem = onActivateItem }
    }
    var onDeleteItem: ((UUID) -> Void)? {
        didSet { viewController.onDeleteItem = onDeleteItem }
    }
    var onTogglePin: ((UUID) -> Void)? {
        didSet { viewController.onTogglePin = onTogglePin }
    }
    var onRequestPasteboardAccess: (() -> Void)? {
        didSet { viewController.onRequestPasteboardAccess = onRequestPasteboardAccess }
    }
    var onPositionChanged: ((EdgePosition) -> Void)?

    init() {
        let saved = UserDefaults.standard.string(forKey: "edgePosition")
        position = EdgePosition(rawValue: saved ?? "") ?? .bottom

        panel = ClipboardPanel(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 184),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.animationBehavior = .utilityWindow

        let content = viewController.view
        panel.contentView = GlassContainerFactory.make(contentView: content)
        panel.contentView?.frame = NSRect(origin: .zero, size: panel.frame.size)
        viewController.setPosition(position)

        panel.onResignKey = { [weak self] in
            Task { @MainActor [weak self] in
                await Task.yield()
                self?.dismissForOutsideClick()
            }
        }

        viewController.onPositionChanged = { [weak self] position in
            self?.setPosition(position)
        }
        viewController.onClose = { [weak self] in self?.hide() }
        viewController.onVisibleItemCountChanged = { [weak self] _ in
            guard let self, self.panel.isVisible, !self.position.isHorizontal else { return }
            self.positionPanel()
        }
        installKeyMonitor()
        installOutsideClickMonitors()
    }

    isolated deinit {
        imageReleaseTask?.cancel()
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
    }

    func update(items: [ClipboardItem]) {
        viewController.update(items: items)
    }

    func setPasteboardAccessState(_ state: PasteboardAccessState) {
        viewController.setPasteboardAccessState(state)
    }

    func toggle(previousApplication: NSRunningApplication? = nil) {
        panel.isVisible ? hide() : show(previousApplication: previousApplication)
    }

    func show(previousApplication: NSRunningApplication? = nil) {
        imageReleaseTask?.cancel()
        imageReleaseTask = nil
        let frontmost = previousApplication ?? NSWorkspace.shared.frontmostApplication
        if frontmost?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            self.previousApplication = frontmost
        }
        positionPanel()
        viewController.restoreImageResourcesIfNeeded()
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        viewController.resetForPresentation()
        panel.makeKey()
        viewController.focusCards()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.08
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        _ = hideAndReturnPreviousApplication()
    }

    @discardableResult
    func hideAndReturnPreviousApplication() -> NSRunningApplication? {
        let application = previousApplication
        isDismissing = true
        panel.orderOut(nil)
        scheduleImageResourceRelease()
        application?.activate(options: [])
        previousApplication = nil
        isDismissing = false
        return application
    }

    func setPosition(_ position: EdgePosition) {
        self.position = position
        UserDefaults.standard.set(position.rawValue, forKey: "edgePosition")
        viewController.setPosition(position)
        if panel.isVisible { positionPanel() }
        onPositionChanged?(position)
    }

    func returnToPreviousApplication() {
        previousApplication?.activate(options: [])
    }

    private func dismissForOutsideClick() {
        guard panel.isVisible, !isDismissing else { return }
        isDismissing = true
        panel.orderOut(nil)
        scheduleImageResourceRelease()
        previousApplication = nil
        isDismissing = false
    }

    private func scheduleImageResourceRelease() {
        imageReleaseTask?.cancel()
        imageReleaseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard let self, !Task.isCancelled, !panel.isVisible else { return }
            viewController.releaseImageResources()
            imageReleaseTask = nil
        }
    }

    private func positionPanel() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        let margin: CGFloat = 8
        let horizontalHeight: CGFloat = 184
        let panelFrame: NSRect

        switch position {
        case .bottom:
            panelFrame = NSRect(
                x: visible.minX + margin,
                y: visible.minY + margin,
                width: visible.width - margin * 2,
                height: horizontalHeight
            )
        case .top:
            panelFrame = NSRect(
                x: visible.minX + margin,
                y: visible.maxY - horizontalHeight - margin,
                width: visible.width - margin * 2,
                height: horizontalHeight
            )
        case .left, .right:
            let maximumHeight = min(680, visible.height - margin * 2)
            let height = viewController.preferredSidePanelHeight(maximum: maximumHeight)
            let x = position == .left
                ? visible.minX + margin
                : visible.maxX - 320 - margin
            panelFrame = NSRect(
                x: x,
                y: visible.midY - height / 2,
                width: 320,
                height: height
            )
        }
        panel.setFrame(
            panelFrame,
            display: true,
            animate: panel.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        )
    }

    private func installKeyMonitor() {
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel.isVisible else { return event }

            if event.modifierFlags.contains(.command),
               let number = Int(event.charactersIgnoringModifiers ?? ""),
               (1...9).contains(number) {
                self.viewController.activateShortcut(number)
                return nil
            }

            switch event.keyCode {
            case 53:
                self.hide()
                return nil
            case 123, 126:
                self.viewController.selectNext(delta: -1)
                return nil
            case 124, 125:
                self.viewController.selectNext(delta: 1)
                return nil
            case 36, 76:
                self.viewController.activateSelected(
                    plainText: event.modifierFlags.contains(.option)
                )
                return nil
            case 51, 117:
                if !self.viewController.isEditingSearch() {
                    self.viewController.deleteSelected()
                    return nil
                }
            case 35:
                if event.modifierFlags.contains(.command) {
                    self.viewController.togglePinSelected()
                    return nil
                }
            default:
                break
            }

            if !self.viewController.isEditingSearch(),
               let characters = event.characters,
               !characters.isEmpty,
               characters.unicodeScalars.allSatisfy({
                   !CharacterSet.controlCharacters.contains($0)
               }) {
                self.viewController.focusSearch()
            }
            return event
        }
    }

    private func installOutsideClickMonitors() {
        let mouseEvents: NSEvent.EventTypeMask = [
            .leftMouseDown,
            .rightMouseDown,
            .otherMouseDown
        ]
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mouseEvents) { [weak self] event in
            guard let self, panel.isVisible, event.window !== panel else { return event }
            dismissForOutsideClick()
            return event
        }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: mouseEvents) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.dismissForOutsideClick()
            }
        }
    }

}
