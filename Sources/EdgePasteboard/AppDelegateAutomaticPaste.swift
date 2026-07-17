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
        operationSoundsItem?.title = operationSoundsEnabled
            ? L10n.text("menu.operation-sounds.enabled")
            : L10n.text("menu.operation-sounds")
        operationSoundsItem?.state = operationSoundsEnabled ? .on : .off
    }

    func pasteIntoPreviousApplicationIfAuthorized(_ target: NSRunningApplication?) {
        guard automaticPasteEnabled else {
            writeDiagnostic("automatic-paste-aborted=preference-disabled")
            statusHUD.show(L10n.text("hud.copied.enable-automatic-paste"))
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
            statusHUD.show(L10n.text("hud.copied.authorize-automatic-paste"))
            return
        }
        guard let target, !target.isTerminated else {
            writeDiagnostic("automatic-paste-aborted=target-unavailable")
            statusHUD.show(L10n.text("hud.copied.press-paste"))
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
            statusHUD.show(L10n.text("hud.copied.press-paste"))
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
            statusHUD.show(L10n.text("hud.copied.press-paste"))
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
            statusHUD.show(L10n.text("hud.copied.press-paste"))
            return
        }
        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false) else {
            writeDiagnostic("automatic-paste-aborted=event-creation-failed")
            statusHUD.show(L10n.text("hud.copied.press-paste"))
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
                statusHUD.show(L10n.text("hud.open-settings-allow-app"))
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
