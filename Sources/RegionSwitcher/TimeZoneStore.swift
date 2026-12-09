import Foundation
import Observation

struct TimeZoneInfo: Identifiable, Hashable {
    let identifier: String
    var id: String { identifier }

    var city: String {
        (identifier.split(separator: "/").last.map(String.init) ?? identifier).replacingOccurrences(of: "_", with: " ")
    }
    var area: String {
        let parts = identifier.split(separator: "/")
        return parts.count > 1 ? parts.dropLast().joined(separator: " / ").replacingOccurrences(of: "_", with: " ") : ""
    }
    var timeZone: TimeZone? { TimeZone(identifier: identifier) }

    var offsetText: String {
        guard let tz = timeZone else { return "" }
        let secs = tz.secondsFromGMT()
        let sign = secs < 0 ? "-" : "+"
        let h = abs(secs) / 3600, m = (abs(secs) % 3600) / 60
        return m == 0 ? "GMT\(sign)\(h)" : String(format: "GMT\(sign)%d:%02d", h, m)
    }
    var longName: String {
        timeZone?.localizedName(for: .generic, locale: Locale(identifier: "en")) ?? identifier
    }
    func time(at date: Date) -> String {
        guard let tz = timeZone else { return "" }
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = tz
        return date.formatted(style)
    }
}

/// Reads the system time zone and changes it (needs an administrator password).
@MainActor
@Observable
final class TimeZoneStore {
    private(set) var currentIdentifier: String = TimeZone.current.identifier
    private(set) var automaticEnabled: Bool?
    private(set) var zones: [TimeZoneInfo] = []
    private(set) var recentIDs: [String] = []
    private(set) var isWorking = false
    var lastError: String?

    private var zonesByCountry: [String: [String]] = [:]
    private let recentsKey = "recentTimeZones"
    private static let autoPlist = "/Library/Preferences/com.apple.timezone.auto.plist"

    init() {
        zones = TimeZone.knownTimeZoneIdentifiers
            .filter { $0.contains("/") && !$0.hasPrefix("Etc/") }
            .sorted()
            .map(TimeZoneInfo.init(identifier:))
        zonesByCountry = Self.loadZoneTab()
        recentIDs = UserDefaults.standard.stringArray(forKey: recentsKey) ?? []
        refresh()
    }

    var current: TimeZoneInfo { TimeZoneInfo(identifier: currentIdentifier) }
    var recents: [TimeZoneInfo] { recentIDs.filter { $0 != currentIdentifier }.map(TimeZoneInfo.init(identifier:)) }

    func suggested(forRegion code: String?) -> [TimeZoneInfo] {
        guard let code else { return [] }
        return (zonesByCountry[code] ?? []).map(TimeZoneInfo.init(identifier:))
    }

    func search(_ text: String) -> [TimeZoneInfo] {
        let q = text.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return zones }
        return zones.filter {
            $0.identifier.replacingOccurrences(of: "_", with: " ").localizedCaseInsensitiveContains(q)
                || $0.longName.localizedCaseInsensitiveContains(q)
                || $0.offsetText.localizedCaseInsensitiveContains(q)
        }
    }

    func refresh() {
        NSTimeZone.resetSystemTimeZone()
        if let link = try? FileManager.default.destinationOfSymbolicLink(atPath: "/etc/localtime"),
           let range = link.range(of: "zoneinfo/") {
            currentIdentifier = String(link[range.upperBound...])
        } else {
            currentIdentifier = TimeZone.current.identifier
        }
        automaticEnabled = (NSDictionary(contentsOfFile: Self.autoPlist)?["Active"] as? Bool)
    }

    /// Sets the system time zone. Turns off "Set time zone automatically",
    /// otherwise macOS would switch it straight back based on location.
    func apply(_ identifier: String) {
        guard identifier != currentIdentifier, TimeZone.knownTimeZoneIdentifiers.contains(identifier) else { return }
        let previous = currentIdentifier
        let script = """
        /usr/bin/defaults write /Library/Preferences/com.apple.timezone.auto Active -bool false
        /usr/sbin/systemsetup -settimezone '\(identifier)' >/dev/null 2>&1
        case "$(/usr/bin/readlink /etc/localtime)" in
          */zoneinfo/\(identifier)) ;;
          *) /bin/ln -sf '/usr/share/zoneinfo/\(identifier)' /etc/localtime ;;
        esac
        """
        if runAsAdmin(script) {
            refresh()
            if currentIdentifier == identifier {
                remember(previous); remember(identifier)
            } else {
                lastError = "The time zone did not change."
            }
        }
    }

    func setAutomatic(_ on: Bool) {
        if runAsAdmin("/usr/bin/defaults write /Library/Preferences/com.apple.timezone.auto Active -bool \(on ? "true" : "false")") {
            refresh()
        }
    }

    // MARK: - Private

    private func runAsAdmin(_ shell: String) -> Bool {
        isWorking = true
        defer { isWorking = false }
        let escaped = shell.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with prompt \"Region Switcher wants to change the time zone.\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            let code = error[NSAppleScript.errorNumber] as? Int
            lastError = code == -128 ? nil : (error[NSAppleScript.errorMessage] as? String ?? "Could not change the time zone.")
            return false
        }
        lastError = nil
        return true
    }

    private func remember(_ id: String) {
        recentIDs.removeAll { $0 == id }
        recentIDs.insert(id, at: 0)
        recentIDs = Array(recentIDs.prefix(6))
        UserDefaults.standard.set(recentIDs, forKey: recentsKey)
    }

    /// Country code -> time zones, from the system tz database.
    private static func loadZoneTab() -> [String: [String]] {
        guard let text = try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8) else { return [:] }
        var map: [String: [String]] = [:]
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let cols = line.split(separator: "\t")
            guard cols.count >= 3 else { continue }
            map[String(cols[0]), default: []].append(String(cols[2]))
        }
        return map
    }
}
