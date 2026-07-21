import AppKit
import Foundation

@MainActor
private final class ClipboardCardTextField: NSTextField {
    func configureAsNonInteractive() {
        isEditable = false
        isSelectable = false
        refusesFirstResponder = true
    }

    override var acceptsFirstResponder: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }
}

@MainActor
private final class ClipboardCardContentView: NSView {
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }

    override func mouseDown(with event: NSEvent) {
        var ancestor = superview
        while let view = ancestor {
            if let collectionView = view as? NSCollectionView {
                collectionView.mouseDown(with: event)
                return
            }
            ancestor = view.superview
        }
        super.mouseDown(with: event)
    }
}

@MainActor
private class ClipboardCardBodyView: NSView {
    func configure(with item: ClipboardItem) {}

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
    }
}

@MainActor
private class TextualCardBodyView: ClipboardCardBodyView {
    private let symbolView = NSImageView()
    private let label = ClipboardCardTextField(wrappingLabelWithString: "")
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
        label.configureAsNonInteractive()
        label.maximumNumberOfLines = 4
        label.lineBreakMode = .byWordWrapping
        label.cell?.truncatesLastVisibleLine = true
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
        setAccessibilityLabel(L10n.text(
            "accessibility.card-content.format",
            item.kind.title,
            item.content
        ))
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
            accessibilityDescription: L10n.text("accessibility.image-unavailable")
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
        setAccessibilityLabel(image == nil
            ? L10n.text("accessibility.image-loading")
            : item.displayTitle
        )
        guard image == nil else { return }
        ImageThumbnailCache.shared.requestImage(for: item) { [weak self] image in
            guard let self, representedItemID == item.id else { return }
            imageLayer.contents = image
            fallbackView.isHidden = image != nil
            setAccessibilityLabel(image == nil
                ? L10n.text("accessibility.image-unavailable")
                : item.displayTitle
            )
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
    private let nameLabel = ClipboardCardTextField(wrappingLabelWithString: "")
    private let stateLabel = ClipboardCardTextField(labelWithString: "")
    private var representedItemID: UUID?
    private var availabilityTask: Task<Void, Never>?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false

        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false

        nameLabel.font = .systemFont(ofSize: 13.5, weight: .medium)
        nameLabel.textColor = .labelColor
        nameLabel.configureAsNonInteractive()
        nameLabel.maximumNumberOfLines = 2
        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        stateLabel.font = .systemFont(ofSize: 10.5)
        stateLabel.textColor = .secondaryLabelColor
        stateLabel.configureAsNonInteractive()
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
        setAccessibilityLabel(L10n.text("accessibility.file.format", name))

        guard let path else { return }
        availabilityTask = Task { @MainActor [weak self] in
            let isAvailable = await Task.detached(priority: .utility) {
                FileManager.default.fileExists(atPath: path)
            }.value
            guard let self, !Task.isCancelled, representedItemID == item.id else { return }
            stateLabel.stringValue = isAvailable
                ? ""
                : L10n.text("accessibility.file-unavailable")
            stateLabel.isHidden = isAvailable
            setAccessibilityLabel(isAvailable
                ? L10n.text("accessibility.file.format", name)
                : L10n.text("accessibility.file-unavailable.format", name)
            )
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
final class ClipboardCardItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("ClipboardCardItem")

    private let contentRoot = ClipboardCardContentView()
    private let bodyHost = NSView()
    private let sourceIconView = NSImageView()
    private let timeLabel = ClipboardCardTextField(labelWithString: "")
    private let shortcutLabel = ClipboardCardTextField(labelWithString: "")
    private let pinView = NSImageView()
    private var bodyView: ClipboardCardBodyView?
    private var currentKind: ClipboardKind?
    private var currentUsesImagePreview = false
    private var standardBodyConstraints: [NSLayoutConstraint] = []
    private var imageBodyConstraints: [NSLayoutConstraint] = []
    private var isImageCard = false
    private var representedItemID: UUID?

    override func loadView() {
        contentRoot.wantsLayer = true
        contentRoot.layer?.cornerRadius = ClipboardCardMetrics.cornerRadius
        contentRoot.layer?.cornerCurve = .continuous
        contentRoot.layer?.borderWidth = 1

        if #available(macOS 26.0, *) {
            let glassView = NSGlassEffectView(frame: .zero)
            glassView.cornerRadius = ClipboardCardMetrics.cornerRadius
            glassView.style = .regular
            glassView.contentView = contentRoot
            view = glassView
        } else {
            contentRoot.layer?.masksToBounds = true
            view = contentRoot
        }

        bodyHost.translatesAutoresizingMaskIntoConstraints = false

        sourceIconView.imageScaling = .scaleProportionallyUpOrDown
        sourceIconView.translatesAutoresizingMaskIntoConstraints = false
        sourceIconView.wantsLayer = true
        sourceIconView.layer?.cornerRadius = 4
        sourceIconView.layer?.cornerCurve = .continuous

        timeLabel.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
        timeLabel.textColor = .secondaryLabelColor
        timeLabel.configureAsNonInteractive()
        timeLabel.translatesAutoresizingMaskIntoConstraints = false

        shortcutLabel.font = .monospacedSystemFont(ofSize: 10.5, weight: .semibold)
        shortcutLabel.textColor = .secondaryLabelColor
        shortcutLabel.configureAsNonInteractive()
        shortcutLabel.alignment = .right
        shortcutLabel.translatesAutoresizingMaskIntoConstraints = false

        pinView.image = NSImage(
            systemSymbolName: "pin.fill",
            accessibilityDescription: L10n.text("accessibility.pinned")
        )
        pinView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 9, weight: .semibold)
        pinView.contentTintColor = .secondaryLabelColor
        pinView.translatesAutoresizingMaskIntoConstraints = false

        contentRoot.addSubview(bodyHost)
        contentRoot.addSubview(timeLabel)
        contentRoot.addSubview(shortcutLabel)
        contentRoot.addSubview(pinView)
        contentRoot.addSubview(sourceIconView)

        standardBodyConstraints = [
            bodyHost.leadingAnchor.constraint(
                equalTo: contentRoot.leadingAnchor,
                constant: ClipboardCardMetrics.horizontalInset
            ),
            bodyHost.trailingAnchor.constraint(equalTo: sourceIconView.leadingAnchor, constant: -8),
            bodyHost.topAnchor.constraint(
                equalTo: contentRoot.topAnchor,
                constant: ClipboardCardMetrics.verticalInset
            ),
            bodyHost.bottomAnchor.constraint(equalTo: timeLabel.topAnchor, constant: -7)
        ]
        imageBodyConstraints = [
            bodyHost.leadingAnchor.constraint(equalTo: contentRoot.leadingAnchor, constant: 7),
            bodyHost.trailingAnchor.constraint(equalTo: contentRoot.trailingAnchor, constant: -7),
            bodyHost.topAnchor.constraint(equalTo: contentRoot.topAnchor, constant: 7),
            bodyHost.bottomAnchor.constraint(equalTo: contentRoot.bottomAnchor, constant: -7)
        ]

        NSLayoutConstraint.activate(standardBodyConstraints + [
            sourceIconView.topAnchor.constraint(equalTo: contentRoot.topAnchor, constant: 9),
            sourceIconView.trailingAnchor.constraint(equalTo: contentRoot.trailingAnchor, constant: -10),
            sourceIconView.widthAnchor.constraint(equalToConstant: ClipboardCardMetrics.sourceIconSize),
            sourceIconView.heightAnchor.constraint(equalToConstant: ClipboardCardMetrics.sourceIconSize),
            timeLabel.leadingAnchor.constraint(
                equalTo: contentRoot.leadingAnchor,
                constant: ClipboardCardMetrics.horizontalInset
            ),
            timeLabel.bottomAnchor.constraint(
                equalTo: contentRoot.bottomAnchor,
                constant: -ClipboardCardMetrics.footerBottom
            ),
            timeLabel.trailingAnchor.constraint(lessThanOrEqualTo: pinView.leadingAnchor, constant: -5),
            shortcutLabel.trailingAnchor.constraint(
                equalTo: contentRoot.trailingAnchor,
                constant: -ClipboardCardMetrics.horizontalInset
            ),
            shortcutLabel.bottomAnchor.constraint(
                equalTo: contentRoot.bottomAnchor,
                constant: -ClipboardCardMetrics.footerBottom
            ),
            shortcutLabel.leadingAnchor.constraint(greaterThanOrEqualTo: pinView.trailingAnchor, constant: 5),
            pinView.centerXAnchor.constraint(equalTo: contentRoot.centerXAnchor),
            pinView.centerYAnchor.constraint(equalTo: timeLabel.centerYAnchor),
            pinView.widthAnchor.constraint(equalToConstant: 11),
            pinView.heightAnchor.constraint(equalToConstant: 11)
        ])
        updateSelectionAppearance()
    }

