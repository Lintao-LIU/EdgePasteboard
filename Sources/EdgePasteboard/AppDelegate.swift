import AppKit
import ApplicationServices
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let monitor = ClipboardMonitor()
    private let statusHUD = StatusHUDController()
    private let soundPlayer = ClipboardSoundPlayer()
    private var panelController: ClipboardPanelController?
    private var onboardingController: OnboardingWindowController?
    private var latestItems: [ClipboardItem] = []
    private var hotKey: GlobalHotKey?
    private var workspaceActivationObserver: NSObjectProtocol?
    private var lastExternalApplication: NSRunningApplication?
    private var automaticPasteAvailable = false
    private var automaticPasteEnabled = UserDefaults.standard.object(
        forKey: "automaticPasteEnabled"
    ) == nil ? false : UserDefaults.standard.bool(forKey: "automaticPasteEnabled")
    private var operationSoundsEnabled = UserDefaults.standard.object(
        forKey: "operationSoundsEnabled"
    ) == nil ? true : UserDefaults.standard.bool(forKey: "operationSoundsEnabled")
    private var didRequestPostEventThisSession = false
    private var statusItem: NSStatusItem?
    private var pauseItem: NSMenuItem?
    private var pasteboardAccessItem: NSMenuItem?
    private var automaticPasteItem: NSMenuItem?
    private var operationSoundsItem: NSMenuItem?
    private var loginItem: NSMenuItem?
    private var positionItems: [EdgePosition: NSMenuItem] = [:]
    private var historyRetentionItems: [HistoryRetention: NSMenuItem] = [:]
    private var historyDisplayLimitItems: [HistoryDisplayLimit: NSMenuItem] = [:]
    private var qaMenuHostWindow: NSWindow?
    private var qaMenuButton: NSPopUpButton?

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

    private func ensurePanelController() -> ClipboardPanelController {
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

    private func configureStatusItem() {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(
            systemSymbolName: "doc.on.clipboard",
            accessibilityDescription: "Edge Pasteboard"
        )
        statusItem.button?.imagePosition = .imageOnly
        statusItem.button?.toolTip = "Edge Pasteboard"

        let menu = NSMenu()

        let show = menuItem(
            "显示剪贴板",
            action: #selector(showClipboard),
            symbol: "rectangle.bottomthird.inset.filled"
        )
        show.keyEquivalent = "v"
        show.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(show)

        let pause = menuItem("暂停记录", action: #selector(togglePause), symbol: "pause.circle")
        menu.addItem(pause)
        pauseItem = pause

        let positionMenu = NSMenu()
        for position in EdgePosition.allCases {
            let item = NSMenuItem(
                title: position.title,
                action: #selector(changePosition(_:)),
                keyEquivalent: ""
            )
            item.representedObject = position.rawValue
            item.target = self
            positionMenu.addItem(item)
            positionItems[position] = item
        }
        let positionRoot = NSMenuItem(title: "停靠位置", action: nil, keyEquivalent: "")
        positionRoot.image = NSImage(
            systemSymbolName: "rectangle.and.hand.point.up.left",
            accessibilityDescription: nil
        )
        positionRoot.submenu = positionMenu
        menu.addItem(positionRoot)
        updatePositionMenu(savedPosition)

        let historyMenu = NSMenu()
        let retentionMenu = NSMenu()
        for retention in HistoryRetention.allCases {
            let item = NSMenuItem(
                title: retention.title,
                action: #selector(changeHistoryRetention(_:)),
                keyEquivalent: ""
            )
            item.representedObject = retention.rawValue
            item.target = self
            retentionMenu.addItem(item)
            historyRetentionItems[retention] = item
        }
        let retentionRoot = NSMenuItem(title: "保留时间", action: nil, keyEquivalent: "")
        retentionRoot.submenu = retentionMenu
        historyMenu.addItem(retentionRoot)

        let displayLimitMenu = NSMenu()
        for limit in HistoryDisplayLimit.allCases {
            let item = NSMenuItem(
                title: limit.title,
                action: #selector(changeHistoryDisplayLimit(_:)),
                keyEquivalent: ""
            )
            item.representedObject = limit.rawValue
            item.target = self
            displayLimitMenu.addItem(item)
            historyDisplayLimitItems[limit] = item
        }
        let displayLimitRoot = NSMenuItem(title: "显示条数（置顶除外）", action: nil, keyEquivalent: "")
        displayLimitRoot.submenu = displayLimitMenu
        historyMenu.addItem(displayLimitRoot)

        let historyRoot = NSMenuItem(title: "历史记录", action: nil, keyEquivalent: "")
        historyRoot.image = NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: nil)
        historyRoot.submenu = historyMenu
        menu.addItem(historyRoot)
        updateHistoryPreferenceMenus()

        let access = menuItem(
            "剪贴板访问状态",
            action: #selector(showPasteboardAccessStatus),
            symbol: "lock.doc"
        )
        menu.addItem(access)
        pasteboardAccessItem = access

        let automaticPaste = menuItem(
            "自动粘贴",
            action: #selector(requestAutomaticPaste),
            symbol: "hand.tap"
        )
        menu.addItem(automaticPaste)
        automaticPasteItem = automaticPaste

        let operationSounds = menuItem(
            "操作音效",
            action: #selector(toggleOperationSounds),
            symbol: "speaker.wave.2"
        )
        menu.addItem(operationSounds)
        operationSoundsItem = operationSounds
        updateOperationSoundsPresentation()

        let login = menuItem(
            "登录时自动启动",
            action: #selector(toggleLaunchAtLogin),
            symbol: "power"
        )
        menu.addItem(login)
        loginItem = login

        menu.addItem(.separator())
        menu.addItem(menuItem("使用引导…", action: #selector(showOnboarding), symbol: "questionmark.circle"))
        menu.addItem(menuItem("清空历史…", action: #selector(clearHistory), symbol: "trash"))
        menu.addItem(menuItem("关于 Edge Pasteboard", action: #selector(showAbout), symbol: "info.circle"))

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出 Edge Pasteboard", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
        self.statusItem = statusItem
        updatePasteboardAccessPresentation(monitor.accessState)
        updateAutomaticPastePresentation(false)
    }

    private func menuItem(_ title: String, action: Selector, symbol: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        item.target = self
        return item
    }

    private var savedPosition: EdgePosition {
        let saved = UserDefaults.standard.string(forKey: "edgePosition")
        return EdgePosition(rawValue: saved ?? "") ?? .bottom
    }

    private func updatePositionMenu(_ selected: EdgePosition) {
        for (position, item) in positionItems {
            item.state = position == selected ? .on : .off
        }
    }

    private func updateHistoryPreferenceMenus() {
        for (retention, item) in historyRetentionItems {
            item.state = retention == monitor.historyRetention ? .on : .off
        }
        for (limit, item) in historyDisplayLimitItems {
            item.state = limit == monitor.historyDisplayLimit ? .on : .off
        }
    }

    private func updatePasteboardAccessPresentation(_ state: PasteboardAccessState) {
        pasteboardAccessItem?.title = state.title
        pasteboardAccessItem?.state = state == .available ? .on : .off
        let symbol: String
        switch state {
        case .available: symbol = "checkmark.shield"
        case .needsUserAction: symbol = "hand.raised"
        case .denied: symbol = "exclamationmark.shield"
        }
        pasteboardAccessItem?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    }

    private func refreshPermissionMenus() {
        monitor.refreshAccessState()
        let canPost = postEventAccessGranted()
        automaticPasteAvailable = canPost
        updateAutomaticPastePresentation(canPost)
    }

    private func updateAutomaticPastePresentation(_ canPost: Bool) {
        let isEffective = automaticPasteEnabled && canPost
        if isEffective {
            automaticPasteItem?.title = "自动粘贴：已启用"
        } else if automaticPasteEnabled {
            automaticPasteItem?.title = "自动粘贴：需要授权…"
        } else {
            automaticPasteItem?.title = "自动粘贴"
        }
        automaticPasteItem?.state = isEffective ? .on : .off
        automaticPasteItem?.isEnabled = true
        panelController?.viewController.setAutomaticPasteAvailable(isEffective)
    }

    private func setAutomaticPasteEnabled(_ enabled: Bool) {
        automaticPasteEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "automaticPasteEnabled")
    }

    private func postEventAccessGranted() -> Bool {
        CGPreflightPostEventAccess()
    }

    @discardableResult
    private func requestAutomaticPasteAccess() -> Bool {
        didRequestPostEventThisSession = true
        var granted = postEventAccessGranted()
        if !granted {
            _ = CGRequestPostEventAccess()
            granted = postEventAccessGranted()
        }
        automaticPasteAvailable = granted
        updateAutomaticPastePresentation(granted)
        onboardingController?.refreshIfVisible()
        writeDiagnostic("automatic-paste-request-granted=\(granted)")
        return granted
    }

    private func refreshAutomaticPasteAccessInBackground() {
        Task { @MainActor [weak self] in
            let granted = await Task.detached(priority: .utility) {
                CGPreflightPostEventAccess()
            }.value
            guard let self else { return }
            automaticPasteAvailable = granted
            updateAutomaticPastePresentation(granted)
            onboardingController?.refreshIfVisible()
        }
    }

    private func updateOperationSoundsPresentation() {
        operationSoundsItem?.title = operationSoundsEnabled ? "操作音效：已启用" : "操作音效"
        operationSoundsItem?.state = operationSoundsEnabled ? .on : .off
    }

    private func pasteIntoPreviousApplicationIfAuthorized(_ target: NSRunningApplication?) {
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

    private func waitForApplicationActivation(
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

    private func postPasteShortcut(to target: NSRunningApplication) {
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

    private func onboarding() -> OnboardingWindowController {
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

    private func presentInitialExperienceIfNeeded() {
        let environment = ProcessInfo.processInfo.environment
        if environment["EDGE_PASTEBOARD_QA_SHOW_MENU"] == "1" {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                self?.showQAMenu()
            }
            return
        }
        if let rawStep = environment["EDGE_PASTEBOARD_QA_ONBOARDING_STEP"], let step = Int(rawStep) {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(250))
                self?.onboarding().show(step: step)
            }
            return
        }
        if environment["EDGE_PASTEBOARD_DEMO"] == "1" || environment["EDGE_PASTEBOARD_UI_TEST"] == "1" {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                guard let self else { return }
                ensurePanelController().show(previousApplication: lastExternalApplication)
            }
            return
        }
        guard !UserDefaults.standard.bool(forKey: OnboardingWindowController.completionKey) else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            self?.onboarding().show()
        }
    }

    /// Keeps visual QA deterministic without changing the user's system appearance.
    private func applyQAAppearanceOverrideIfRequested() {
        switch ProcessInfo.processInfo.environment["EDGE_PASTEBOARD_QA_APPEARANCE"] {
        case "light":
            NSApp.appearance = NSAppearance(named: .aqua)
        case "dark":
            NSApp.appearance = NSAppearance(named: .darkAqua)
        default:
            break
        }
    }

    /// Hosts the real status menu in a small window so automated visual QA can capture it.
    private func showQAMenu() {
        guard let statusItem, let menu = statusItem.menu else { return }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 56),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.title = "Edge Pasteboard 菜单"
        window.level = .floating
        window.center()
        qaMenuHostWindow = window
        let button = NSPopUpButton(frame: NSRect(x: 18, y: 14, width: 224, height: 28), pullsDown: false)
        statusItem.menu = nil
        button.menu = menu
        if let pasteboardAccessItem {
            button.select(pasteboardAccessItem)
        }
        window.contentView?.addSubview(button)
        qaMenuButton = button
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        Task { @MainActor [weak button] in
            try? await Task.sleep(for: .milliseconds(120))
            button?.performClick(nil)
        }
    }

    private func openPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity") else { return }
        NSWorkspace.shared.open(url)
    }

    private func openAutomaticPasteSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else { return }
        if !NSWorkspace.shared.open(url) {
            openPrivacySettings()
        }
    }

    private func refreshLoginItem() {
        updateLoginItem(SMAppService.mainApp.status)
    }

    private func updateLoginItem(_ status: SMAppService.Status) {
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

    private func showError(title: String, error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    private func writeDiagnostic(_ message: String) {
        guard ProcessInfo.processInfo.environment["EDGE_PASTEBOARD_DIAGNOSTICS"] == "1" else { return }
        FileHandle.standardError.write(Data("\(message)\n".utf8))
    }

    private func togglePanel() {
        captureExternalApplicationIfPossible()
        ensurePanelController().toggle(previousApplication: lastExternalApplication)
    }

    @objc private func showClipboard() {
        let target = lastExternalApplication
        Task { @MainActor [weak self] in
            await Task.yield()
            guard let self else { return }
            ensurePanelController().show(previousApplication: target)
        }
    }

    @objc private func togglePause() {
        monitor.setPaused(!monitor.isPaused)
        pauseItem?.state = monitor.isPaused ? .on : .off
        pauseItem?.title = monitor.isPaused ? "继续记录" : "暂停记录"
    }

    @objc private func changePosition(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let position = EdgePosition(rawValue: rawValue) else { return }
        UserDefaults.standard.set(position.rawValue, forKey: "edgePosition")
        panelController?.setPosition(position)
        updatePositionMenu(position)
    }

    @objc private func changeHistoryRetention(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? Int,
              let retention = HistoryRetention(rawValue: rawValue) else { return }
        monitor.setHistoryRetention(retention)
        updateHistoryPreferenceMenus()
        statusHUD.show("历史记录保留时间：\(retention.title)")
    }

    @objc private func changeHistoryDisplayLimit(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? Int,
              let limit = HistoryDisplayLimit(rawValue: rawValue) else { return }
        monitor.setHistoryDisplayLimit(limit)
        updateHistoryPreferenceMenus()
        statusHUD.show("显示\(limit.title)，置顶内容除外")
    }

    @objc private func showPasteboardAccessStatus() {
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

    @objc private func requestAutomaticPaste() {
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

    @objc private func toggleOperationSounds() {
        operationSoundsEnabled.toggle()
        UserDefaults.standard.set(operationSoundsEnabled, forKey: "operationSoundsEnabled")
        soundPlayer.isEnabled = operationSoundsEnabled
        updateOperationSoundsPresentation()
        if operationSoundsEnabled {
            soundPlayer.playCopy()
        }
    }

    @objc private func toggleLaunchAtLogin() {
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

    @objc private func showOnboarding() {
        onboarding().show()
    }

    @objc private func clearHistory() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "清空全部剪贴板历史？"
        alert.informativeText = "此操作无法撤销，置顶记录也会被删除。"
        alert.addButton(withTitle: "清空")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        monitor.clearAll()
    }

    @objc private func showAbout() {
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

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func observeFrontmostApplication() {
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

    private func captureExternalApplicationIfPossible() {
        guard let application = NSWorkspace.shared.frontmostApplication else { return }
        rememberExternalApplication(application)
    }

    private func rememberExternalApplication(_ application: NSRunningApplication) {
        guard application.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !application.isTerminated else { return }
        lastExternalApplication = application
    }

    private func warmUpDeferredState() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard let self else { return }
            _ = ensurePanelController()
            soundPlayer.prepare()
            monitor.refreshAccessState()
            let canPost = await Task.detached(priority: .utility) {
                CGPreflightPostEventAccess()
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
