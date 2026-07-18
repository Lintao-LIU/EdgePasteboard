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
        menu.delegate = self
        menu.presentationStyle = .regular

        let show = menuItem(
            L10n.text("menu.show-clipboard"),
            action: #selector(showClipboard),
            symbol: "rectangle.bottomthird.inset.filled"
        )
        show.keyEquivalent = "v"
        show.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(show)

        let recording = menuItem(
            L10n.text("menu.record-clipboard-history"),
            action: #selector(togglePause),
            symbol: "doc.on.clipboard"
        )
        menu.addItem(recording)
        recordingItem = recording
        updateRecordingPresentation()

        menu.addItem(.separator())

        let positionMenu = NSMenu()
        positionMenu.selectionMode = .selectOne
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
        let positionRoot = NSMenuItem(
            title: L10n.text("menu.dock-position"),
            action: nil,
            keyEquivalent: ""
        )
        positionRoot.image = NSImage(
            systemSymbolName: "rectangle.and.hand.point.up.left",
            accessibilityDescription: nil
        )
        positionRoot.submenu = positionMenu
        menu.addItem(positionRoot)
        updatePositionMenu(savedPosition)

        let historyMenu = NSMenu()
        let retentionMenu = NSMenu()
        retentionMenu.selectionMode = .selectOne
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
        let retentionRoot = NSMenuItem(
            title: L10n.text("menu.retention"),
            action: nil,
            keyEquivalent: ""
        )
        retentionRoot.submenu = retentionMenu
        historyMenu.addItem(retentionRoot)

        let displayLimitMenu = NSMenu()
        displayLimitMenu.selectionMode = .selectOne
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
        let displayLimitRoot = NSMenuItem(
            title: L10n.text("menu.display-limit"),
            action: nil,
            keyEquivalent: ""
        )
        displayLimitRoot.submenu = displayLimitMenu
        historyMenu.addItem(displayLimitRoot)

        historyMenu.addItem(.separator())
        historyMenu.addItem(menuItem(
            L10n.text("menu.clear-history"),
            action: #selector(clearHistory),
            symbol: "trash"
        ))

        let historyRoot = NSMenuItem(
            title: L10n.text("menu.history"),
            action: nil,
            keyEquivalent: ""
        )
        historyRoot.image = NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: nil)
        historyRoot.submenu = historyMenu
        menu.addItem(historyRoot)
        updateHistoryPreferenceMenus()

        let languageMenu = makeLanguageMenu()
        let languageRoot = NSMenuItem(
            title: L10n.text("menu.language"),
            action: nil,
            keyEquivalent: ""
        )
        languageRoot.image = NSImage(
            systemSymbolName: "globe",
            accessibilityDescription: nil
        )
        languageRoot.submenu = languageMenu
        menu.addItem(languageRoot)
        updateLanguageMenu()

        menu.addItem(.separator())

        let access = menuItem(
            L10n.text("menu.clipboard-access"),
            action: #selector(showPasteboardAccessStatus),
            symbol: "lock.doc"
        )
        menu.addItem(access)
        pasteboardAccessItem = access

        let automaticPaste = menuItem(
            L10n.text("menu.automatic-paste"),
            action: #selector(requestAutomaticPaste),
            symbol: "hand.tap"
        )
        menu.addItem(automaticPaste)
        automaticPasteItem = automaticPaste

        let operationSounds = menuItem(
            L10n.text("menu.operation-sounds"),
            action: #selector(toggleOperationSounds),
            symbol: "speaker.wave.2"
        )
        menu.addItem(operationSounds)
        operationSoundsItem = operationSounds
        updateOperationSoundsPresentation()

        let login = menuItem(
            L10n.text("menu.launch-at-login"),
            action: #selector(toggleLaunchAtLogin),
            symbol: "power"
        )
        menu.addItem(login)
        loginItem = login

        menu.addItem(.separator())
        menu.addItem(menuItem(
            L10n.text("menu.onboarding"),
            action: #selector(showOnboarding),
            symbol: "questionmark.circle"
        ))
        menu.addItem(appUpdater.makeCheckForUpdatesMenuItem())
        menu.addItem(menuItem(
            L10n.text("menu.about"),
            action: #selector(showAbout),
            symbol: "info.circle"
        ))

        menu.addItem(.separator())
        let quit = NSMenuItem(
            title: L10n.text("menu.quit"),
            action: #selector(quit),
            keyEquivalent: "q"
        )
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

    func makeLanguageMenu() -> NSMenu {
        languageItems.removeAll()
        let menu = NSMenu()
        menu.selectionMode = .selectOne
        for language in AppLanguagePreference.allCases {
            let item = NSMenuItem(
                title: L10n.text(language.titleKey),
                action: #selector(changeLanguage(_:)),
                keyEquivalent: ""
            )
            item.representedObject = language.rawValue
            item.target = self
            menu.addItem(item)
            languageItems[language] = item
        }
        return menu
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

    func updateLanguageMenu(
        _ selected: AppLanguagePreference = AppLanguageSettings.selectedLanguage()
    ) {
        for (language, item) in languageItems {
            item.state = language == selected ? .on : .off
        }
    }

    func updateRecordingPresentation() {
        recordingItem?.title = L10n.text("menu.record-clipboard-history")
        recordingItem?.state = monitor.isPaused ? .off : .on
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
        pasteboardAccessItem?.state = .off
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
            automaticPasteItem?.title = L10n.text("menu.automatic-paste")
        } else if automaticPasteEnabled {
            automaticPasteItem?.title = L10n.text("menu.automatic-paste.needs-authorization")
        } else {
            automaticPasteItem?.title = L10n.text("menu.automatic-paste")
        }
        automaticPasteItem?.state = isEffective
            ? .on
            : (automaticPasteEnabled ? .mixed : .off)
        automaticPasteItem?.isEnabled = true
        panelController?.viewController.setAutomaticPasteAvailable(isEffective)
    }

    func setAutomaticPasteEnabled(_ enabled: Bool) {
        automaticPasteEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "automaticPasteEnabled")
    }

}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        updateRecordingPresentation()
        updatePositionMenu(savedPosition)
        updateHistoryPreferenceMenus()
        updateLanguageMenu()
        refreshPermissionMenus()
        updateOperationSoundsPresentation()
        refreshLoginItem()
    }
}
