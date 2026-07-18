import AppKit

@MainActor
extension AppDelegate {
    func presentInitialExperienceIfNeeded() {
        let environment = ProcessInfo.processInfo.environment
        if let rawLanguage = environment["EDGE_PASTEBOARD_QA_LANGUAGE_SWITCH"],
           let language = AppLanguagePreference(rawValue: rawLanguage),
           language != AppLanguageSettings.selectedLanguage() {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(250))
                self?.changeLanguage(to: language)
            }
            return
        }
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
        if environment["EDGE_PASTEBOARD_UI_TEST"] == "1" {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                guard let self else { return }
                let controller = ensurePanelController()
                if environment["EDGE_PASTEBOARD_UI_TEST_CARD_INTERACTION"] == "1" {
                    monitor.stop()
                    latestItems = makeUITestClipboardItems()
                    controller.update(items: latestItems)
                }
                controller.show(previousApplication: lastExternalApplication)
            }
            return
        }
        guard !UserDefaults.standard.bool(forKey: OnboardingWindowController.completionKey) else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            self?.onboarding().show()
        }
    }

    private func makeUITestClipboardItems() -> [ClipboardItem] {
        let now = Date()
        return [
            ClipboardItem(
                id: UUID(),
                kind: .text,
                title: L10n.text("qa.first-card"),
                content: L10n.text("qa.first-card"),
                sourceApplication: "UI Tests",
                sourceBundleIdentifier: nil,
                createdAt: now,
                imagePNGData: nil,
                filePath: nil,
                isPinned: false
            ),
            ClipboardItem(
                id: UUID(),
                kind: .code,
                title: L10n.text("qa.second-card"),
                content: "let selected = true",
                sourceApplication: "UI Tests",
                sourceBundleIdentifier: nil,
                createdAt: now.addingTimeInterval(-1),
                imagePNGData: nil,
                filePath: nil,
                isPinned: false
            )
        ]
    }

    /// Keeps visual QA deterministic without changing the user's system appearance.
    func applyQAAppearanceOverrideIfRequested() {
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
    func showQAMenu() {
        guard let statusItem, let menu = statusItem.menu else { return }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 56),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.text("qa.menu-window-title")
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

}
