import AppKit

#if canImport(Sparkle) && !APP_STORE
@preconcurrency import Sparkle
#endif

@MainActor
final class AppUpdateController {
    #if canImport(Sparkle) && !APP_STORE
    private let updaterController = SPUStandardUpdaterController(
        startingUpdater: true,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )
    #endif

    func makeCheckForUpdatesMenuItem() -> NSMenuItem {
        let menuItem = NSMenuItem(
            title: L10n.text("menu.check-for-updates"),
            action: nil,
            keyEquivalent: ""
        )
        menuItem.image = NSImage(
            systemSymbolName: "arrow.triangle.2.circlepath",
            accessibilityDescription: nil
        )

        #if canImport(Sparkle) && !APP_STORE
        menuItem.target = updaterController
        menuItem.action = #selector(SPUStandardUpdaterController.checkForUpdates(_:))
        #else
        menuItem.isHidden = true
        #endif
        return menuItem
    }
}
