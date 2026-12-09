import Foundation

/// Reads and writes the system-wide region (the `AppleLocale` key in the
/// global preferences domain — the same value System Settings ▸ General ▸
/// Language & Region ▸ Region changes, and `defaults write -g AppleLocale`).
enum RegionPreferences {
    private static let key = "AppleLocale" as CFString

    static func readLocaleIdentifier() -> String {
        CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        if let value = CFPreferencesCopyValue(key, kCFPreferencesAnyApplication,
                                              kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? String,
           !value.isEmpty {
            return value
        }
        return Locale.current.identifier
    }

    @discardableResult
    static func writeLocaleIdentifier(_ identifier: String) -> Bool {
        CFPreferencesSetValue(key, identifier as CFString, kCFPreferencesAnyApplication,
                              kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    /// Region code of a locale identifier, honouring an `@rg=` override if present.
    static func regionCode(of identifier: String) -> String? {
        Locale(identifier: identifier).region?.identifier
    }

    /// Builds a new locale identifier that keeps the language/script and other
    /// keywords (calendar, numbering…) of `current` but uses `region`.
    /// e.g. ("en_TR", "DE") -> "en_DE";  ("fa_IR@calendar=persian", "US") -> "fa_US@calendar=persian"
    static func identifier(byReplacingRegionIn current: String, with region: String) -> String {
        let normalized = current.replacingOccurrences(of: "-", with: "_")
        let parts = normalized.split(separator: "@", maxSplits: 1).map(String.init)
        var components = (parts.first ?? "en").split(separator: "_").map(String.init)

        if components.count > 1, let last = components.last, isRegionComponent(last) {
            components.removeLast()
        }
        if components.isEmpty { components = ["en"] }
        components.append(region)

        var result = components.joined(separator: "_")
        if parts.count > 1 {
            // Drop any region override (rg=) so the new region actually takes effect.
            let keywords = parts[1].split(separator: ";").filter { !$0.lowercased().hasPrefix("rg=") }
            if !keywords.isEmpty { result += "@" + keywords.joined(separator: ";") }
        }
        return result
    }

    private static func isRegionComponent(_ s: String) -> Bool {
        (s.count == 2 && s.allSatisfy { $0.isUppercase && $0.isLetter })
            || (s.count == 3 && s.allSatisfy(\.isNumber))
    }
}
