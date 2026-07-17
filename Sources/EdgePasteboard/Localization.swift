import Foundation

/// Resolves the app's supported localization and falls back to Simplified Chinese.
enum L10n {
    static let fallbackLanguage = "zh-Hans"
    static let supportedLanguages = ["en", "zh-Hans", "zh-HK", "zh-TW"]

    static var language: String {
        let bundle = resourceBundle
        let preferences = bundle.preferredLocalizations + Locale.preferredLanguages
        for preference in preferences {
            if let language = supportedLanguage(for: preference) {
                return language
            }
        }
        return fallbackLanguage
    }

    static func text(_ key: String, _ arguments: CVarArg...) -> String {
        let selectedLanguage = language
        let template = localizedTemplate(for: key, language: selectedLanguage)
        guard !arguments.isEmpty else { return template }
        return String(
            format: template,
            locale: Locale(identifier: selectedLanguage),
            arguments: arguments
        )
    }

    static func text(_ key: String, language identifier: String) -> String {
        let selectedLanguage = supportedLanguage(for: identifier) ?? fallbackLanguage
        return localizedTemplate(for: key, language: selectedLanguage)
    }

    private static func localizedTemplate(for key: String, language: String) -> String {
        let resourceBundle = resourceBundle

        if let localizedBundle = localizationBundle(language, in: resourceBundle) {
            let value = localizedBundle.localizedString(forKey: key, value: nil, table: nil)
            if value != key { return value }
        }
        if language != fallbackLanguage,
           let fallbackBundle = localizationBundle(fallbackLanguage, in: resourceBundle) {
            let value = fallbackBundle.localizedString(forKey: key, value: nil, table: nil)
            if value != key { return value }
        }
        return key
    }

    private static func localizationBundle(_ language: String, in bundle: Bundle) -> Bundle? {
        let resourceLanguage = bundle.localizations.first {
            supportedLanguage(for: $0) == language
        } ?? language
        guard let path = bundle.path(forResource: resourceLanguage, ofType: "lproj") else {
            return nil
        }
        return Bundle(path: path)
    }

    private static var resourceBundle: Bundle {
        #if SWIFT_PACKAGE
        if supportedLanguages.contains(where: {
            Bundle.main.path(forResource: $0, ofType: "lproj") != nil
        }) {
            return Bundle.main
        }
        return Bundle.module
        #else
        return Bundle.main
        #endif
    }

    private static func supportedLanguage(for identifier: String) -> String? {
        let normalized = identifier.replacingOccurrences(of: "_", with: "-").lowercased()
        if normalized == "en" || normalized.hasPrefix("en-") { return "en" }
        guard normalized == "zh" || normalized.hasPrefix("zh-") else { return nil }
        if normalized.contains("hans") || normalized.contains("-cn") || normalized.contains("-sg") {
            return "zh-Hans"
        }
        if normalized.contains("-hk") || normalized.contains("-mo") { return "zh-HK" }
        if normalized.contains("-tw") || normalized.contains("hant") { return "zh-TW" }
        return "zh-Hans"
    }
}
