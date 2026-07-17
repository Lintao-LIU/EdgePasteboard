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
            loginItem?.title = "登录时自动启动：已启用"
        case .requiresApproval:
            loginItem?.title = "登录时自动启动：需要批准"
        default:
            loginItem?.title = "登录时自动启动"
        }
    }

    func showError(title: String, error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "好")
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
        pauseItem?.title = monitor.isPaused ? "继续记录" : "暂停记录"
    }

    @objc func changePosition(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let position = EdgePosition(rawValue: rawValue) else { return }
        UserDefaults.standard.set(position.rawValue, forKey: "edgePosition")
        panelController?.setPosition(position)
        updatePositionMenu(position)
    }

    @objc func changeHistoryRetention(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? Int,
              let retention = HistoryRetention(rawValue: rawValue) else { return }
        monitor.setHistoryRetention(retention)
        updateHistoryPreferenceMenus()
        statusHUD.show("历史记录保留时间：\(retention.title)")
    }

    @objc func changeHistoryDisplayLimit(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? Int,
              let limit = HistoryDisplayLimit(rawValue: rawValue) else { return }
        monitor.setHistoryDisplayLimit(limit)
        updateHistoryPreferenceMenus()
        statusHUD.show("显示\(limit.title)，置顶内容除外")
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
        statusHUD.show("自动粘贴已启用")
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
            showError(title: "无法更改登录启动设置", error: error)
        }
    }

    @objc func showOnboarding() {
        onboarding().show()
    }

    @objc func clearHistory() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "清空全部剪贴板历史？"
        alert.informativeText = "此操作无法撤销，置顶记录也会被删除。"
        alert.addButton(withTitle: "清空")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        monitor.clearAll()
    }

    @objc func showAbout() {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "开发版本"
        let build = info["CFBundleVersion"] as? String ?? "-"
        let privacy = NSAttributedString(
            string: "版本 \(version)（Build \(build)）\n剪贴板历史仅保存在这台 Mac，不上传、不分析。"
        )
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Edge Pasteboard",
            .applicationIcon: NSApp.applicationIconImage ?? NSImage(),
            .applicationVersion: version,
            .version: "Build \(build)",
            .credits: privacy
        ])
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func quit() {
        NSApp.terminate(nil)
    }

}
