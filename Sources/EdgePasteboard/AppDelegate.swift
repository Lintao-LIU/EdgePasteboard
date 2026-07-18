import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor = ClipboardMonitor()
    let statusHUD = StatusHUDController()
    let soundPlayer = ClipboardSoundPlayer()
    let appUpdater = AppUpdateController()
    var panelController: ClipboardPanelController?
    var onboardingController: OnboardingWindowController?
    var latestItems: [ClipboardItem] = []
    var hotKey: GlobalHotKey?
    var workspaceActivationObserver: NSObjectProtocol?
    var lastExternalApplication: NSRunningApplication?
    var automaticPasteAvailable = false
    var automaticPasteEnabled = UserDefaults.standard.object(
        forKey: "automaticPasteEnabled"
    ) == nil ? false : UserDefaults.standard.bool(forKey: "automaticPasteEnabled")
    var operationSoundsEnabled = UserDefaults.standard.object(
        forKey: "operationSoundsEnabled"
    ) == nil ? true : UserDefaults.standard.bool(forKey: "operationSoundsEnabled")
    var didRequestPostEventThisSession = false
    var isChangingLanguage = false
    var statusItem: NSStatusItem?
    var recordingItem: NSMenuItem?
    var pasteboardAccessItem: NSMenuItem?
    var automaticPasteItem: NSMenuItem?
    var operationSoundsItem: NSMenuItem?
    var loginItem: NSMenuItem?
    var positionItems: [EdgePosition: NSMenuItem] = [:]
    var languageItems: [AppLanguagePreference: NSMenuItem] = [:]
    var historyRetentionItems: [HistoryRetention: NSMenuItem] = [:]
    var historyDisplayLimitItems: [HistoryDisplayLimit: NSMenuItem] = [:]
    var qaMenuHostWindow: NSWindow?
    var qaMenuButton: NSPopUpButton?

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyQAAppearanceOverrideIfRequested()
        NSApp.setActivationPolicy(.accessory)
        soundPlayer.isEnabled = operationSoundsEnabled
        configureStatusItem()
        configureHotKey()
        configureMonitor()
        observeFrontmostApplication()
        monitor.start()
        warmUpDeferredState()
        presentInitialExperienceIfNeeded()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        if let workspaceActivationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceActivationObserver)
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        monitor.refreshAccessState()
        refreshAutomaticPasteAccessInBackground()
    }

    private func configureHotKey() {
        let hotKey = GlobalHotKey { [weak self] in
            self?.togglePanel()
        }
        self.hotKey = hotKey
        writeDiagnostic("hotkey-registration-status=\(hotKey.registrationStatus)")
    }

    private func configureMonitor() {
        monitor.onItemsChanged = { [weak self] items in
            guard let self else { return }
            latestItems = items
            panelController?.update(items: items)
        }
        monitor.onAccessStateChanged = { [weak self] state in
            guard let self else { return }
            updatePasteboardAccessPresentation(state)
            panelController?.setPasteboardAccessState(state)
        }
        monitor.onItemCaptured = { [weak self] _ in
            self?.soundPlayer.playCopy()
        }
        monitor.onCaptureRejected = { [weak self] message in
            self?.statusHUD.show(message)
        }
        monitor.onHistoryRecovery = { [weak self] status in
            self?.statusHUD.show(status.userMessage)
        }
    }

    func ensurePanelController() -> ClipboardPanelController {
        if let panelController { return panelController }

        let controller = ClipboardPanelController()
        controller.onActivateItem = { [weak self] item, plainText in
            guard let self else { return }
            let target = controller.hideAndReturnPreviousApplication()
            monitor.restore(item, plainText: plainText) { [weak self] in
                self?.pasteIntoPreviousApplicationIfAuthorized(target)
            }
        }
        controller.onDeleteItem = { [weak self] id in self?.monitor.remove(id: id) }
        controller.onTogglePin = { [weak self] id in self?.monitor.togglePin(id: id) }
        controller.onPositionChanged = { [weak self] position in
            self?.updatePositionMenu(position)
        }
        controller.onRequestPasteboardAccess = { [weak self] in
            guard let self else { return }
            if monitor.accessState == .denied {
                onboarding().show(step: 1)
            } else {
                monitor.requestAccessFromUser()
                refreshPermissionMenus()
            }
        }
        controller.viewController.setAutomaticPasteAvailable(
            automaticPasteEnabled && automaticPasteAvailable
        )
        controller.setPasteboardAccessState(monitor.accessState)
        panelController = controller
        Task { @MainActor [weak self, weak controller] in
            await Task.yield()
            guard let self, let controller else { return }
            controller.update(items: latestItems)
        }
        return controller
    }

}
