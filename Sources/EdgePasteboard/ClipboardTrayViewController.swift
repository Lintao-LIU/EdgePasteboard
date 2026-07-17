import AppKit
import Foundation

@MainActor
final class ClipboardCollectionView: NSCollectionView {
    var onDoubleClickItem: ((IndexPath) -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let clickedIndexPath = indexPathForItem(at: location)
        super.mouseDown(with: event)
        handleClick(at: clickedIndexPath, clickCount: event.clickCount)
    }

    func handleClick(at indexPath: IndexPath?, clickCount: Int) {
        guard clickCount == 2, let indexPath else { return }
        onDoubleClickItem?(indexPath)
    }
}

@MainActor
private final class ClipboardEmptyStateView: NSView {
    let button = NSButton(title: L10n.text("clipboard.show-all"), target: nil, action: nil)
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
        button.setAccessibilityLabel(L10n.text("accessibility.show-all-clipboard-items"))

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
            titleLabel.stringValue = L10n.text("clipboard.empty.no-matches")
        } else if let kind {
            symbolView.image = NSImage(systemSymbolName: kind.symbolName, accessibilityDescription: nil)
            titleLabel.stringValue = L10n.text("clipboard.empty.no-kind.format", kind.title)
        } else {
            symbolView.image = NSImage(systemSymbolName: "clipboard", accessibilityDescription: nil)
            titleLabel.stringValue = L10n.text("clipboard.empty.history")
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
        labels: [
            L10n.text("clipboard.kind.all"),
            ClipboardKind.text.title,
            ClipboardKind.image.title,
            ClipboardKind.link.title,
            ClipboardKind.file.title,
            ClipboardKind.code.title
        ],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let kindPopup = NSPopUpButton()
    private let positionPopup = NSPopUpButton()
    private let privacyLabel = NSButton(
        title: L10n.text("clipboard.local-only"),
        target: nil,
        action: nil
    )
    private let collectionView = ClipboardCollectionView()
    private let scrollView = NSScrollView()
    private let emptyStateView = ClipboardEmptyStateView(frame: .zero)
    private let flowLayout = NSCollectionViewFlowLayout()
    private let toolbar = NSStackView()
    private let toolbarSpacer = NSView()
    private let keyboardHint = NSTextField(
        labelWithString: L10n.text("clipboard.keyboard-hint.paste")
    )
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

        searchField.placeholderString = L10n.text("clipboard.search-placeholder")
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

        kindPopup.addItems(withTitles: [
            L10n.text("clipboard.kind.all"),
            ClipboardKind.text.title,
            ClipboardKind.image.title,
            ClipboardKind.link.title,
            ClipboardKind.file.title,
            ClipboardKind.code.title
        ])
        kindPopup.controlSize = .small
        kindPopup.target = self
        kindPopup.action = #selector(kindChanged)
        kindPopup.isHidden = true
        kindPopup.widthAnchor.constraint(equalToConstant: 68).isActive = true

        positionPopup.addItems(withTitles: EdgePosition.allCases.map(\.title))
        positionPopup.controlSize = .small
        positionPopup.target = self
        positionPopup.action = #selector(positionChanged)
        positionPopup.widthAnchor.constraint(equalToConstant: 88).isActive = true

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
        toolbar.addArrangedSubview(toolbarSpacer)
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
        collectionView.onDoubleClickItem = { [weak self] indexPath in
            self?.activateItem(at: indexPath)
        }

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
            ? L10n.text("clipboard.keyboard-hint.paste")
            : L10n.text("clipboard.keyboard-hint.copy")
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
        toolbarSpacer.isHidden = !horizontal
        toolbar.spacing = horizontal ? 8 : 6
        searchWidthConstraint?.constant = horizontal ? 170 : 94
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

    func activateItem(at indexPath: IndexPath) {
        guard visibleItems.indices.contains(indexPath.item) else { return }
        onActivateItem?(visibleItems[indexPath.item], false)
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
            horizontalTitle = L10n.text("clipboard.local-only")
        case .needsUserAction:
            symbolName = "hand.raised"
            horizontalTitle = L10n.text("permission.clipboard.allow")
        case .denied:
            symbolName = "exclamationmark.shield"
            horizontalTitle = L10n.text("permission.clipboard.denied.short")
        }
        privacyLabel.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
        privacyLabel.title = currentPosition.isHorizontal ? horizontalTitle : ""
        privacyLabel.isEnabled = pasteboardAccessState != .available
        privacyLabel.toolTip = L10n.text(
            "permission.clipboard.summary.format",
            pasteboardAccessState.title,
            pasteboardAccessState.detail
        )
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
