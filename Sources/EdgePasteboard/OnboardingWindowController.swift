import AppKit
import QuartzCore

@MainActor
final class OnboardingWindowController: NSWindowController, NSWindowDelegate {
    static let completionKey = "didCompleteOnboarding"

    var pasteboardState: () -> PasteboardAccessState = { .needsUserAction }
    var automaticPasteAvailable: () -> Bool = { false }
    var automaticPasteEnabled: () -> Bool = { false }
    var currentPosition: () -> EdgePosition = { .bottom }
    var onRequestPasteboardAccess: (() -> Void)?
    var onOpenPrivacySettings: (() -> Void)?
    var onRequestAutomaticPaste: (() -> Void)?
    var onOpenAutomaticPasteSettings: (() -> Void)?
    var onDisableAutomaticPaste: (() -> Void)?
    var onRefreshAuthorizationStates: (() -> Void)?
    var onPositionChanged: ((EdgePosition) -> Void)?
    var onFinish: (() -> Void)?

    private let contentStack = NSStackView()
    private let pageControl = NSPageController()
    private var step = 0
    private var authorizationRefreshTask: Task<Void, Never>?
    private var lastRenderedPasteboardState: PasteboardAccessState?
    private var lastRenderedAutomaticPasteAvailable: Bool?
    private var lastRenderedAutomaticPasteEnabled: Bool?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 410),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.text("onboarding.window-title")
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        configureWindow()
    }

    required init?(coder: NSCoder) {
        nil
    }

    func show(step requestedStep: Int = 0) {
        step = min(max(requestedStep, 0), 3)
        renderStep()
        startAuthorizationRefreshTask()
        showWindow(nil)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func refreshIfVisible() {
        guard window?.isVisible == true else { return }
        refreshAuthorizationStateIfNeeded(force: true)
    }

    private func configureWindow() {
        guard let window else { return }
        window.delegate = self
        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        window.contentView = root

        contentStack.orientation = .vertical
        contentStack.alignment = .centerX
        contentStack.spacing = 18
        contentStack.edgeInsets = NSEdgeInsets(top: 36, left: 42, bottom: 28, right: 42)
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(contentStack)

        NSLayoutConstraint.activate([
            contentStack.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            contentStack.topAnchor.constraint(equalTo: root.topAnchor),
            contentStack.bottomAnchor.constraint(equalTo: root.bottomAnchor)
        ])
    }

    private func renderStep(animated: Bool = false) {
        let shouldAnimate = animated
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if shouldAnimate { contentStack.alphaValue = 0 }
        contentStack.arrangedSubviews.forEach {
            contentStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        switch step {
        case 0: renderWelcome()
        case 1: renderPasteboardPermission()
        case 2: renderAutomaticPaste()
        default: renderShortcuts()
        }
        if shouldAnimate {
            contentStack.layoutSubtreeIfNeeded()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                contentStack.animator().alphaValue = 1
            }
        } else {
            contentStack.alphaValue = 1
        }
    }

    private func renderWelcome() {
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.setAccessibilityLabel(L10n.text("accessibility.app-icon"))
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 94),
            icon.heightAnchor.constraint(equalToConstant: 94)
        ])
        contentStack.addArrangedSubview(icon)
        contentStack.addArrangedSubview(titleLabel("Edge Pasteboard"))
        contentStack.addArrangedSubview(bodyLabel(L10n.text("onboarding.welcome.body")))
        contentStack.addArrangedSubview(noteLabel(L10n.text("onboarding.welcome.privacy")))
        contentStack.addArrangedSubview(NSView())
        contentStack.addArrangedSubview(primaryButton(
            L10n.text("common.continue"),
            action: #selector(nextStep)
        ))
    }

    private func renderPasteboardPermission() {
        let state = pasteboardState()
        let available = state == .available
        lastRenderedPasteboardState = state

        contentStack.addArrangedSubview(symbolView(
            available ? "checkmark.circle.fill" : "doc.on.clipboard",
            accessibilityLabel: L10n.text("onboarding.clipboard-access.title")
        ))
        contentStack.addArrangedSubview(titleLabel(L10n.text("onboarding.clipboard-access.title")))
        contentStack.addArrangedSubview(bodyLabel(
            L10n.text("onboarding.clipboard-access.body")
        ))
        let stateLabel = noteLabel(available
            ? L10n.text("onboarding.clipboard-access.authorized")
            : L10n.text("onboarding.clipboard-access.state.format", state.title, state.detail)
        )
        stateLabel.setAccessibilityIdentifier("pasteboardAuthorizationStatus")
        if available {
            stateLabel.textColor = .systemGreen
            stateLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        }
        stateLabel.setAccessibilityLabel(L10n.text(
            "permission.clipboard.summary.format",
            state.title,
            state.detail
        ))
        contentStack.addArrangedSubview(stateLabel)
        contentStack.addArrangedSubview(NSView())

        let buttons = buttonRow()
        let requestTitle = available
            ? L10n.text("common.continue")
            : (state == .denied
                ? L10n.text("common.open-system-settings")
                : L10n.text("permission.clipboard.allow"))
        let request = NSButton(
            title: requestTitle,
            target: self,
            action: available ? #selector(nextStep) : #selector(requestPasteboard)
        )
        request.bezelStyle = .rounded
        request.keyEquivalent = "\r"
        request.setAccessibilityLabel(requestTitle)
        buttons.addArrangedSubview(request)
        if !available {
            buttons.addArrangedSubview(secondaryButton(
                L10n.text("common.set-up-later"),
                action: #selector(nextStep)
            ))
        }
        contentStack.addArrangedSubview(buttons)
    }

    private func renderAutomaticPaste() {
        let available = automaticPasteAvailable()
        let enabled = automaticPasteEnabled()
        lastRenderedAutomaticPasteAvailable = available
        lastRenderedAutomaticPasteEnabled = enabled

        contentStack.addArrangedSubview(symbolView(
            available ? "checkmark.circle.fill" : "hand.tap",
            accessibilityLabel: L10n.text("accessibility.automatic-paste-settings")
        ))
        contentStack.addArrangedSubview(titleLabel(L10n.text("onboarding.automatic-paste.title")))
        contentStack.addArrangedSubview(bodyLabel(
            L10n.text("onboarding.automatic-paste.body")
        ))
        let status = noteLabel(available
            ? (enabled
                ? L10n.text("onboarding.automatic-paste.authorized-enabled")
                : L10n.text("onboarding.automatic-paste.authorized-disabled"))
            : L10n.text("onboarding.automatic-paste.authorization-help")
        )
        status.setAccessibilityIdentifier("automaticPasteAuthorizationStatus")
        if available {
            status.textColor = .systemGreen
            status.font = .systemFont(ofSize: 12, weight: .semibold)
        }
        contentStack.addArrangedSubview(status)
        contentStack.addArrangedSubview(NSView())

        let buttons = buttonRow()
        let enable = NSButton(
            title: available
                ? (enabled
                    ? L10n.text("common.continue")
                    : L10n.text("onboarding.automatic-paste.enable-and-continue"))
                : L10n.text("onboarding.automatic-paste.enable"),
            target: self,
            action: available && enabled
                ? #selector(nextStep)
                : #selector(requestAutomaticPaste)
        )
        enable.bezelStyle = .rounded
        enable.keyEquivalent = "\r"
        enable.setAccessibilityLabel(enable.title)
        enable.setAccessibilityIdentifier("automaticPastePrimaryAction")
        buttons.addArrangedSubview(enable)
        if !available {
            buttons.addArrangedSubview(secondaryButton(
                L10n.text("common.open-system-settings"),
                action: #selector(openAutomaticPasteSettings)
            ))
            buttons.addArrangedSubview(secondaryButton(
                L10n.text("onboarding.automatic-paste.not-now"),
                action: #selector(skipAutomaticPaste)
            ))
        }
        contentStack.addArrangedSubview(buttons)
    }

    private func startAuthorizationRefreshTask() {
        authorizationRefreshTask?.cancel()
        authorizationRefreshTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .milliseconds(500))
                } catch {
                    return
                }
                guard let self else { return }
                onRefreshAuthorizationStates?()
                refreshAuthorizationStateIfNeeded()
            }
        }
    }

    private func refreshAuthorizationStateIfNeeded(force: Bool = false) {
        guard window?.isVisible == true else { return }
        switch step {
        case 1:
            let state = pasteboardState()
            guard force || state != lastRenderedPasteboardState else { return }
            renderStep(animated: state != lastRenderedPasteboardState)
        case 2:
            let available = automaticPasteAvailable()
            let enabled = automaticPasteEnabled()
            guard force || available != lastRenderedAutomaticPasteAvailable
                    || enabled != lastRenderedAutomaticPasteEnabled else { return }
            let changed = available != lastRenderedAutomaticPasteAvailable
                || enabled != lastRenderedAutomaticPasteEnabled
            renderStep(animated: changed)
        default:
            if force { renderStep() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        authorizationRefreshTask?.cancel()
        authorizationRefreshTask = nil
    }

    private func renderShortcuts() {
        contentStack.addArrangedSubview(symbolView(
            "command",
            accessibilityLabel: L10n.text("accessibility.shortcut-settings")
        ))
        contentStack.addArrangedSubview(titleLabel(L10n.text("onboarding.shortcuts.title")))
        contentStack.addArrangedSubview(bodyLabel(
            L10n.text("onboarding.shortcuts.body")
        ))

        let positionLabel = NSTextField(
            labelWithString: L10n.text("onboarding.default-position")
        )
        positionLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        contentStack.addArrangedSubview(positionLabel)

        let positions = NSSegmentedControl(
            labels: EdgePosition.allCases.map(\.title),
            trackingMode: .selectOne,
            target: self,
            action: #selector(positionChanged(_:))
        )
        positions.selectedSegment = EdgePosition.allCases.firstIndex(of: currentPosition()) ?? 0
        positions.setAccessibilityLabel(L10n.text("onboarding.default-position"))
        contentStack.addArrangedSubview(positions)
        contentStack.addArrangedSubview(NSView())
        contentStack.addArrangedSubview(primaryButton(
            L10n.text("common.done"),
            action: #selector(finish)
        ))
    }

    private func titleLabel(_ value: String) -> NSTextField {
        let label = NSTextField(labelWithString: value)
        label.font = .systemFont(ofSize: 25, weight: .semibold)
        label.alignment = .center
        label.setAccessibilityRole(.staticText)
        return label
    }

    private func bodyLabel(_ value: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: value)
        label.font = .systemFont(ofSize: 14)
        label.textColor = .labelColor
        label.alignment = .center
        label.maximumNumberOfLines = 6
        label.widthAnchor.constraint(lessThanOrEqualToConstant: 410).isActive = true
        return label
    }

    private func noteLabel(_ value: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: value)
        label.font = .systemFont(ofSize: 12)
        label.textColor = .secondaryLabelColor
        label.alignment = .center
        label.maximumNumberOfLines = 3
        label.widthAnchor.constraint(lessThanOrEqualToConstant: 410).isActive = true
        return label
    }

    private func symbolView(_ name: String, accessibilityLabel: String) -> NSImageView {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        let view = NSImageView(image: image ?? NSImage())
        view.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 38, weight: .regular)
        view.contentTintColor = name == "checkmark.circle.fill" ? .systemGreen : .controlAccentColor
        view.setAccessibilityLabel(accessibilityLabel)
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: 52),
            view.heightAnchor.constraint(equalToConstant: 52)
        ])
        return view
    }

    private func buttonRow() -> NSStackView {
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        return row
    }

    private func primaryButton(_ title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        button.keyEquivalent = "\r"
        button.setAccessibilityLabel(title)
        return button
    }

    private func secondaryButton(_ title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        button.setAccessibilityLabel(title)
        return button
    }

    @objc private func nextStep() {
        step = min(step + 1, 3)
        renderStep(animated: true)
    }

    @objc private func requestPasteboard() {
        if pasteboardState() == .denied {
            onOpenPrivacySettings?()
        } else {
            onRequestPasteboardAccess?()
        }
        refreshAuthorizationStateIfNeeded(force: true)
    }

    @objc private func requestAutomaticPaste() {
        onRequestAutomaticPaste?()
        refreshAuthorizationStateIfNeeded(force: true)
    }

    @objc private func openAutomaticPasteSettings() {
        onOpenAutomaticPasteSettings?()
    }

    @objc private func skipAutomaticPaste() {
        onDisableAutomaticPaste?()
        nextStep()
    }

    @objc private func positionChanged(_ sender: NSSegmentedControl) {
        guard EdgePosition.allCases.indices.contains(sender.selectedSegment) else { return }
        onPositionChanged?(EdgePosition.allCases[sender.selectedSegment])
    }

    @objc private func finish() {
        UserDefaults.standard.set(true, forKey: Self.completionKey)
        authorizationRefreshTask?.cancel()
        authorizationRefreshTask = nil
        window?.orderOut(nil)
        onFinish?()
    }
}
