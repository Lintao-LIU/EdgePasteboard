import Foundation

enum AppLanguagePreference: String, CaseIterable, Hashable, Sendable {
    case system
    case simplifiedChinese = "zh-Hans"
    case english = "en"
    case traditionalChineseHongKong = "zh-HK"
    case traditionalChineseTaiwan = "zh-TW"

    var languageIdentifier: String? {
        self == .system ? nil : rawValue
    }

    var titleKey: String {
        switch self {
        case .system: "language.follow-system"
        case .simplifiedChinese: "language.simplified-chinese"
        case .english: "language.english"
        case .traditionalChineseHongKong: "language.traditional-chinese-hong-kong"
        case .traditionalChineseTaiwan: "language.traditional-chinese-taiwan"
        }
    }

    static func matching(_ identifier: String) -> AppLanguagePreference? {
        let normalized = identifier.replacingOccurrences(of: "_", with: "-").lowercased()
        if normalized == "en" || normalized.hasPrefix("en-") { return .english }
        guard normalized == "zh" || normalized.hasPrefix("zh-") else { return nil }
        if normalized.contains("hans") || normalized.contains("-cn") || normalized.contains("-sg") {
            return .simplifiedChinese
        }
        if normalized.contains("-hk") || normalized.contains("-mo") {
            return .traditionalChineseHongKong
        }
        if normalized.contains("-tw") || normalized.contains("hant") {
            return .traditionalChineseTaiwan
        }
        return .simplifiedChinese
    }
}

enum AppLanguageSettings {
    static let appleLanguagesKey = "AppleLanguages"

    static func selectedLanguage(
        in defaults: UserDefaults = .standard,
        domainName: String? = nil
    ) -> AppLanguagePreference {
        let applicationDomain = domainName ?? Bundle.main.bundleIdentifier
        guard let applicationDomain,
              let value = defaults.persistentDomain(forName: applicationDomain)?[appleLanguagesKey]
        else { return .system }

        let identifier = (value as? [String])?.first ?? (value as? String)
        return identifier.flatMap(AppLanguagePreference.matching) ?? .system
    }

    static func setLanguage(
        _ language: AppLanguagePreference,
        in defaults: UserDefaults = .standard
    ) {
        if let identifier = language.languageIdentifier {
            defaults.set([identifier], forKey: appleLanguagesKey)
        } else {
            defaults.removeObject(forKey: appleLanguagesKey)
        }
        defaults.synchronize()
    }
}

/// Resolves the app's supported localization and falls back to Simplified Chinese.
enum L10n {
    static let fallbackLanguage = "zh-Hans"
    static let supportedLanguages = ["en", "zh-Hans", "zh-HK", "zh-TW"]

    static var language: String {
        if let selected = AppLanguageSettings.selectedLanguage().languageIdentifier {
            return selected
        }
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
        AppLanguagePreference.matching(identifier)?.languageIdentifier
    }
}
