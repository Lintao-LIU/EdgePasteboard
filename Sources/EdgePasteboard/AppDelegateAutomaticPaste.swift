import AppKit
import ApplicationServices

@MainActor
extension AppDelegate {
    func postEventAccessGranted() -> Bool {
        AutomaticPasteAuthorization.isGranted()
    }

    @discardableResult
    func requestAutomaticPasteAccess() -> Bool {
        didRequestPostEventThisSession = true
        let granted = AutomaticPasteAuthorization.request()
        automaticPasteAvailable = granted
        updateAutomaticPastePresentation(granted)
        onboardingController?.refreshIfVisible()
        writeDiagnostic("automatic-paste-request-granted=\(granted)")
        return granted
    }

    func refreshAutomaticPasteAccessInBackground() {
        Task { @MainActor [weak self] in
            let granted = await Task.detached(priority: .utility) {
                AutomaticPasteAuthorization.isGranted()
            }.value
            guard let self else { return }
            automaticPasteAvailable = granted
            updateAutomaticPastePresentation(granted)
            onboardingController?.refreshIfVisible()
        }
    }

    func updateOperationSoundsPresentation() {
        operationSoundsItem?.title = operationSoundsEnabled ? "操作音效：已启用" : "操作音效"
        operationSoundsItem?.state = operationSoundsEnabled ? .on : .off
    }

    func pasteIntoPreviousApplicationIfAuthorized(_ target: NSRunningApplication?) {
        guard automaticPasteEnabled else {
            writeDiagnostic("automatic-paste-aborted=preference-disabled")
            statusHUD.show("已复制；可在菜单中启用自动粘贴")
            return
        }
        var canPost = postEventAccessGranted()
        if !canPost, !didRequestPostEventThisSession {
            canPost = requestAutomaticPasteAccess()
        }
        automaticPasteAvailable = canPost
        updateAutomaticPastePresentation(canPost)
        guard canPost else {
            writeDiagnostic("automatic-paste-aborted=post-event-not-authorized")
            statusHUD.show("已复制；请从菜单打开自动粘贴权限设置")
            return
        }
        guard let target, !target.isTerminated else {
            writeDiagnostic("automatic-paste-aborted=target-unavailable")
            statusHUD.show("已复制，请按 ⌘V")
            return
        }
        writeDiagnostic(
            "automatic-paste-target=\(target.bundleIdentifier ?? target.localizedName ?? "unknown")"
        )
        waitForApplicationActivation(target, attemptsRemaining: 20)
    }

    func waitForApplicationActivation(
        _ target: NSRunningApplication,
        attemptsRemaining: Int
    ) {
        guard !target.isTerminated else {
            statusHUD.show("已复制，请按 ⌘V")
            return
        }

        let isExpectedFrontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier
            == target.processIdentifier
        if target.isActive, isExpectedFrontmost {
            postPasteShortcut(to: target)
            return
        }

        guard attemptsRemaining > 0 else {
            writeDiagnostic("automatic-paste-aborted=target-not-active")
            statusHUD.show("已复制，请按 ⌘V")
            return
        }
        target.activate(options: [])
        Task { @MainActor [weak self, weak target] in
            try? await Task.sleep(for: .milliseconds(50))
            guard let self, let target else { return }
            waitForApplicationActivation(target, attemptsRemaining: attemptsRemaining - 1)
        }
    }

    func postPasteShortcut(to target: NSRunningApplication) {
        guard target.isActive,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier else {
            writeDiagnostic("automatic-paste-aborted=focus-changed-before-post")
            statusHUD.show("已复制，请按 ⌘V")
            return
        }
        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false) else {
            writeDiagnostic("automatic-paste-aborted=event-creation-failed")
            statusHUD.show("已复制，请按 ⌘V")
            return
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cgSessionEventTap)
        keyUp.post(tap: .cgSessionEventTap)
        soundPlayer.playPaste()
        writeDiagnostic("automatic-paste-posted=true")
    }

    func onboarding() -> OnboardingWindowController {
        if let onboardingController { return onboardingController }
        let controller = OnboardingWindowController()
        controller.pasteboardState = { [weak self] in self?.monitor.accessState ?? .needsUserAction }
        controller.automaticPasteAvailable = { [weak self] in
            self?.postEventAccessGranted() ?? false
        }
        controller.automaticPasteEnabled = { [weak self] in
            self?.automaticPasteEnabled ?? false
        }
        controller.currentPosition = { [weak self] in self?.savedPosition ?? .bottom }
        controller.onRequestPasteboardAccess = { [weak self] in
            self?.monitor.requestAccessFromUser()
            self?.refreshPermissionMenus()
        }
        controller.onOpenPrivacySettings = { [weak self] in self?.openPrivacySettings() }
        controller.onRequestAutomaticPaste = { [weak self] in
            guard let self else { return }
            setAutomaticPasteEnabled(true)
            if !requestAutomaticPasteAccess() {
                statusHUD.show("请打开系统设置并允许 Edge Pasteboard")
                openAutomaticPasteSettings()
            }
        }
        controller.onOpenAutomaticPasteSettings = { [weak self] in
            self?.openAutomaticPasteSettings()
        }
        controller.onDisableAutomaticPaste = { [weak self] in
            guard let self else { return }
            setAutomaticPasteEnabled(false)
            updateAutomaticPastePresentation(postEventAccessGranted())
        }
        controller.onRefreshAuthorizationStates = { [weak self] in
            self?.refreshPermissionMenus()
        }
        controller.onPositionChanged = { [weak self] position in
            UserDefaults.standard.set(position.rawValue, forKey: "edgePosition")
            self?.panelController?.setPosition(position)
            self?.updatePositionMenu(position)
        }
        onboardingController = controller
        return controller
    }

}