    func configure(with item: ClipboardItem, shortcut: Int) {
        representedItemID = item.id
        view.setAccessibilityElement(true)
        view.setAccessibilityIdentifier("clipboard-card-\(shortcut)")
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
        contentRoot.toolTip = usesImagePreview ? nil : item.content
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
        let sourceName = item.sourceDisplayName
        sourceIconView.toolTip = L10n.text("accessibility.source.format", sourceName)
        sourceIconView.setAccessibilityElement(true)
        sourceIconView.setAccessibilityLabel(L10n.text("accessibility.source.format", sourceName))

        let cardDescription = L10n.text(
            "accessibility.card-summary.format",
            item.kind.title,
            item.displayTitle,
            item.relativeTime
        )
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
        view.setAccessibilityIdentifier(nil)
        sourceIconView.image = nil
        sourceIconView.toolTip = nil
        contentRoot.toolTip = nil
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
        timeLabel.textColor = imageCard ? .white : .secondaryLabelColor
        shortcutLabel.textColor = imageCard ? .white : .secondaryLabelColor
        pinView.contentTintColor = imageCard ? .white : .secondaryLabelColor
    }

    private func updateSelectionAppearance() {
        guard isViewLoaded else { return }
        view.setAccessibilitySelected(isSelected)
        if #available(macOS 26.0, *), let glassView = view as? NSGlassEffectView {
            contentRoot.layer?.backgroundColor = NSColor.clear.cgColor
            glassView.tintColor = isSelected
                ? NSColor.controlAccentColor.withAlphaComponent(0.2)
                : nil
            contentRoot.layer?.borderWidth = isSelected ? 2 : 0.75
            contentRoot.layer?.borderColor = isSelected
                ? NSColor.controlAccentColor.cgColor
                : NSColor.separatorColor.withAlphaComponent(0.3).cgColor
            return
        }
        if isSelected {
            contentRoot.layer?.borderWidth = 2
            contentRoot.layer?.borderColor = NSColor.controlAccentColor.cgColor
            contentRoot.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.12).cgColor
        } else {
            contentRoot.layer?.borderWidth = 1
            contentRoot.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.5).cgColor
            contentRoot.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.62).cgColor
        }
    }
}
