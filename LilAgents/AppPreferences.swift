import AppKit

enum AppLanguage: String, CaseIterable {
    case system
    case zhHans
    case english

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .zhHans: return "中文"
        case .english: return "English"
        }
    }
}

enum AutoQuoteSettings {
    private static let enabledKey = "AutoQuoteEnabled"
    private static let intervalMinutesKey = "AutoQuoteIntervalMinutes"

    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static var intervalMinutes: Double {
        get {
            let value = UserDefaults.standard.double(forKey: intervalMinutesKey)
            return value > 0 ? value : 15
        }
        set {
            UserDefaults.standard.set(max(newValue, 1), forKey: intervalMinutesKey)
        }
    }

    static var intervalSeconds: CFTimeInterval {
        intervalMinutes * 60
    }
}

enum AppStrings {
    private static let languageKey = "LilMaoAgentLanguage"

    static var currentLanguage: AppLanguage {
        get {
            let raw = UserDefaults.standard.string(forKey: languageKey) ?? AppLanguage.system.rawValue
            return AppLanguage(rawValue: raw) ?? .system
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: languageKey)
        }
    }

    static var effectiveLanguageCode: String {
        switch currentLanguage {
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "en"
            return preferred.hasPrefix("zh") ? "zh" : "en"
        case .zhHans:
            return "zh"
        case .english:
            return "en"
        }
    }

    static func tr(_ zh: String, _ en: String) -> String {
        effectiveLanguageCode == "zh" ? zh : en
    }
}
