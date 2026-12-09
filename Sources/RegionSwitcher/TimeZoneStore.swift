import AppKit
import Foundation
import Observation
import ServiceManagement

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

    /// "Set date and time automatically" (network time). Reading it needs admin,
    /// so the last known value is cached; nil = not checked yet.
    private(set) var networkTimeEnabled: Bool?
    /// Time zone to restore if macOS changes it (e.g. after a restart).
    private(set) var pinnedIdentifier: String?
    private(set) var launchAtLogin = false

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
        networkTimeEnabled = UserDefaults.standard.object(forKey: "networkTimeEnabled") as? Bool
        pinnedIdentifier = UserDefaults.standard.string(forKey: "pinnedTimeZone")
        refresh()

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.enforcePinnedTimeZone() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.enforcePinnedTimeZone()
        }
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
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// Sets the system time zone. Turns off "Set time zone automatically",
    /// otherwise macOS would switch it straight back based on location.
    func apply(_ identifier: String) {
        guard identifier != currentIdentifier, TimeZone.knownTimeZoneIdentifiers.contains(identifier) else { return }
        let previous = currentIdentifier
        let script = Self.automaticTimeZoneScript(false) + """

        /usr/sbin/systemsetup -settimezone '\(identifier)' >/dev/null 2>&1
        case "$(/usr/bin/readlink /etc/localtime)" in
          */zoneinfo/\(identifier)) ;;
          *) /bin/ln -sf '/usr/share/zoneinfo/\(identifier)' /etc/localtime ;;
        esac
        """
        if runAsAdmin(script) != nil {
            refresh()
            if currentIdentifier == identifier {
                remember(previous); remember(identifier)
                if pinnedIdentifier != nil { setPinned(identifier) }
            } else {
                lastError = "The time zone did not change."
            }
        }
    }

    /// "Set time zone automatically using your current location".
    func setAutomatic(_ on: Bool) {
        if runAsAdmin(Self.automaticTimeZoneScript(on)) != nil {
            if on { setPinned(nil) } // automatic and "keep my zone" contradict each other
            refresh()
        }
    }

    /// "Set date and time automatically" (sync the clock with Apple's time server).
    func setNetworkTime(_ on: Bool) {
        let v = on ? "true" : "false"
        let script = """
        /usr/sbin/systemsetup -setusingnetworktime \(on ? "on" : "off") >/dev/null 2>&1
        /usr/bin/defaults write /var/db/timed/com.apple.timed TMAutomaticTimeOnlyEnabled -bool \(v)
        /bin/launchctl kickstart -k system/com.apple.timed >/dev/null 2>&1
        /usr/sbin/systemsetup -getusingnetworktime
        """
        if let out = runAsAdmin(script), storeNetworkTime(from: out) == nil { storeNetworkTime(on) }
    }

    func checkNetworkTime() {
        if let out = runAsAdmin("/usr/sbin/systemsetup -getusingnetworktime") { _ = storeNetworkTime(from: out) }
    }

    /// Keep the current time zone: if macOS changes it (restart, wake, location),
    /// the app puts it back. Also turns automatic time zone off.
    func setKeepTimeZone(_ on: Bool) {
        if on {
            if automaticEnabled != false { setAutomatic(false) }
            if automaticEnabled == false { setPinned(currentIdentifier) }
        } else {
            setPinned(nil)
        }
    }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            lastError = nil
        } catch {
            lastError = "Open at login: \(error.localizedDescription)"
        }
        refresh()
    }

    func enforcePinnedTimeZone() {
        refresh()
        guard let pin = pinnedIdentifier, pin != currentIdentifier, !isWorking else { return }
        apply(pin)
    }

    // MARK: - Private

    /// Both places macOS keeps the "automatic time zone" switch.
    private static func automaticTimeZoneScript(_ on: Bool) -> String {
        let v = on ? "true" : "false"
        return """
        /usr/bin/defaults write /Library/Preferences/com.apple.timezone.auto Active -bool \(v)
        /usr/bin/defaults write /var/db/timed/com.apple.timed TMAutomaticTimeZoneEnabled -bool \(v)
        /bin/launchctl kickstart -k system/com.apple.timed >/dev/null 2>&1
        """
    }

    private func setPinned(_ id: String?) {
        pinnedIdentifier = id
        UserDefaults.standard.set(id, forKey: "pinnedTimeZone")
    }

    @discardableResult
    private func storeNetworkTime(from output: String) -> Bool? {
        let lower = output.lowercased()
        guard lower.contains("network time:") else { return nil }
        storeNetworkTime(lower.contains(": on"))
        return true
    }

    private func storeNetworkTime(_ on: Bool) {
        networkTimeEnabled = on
        UserDefaults.standard.set(on, forKey: "networkTimeEnabled")
    }

    /// Runs a shell script as root after asking for an administrator password.
    /// Returns its output, or nil if cancelled or failed.
    private func runAsAdmin(_ shell: String) -> String? {
        isWorking = true
        defer { isWorking = false }
        let escaped = shell.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with prompt \"Region Switcher wants to change your date & time settings.\" with administrator privileges"
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            let code = error[NSAppleScript.errorNumber] as? Int
            lastError = code == -128 ? nil : (error[NSAppleScript.errorMessage] as? String ?? "Could not change the setting.")
            return nil
        }
        lastError = nil
        return result?.stringValue ?? ""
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
