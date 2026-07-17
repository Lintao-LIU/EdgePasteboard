import AppKit
import ServiceManagement

@MainActor
extension AppDelegate {
    func observeFrontmostApplication() {
        captureExternalApplicationIfPossible()
        workspaceActivationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication else { return }
            Task { @MainActor [weak self] in
                self?.rememberExternalApplication(application)
            }
        }
    }

    func captureExternalApplicationIfPossible() {
        guard let application = NSWorkspace.shared.frontmostApplication else { return }
        rememberExternalApplication(application)
    }

    func rememberExternalApplication(_ application: NSRunningApplication) {
        guard application.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !application.isTerminated else { return }
        lastExternalApplication = application
    }

    func warmUpDeferredState() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard let self else { return }
            _ = ensurePanelController()
            soundPlayer.prepare()
            monitor.refreshAccessState()
            let canPost = await Task.detached(priority: .utility) {
                AutomaticPasteAuthorization.isGranted()
            }.value
            automaticPasteAvailable = canPost
            updateAutomaticPastePresentation(canPost)
            let loginStatus = await Task.detached(priority: .utility) {
                SMAppService.mainApp.status
            }.value
            updateLoginItem(loginStatus)
        }
    }
}
