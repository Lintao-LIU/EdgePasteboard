import ApplicationServices

enum AutomaticPasteAuthorization {
    static func isGranted(
        postEventAccess: () -> Bool = { CGPreflightPostEventAccess() },
        accessibilityAccess: () -> Bool = { AXIsProcessTrusted() }
    ) -> Bool {
        postEventAccess() || accessibilityAccess()
    }

    static func request() -> Bool {
        if isGranted() { return true }

        _ = CGRequestPostEventAccess()
        if isGranted() { return true }

        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options) || isGranted()
    }
}
