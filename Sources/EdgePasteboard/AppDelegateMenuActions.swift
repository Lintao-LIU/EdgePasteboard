import AppKit
import ServiceManagement

@MainActor
extension AppDelegate {
    func openPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity") else { return }
        NSWorkspace.shared.open(url)
    }

    func openAutomaticPasteSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else { return }
        if !NSWorkspace.shared.open(url) {
            openPrivacySettings()
        }
    }

    func refreshLoginItem() {
        updateLoginItem(SMAppService.mainApp.status)
    }

    func updateLoginItem(_ status: SMAppService.Status) {
        loginItem?.state = status == .enabled ? .on : .off
        switch status {
        case .enabled:
            loginItem?.title = L10n.text("menu.launch-at-login.enabled")
        case .requiresApproval:
            loginItem?.title = L10n.text("menu.launch-at-login.needs-approval")
        default:
            loginItem?.title = L10n.text("menu.launch-at-login")
        }
    }

    func showError(title: String, error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: L10n.text("common.ok"))
        alert.runModal()
    }

    func writeDiagnostic(_ message: String) {
        guard ProcessInfo.processInfo.environment["EDGE_PASTEBOARD_DIAGNOSTICS"] == "1" else { return }
        FileHandle.standardError.write(Data("\(message)\n".utf8))
    }

    func togglePanel() {
        captureExternalApplicationIfPossible()
        ensurePanelController().toggle(previousApplication: lastExternalApplication)
    }

    @objc func showClipboard() {
        let target = lastExternalApplication
        Task { @MainActor [weak self] in
            await Task.yield()
            guard let self else { return }
            ensurePanelController().show(previousApplication: target)
        }
    }

    @objc func togglePause() {
        monitor.setPaused(!monitor.isPaused)
        pauseItem?.state = monitor.isPaused ? .on : .off
        pauseItem?.title = monitor.isPaused
            ? L10n.text("menu.resume-recording")
            : L10n.text("menu.pause-recording")
    }

    @objc func changePosition(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let position = EdgePosition(rawValue: rawValue) else { return }
        UserDefaults.standard.set(position.rawValue, forKey: "edgePosition")
        panelController?.setPosition(position)
        updatePositionMenu(position)
    }

    @objc func changeLanguage(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let language = AppLanguagePreference(rawValue: rawValue) else { return }
        changeLanguage(to: language)
    }

    func changeLanguage(to language: AppLanguagePreference) {
        guard !isChangingLanguage else { return }
        let previous = AppLanguageSettings.selectedLanguage()
        guard language != previous else { return }

        isChangingLanguage = true
        languageItems.values.forEach { $0.isEnabled = false }
        AppLanguageSettings.setLanguage(language)
        updateLanguageMenu(language)
        relaunchAfterLanguageChange(previousLanguage: previous)
    }

    private func relaunchAfterLanguageChange(previousLanguage: AppLanguagePreference) {
        let appURL = Bundle.main.bundleURL
        guard appURL.pathExtension.lowercased() == "app" else {
            restoreLanguageAfterRelaunchFailure(previousLanguage)
            return
        }

        let relauncher = Process()
        relauncher.executableURL = URL(fileURLWithPath: "/bin/sh")
        relauncher.arguments = [
            "-c",
            "sleep 0.5; exec /usr/bin/open -n \"$1\"",
            "EdgePasteboardLanguageRelaunch",
            appURL.path
        ]
        do {
            try relauncher.run()
            NSApp.terminate(nil)
        } catch {
            AppLanguageSettings.setLanguage(previousLanguage)
            updateLanguageMenu(previousLanguage)
            languageItems.values.forEach { $0.isEnabled = true }
            isChangingLanguage = false
            showError(title: L10n.text("error.language-restart.title"), error: error)
        }
    }

    private func restoreLanguageAfterRelaunchFailure(_ previousLanguage: AppLanguagePreference) {
        AppLanguageSettings.setLanguage(previousLanguage)
        updateLanguageMenu(previousLanguage)
        languageItems.values.forEach { $0.isEnabled = true }
        isChangingLanguage = false
        let error = NSError(
            domain: "EdgePasteboard.Language",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: L10n.text("error.language-restart.detail")]
        )
        showError(title: L10n.text("error.language-restart.title"), error: error)
    }

    @objc func changeHistoryRetention(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? Int,
              let retention = HistoryRetention(rawValue: rawValue) else { return }
        monitor.setHistoryRetention(retention)
        updateHistoryPreferenceMenus()
        statusHUD.show(L10n.text("hud.retention-changed.format", retention.title))
    }

    @objc func changeHistoryDisplayLimit(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? Int,
              let limit = HistoryDisplayLimit(rawValue: rawValue) else { return }
        monitor.setHistoryDisplayLimit(limit)
        updateHistoryPreferenceMenus()
        statusHUD.show(L10n.text("hud.display-limit-changed.format", limit.title))
    }

    @objc func showPasteboardAccessStatus() {
        switch monitor.accessState {
        case .available:
            onboarding().show(step: 1)
        case .needsUserAction:
            monitor.requestAccessFromUser()
            refreshPermissionMenus()
            onboarding().show(step: 1)
        case .denied:
            onboarding().show(step: 1)
        }
    }

    @objc func requestAutomaticPaste() {
        let canPost = postEventAccessGranted()
        if automaticPasteEnabled, canPost {
            setAutomaticPasteEnabled(false)
            automaticPasteAvailable = true
            updateAutomaticPastePresentation(true)
            return
        }

        setAutomaticPasteEnabled(true)
        let granted = canPost || requestAutomaticPasteAccess()
        guard granted else {
            onboarding().show(step: 2)
            openAutomaticPasteSettings()
            return
        }
        statusHUD.show(L10n.text("hud.automatic-paste-enabled"))
    }

    @objc func toggleOperationSounds() {
        operationSoundsEnabled.toggle()
        UserDefaults.standard.set(operationSoundsEnabled, forKey: "operationSoundsEnabled")
        soundPlayer.isEnabled = operationSoundsEnabled
        updateOperationSoundsPresentation()
        if operationSoundsEnabled {
            soundPlayer.playCopy()
        }
    }

    @objc func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
            refreshLoginItem()
        } catch {
            showError(title: L10n.text("error.launch-at-login.title"), error: error)
        }
    }

    @objc func showOnboarding() {
        onboarding().show()
    }

    @objc func clearHistory() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L10n.text("alert.clear-history.title")
        alert.informativeText = L10n.text("alert.clear-history.message")
        alert.addButton(withTitle: L10n.text("common.clear"))
        alert.addButton(withTitle: L10n.text("common.cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        monitor.clearAll()
    }

    @objc func showAbout() {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String
            ?? L10n.text("about.development-version")
        let build = info["CFBundleVersion"] as? String ?? "-"
        let privacy = NSAttributedString(
            string: L10n.text("about.credits.format", version, build)
        )
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Edge Pasteboard",
            .applicationIcon: NSApp.applicationIconImage ?? NSImage(),
            .applicationVersion: version,
            .version: L10n.text("about.build.format", build),
            .credits: privacy
        ])
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func quit() {
        NSApp.terminate(nil)
    }

}
