import AppKit
import Foundation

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
        panel.hasShadow = true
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
            let clickedInsidePanel = self?.currentMouseEventIsInsidePanel() ?? false
            Task { @MainActor [weak self] in
                await Task.yield()
                guard let self, panel.isVisible else { return }
                if clickedInsidePanel {
                    panel.makeKey()
                } else {
                    dismissForOutsideClick()
                }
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
            guard let self, panel.isVisible, !isMouseEventInsidePanel(event) else { return event }
            dismissForOutsideClick()
            return event
        }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: mouseEvents) { [weak self] _ in
            let mouseLocation = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                guard let self, !panel.frame.contains(mouseLocation) else { return }
                dismissForOutsideClick()
            }
        }
    }

    private func currentMouseEventIsInsidePanel() -> Bool {
        guard let event = NSApp.currentEvent else { return false }
        let mouseDownEvents: Set<NSEvent.EventType> = [
            .leftMouseDown,
            .rightMouseDown,
            .otherMouseDown
        ]
        guard mouseDownEvents.contains(event.type) else { return false }
        return isMouseEventInsidePanel(event)
    }

    private func isMouseEventInsidePanel(_ event: NSEvent) -> Bool {
        let screenLocation = event.window?.convertPoint(toScreen: event.locationInWindow)
            ?? event.locationInWindow
        return Self.isPanelInteraction(
            eventWindow: event.window,
            panel: panel,
            screenLocation: screenLocation
        )
    }

    static func isPanelInteraction(
        eventWindow: NSWindow?,
        panel: NSWindow,
        screenLocation: NSPoint
    ) -> Bool {
        eventWindow === panel || panel.frame.contains(screenLocation)
    }

}
