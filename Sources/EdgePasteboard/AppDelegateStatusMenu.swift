import AppKit

@MainActor
extension AppDelegate {
    func configureStatusItem() {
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
        menu.addItem(appUpdater.makeCheckForUpdatesMenuItem())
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

    func menuItem(_ title: String, action: Selector, symbol: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        item.target = self
        return item
    }

    var savedPosition: EdgePosition {
        let saved = UserDefaults.standard.string(forKey: "edgePosition")
        return EdgePosition(rawValue: saved ?? "") ?? .bottom
    }

    func updatePositionMenu(_ selected: EdgePosition) {
        for (position, item) in positionItems {
            item.state = position == selected ? .on : .off
        }
    }

    func updateHistoryPreferenceMenus() {
        for (retention, item) in historyRetentionItems {
            item.state = retention == monitor.historyRetention ? .on : .off
        }
        for (limit, item) in historyDisplayLimitItems {
            item.state = limit == monitor.historyDisplayLimit ? .on : .off
        }
    }

    func updatePasteboardAccessPresentation(_ state: PasteboardAccessState) {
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

    func refreshPermissionMenus() {
        monitor.refreshAccessState()
        let canPost = postEventAccessGranted()
        automaticPasteAvailable = canPost
        updateAutomaticPastePresentation(canPost)
    }

    func updateAutomaticPastePresentation(_ canPost: Bool) {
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

    func setAutomaticPasteEnabled(_ enabled: Bool) {
        automaticPasteEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "automaticPasteEnabled")
    }

}
