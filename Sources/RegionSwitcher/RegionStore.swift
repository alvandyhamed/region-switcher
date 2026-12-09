import Foundation
import Observation

struct RegionInfo: Identifiable, Hashable {
    let code: String
    let name: String
    var id: String { code }

    var flag: String {
        let base: UInt32 = 0x1F1E6 - 65 // regional indicator "A" minus ASCII "A"
        let scalars = code.uppercased().unicodeScalars.compactMap { UnicodeScalar(base + $0.value) }
        return scalars.count == 2 ? String(String.UnicodeScalarView(scalars)) : "🌐"
    }
}

@MainActor
@Observable
final class RegionStore {
    private(set) var localeIdentifier: String = ""
    private(set) var previousIdentifier: String?
    private(set) var regions: [RegionInfo] = []
    private(set) var recentCodes: [String] = []
    var lastError: String?

    private let recentsKey = "recentRegions"

    init() {
        let names = Locale(identifier: "en")
        regions = Locale.Region.isoRegions
            .map(\.identifier)
            .filter { $0.count == 2 && $0.allSatisfy(\.isLetter) }
            .compactMap { code in
                guard let name = names.localizedString(forRegionCode: code) else { return nil }
                return RegionInfo(code: code, name: name)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        recentCodes = UserDefaults.standard.stringArray(forKey: recentsKey) ?? []
        refresh()
    }

    var currentRegionCode: String? { RegionPreferences.regionCode(of: localeIdentifier) }
    var currentRegion: RegionInfo? { currentRegionCode.flatMap(region(for:)) }
    var recentRegions: [RegionInfo] { recentCodes.compactMap(region(for:)) }

    func region(for code: String) -> RegionInfo? {
        regions.first { $0.code == code } ?? RegionInfo(code: code, name: code)
    }

    func previewIdentifier(for code: String) -> String {
        RegionPreferences.identifier(byReplacingRegionIn: localeIdentifier, with: code)
    }

    func refresh() {
        localeIdentifier = RegionPreferences.readLocaleIdentifier()
    }

    func apply(regionCode code: String) {
        refresh()
        guard code != currentRegionCode else { return }
        let old = localeIdentifier
        set(identifier: previewIdentifier(for: code), rememberingPrevious: old)
        if let oldCode = RegionPreferences.regionCode(of: old) { remember(oldCode) }
        remember(code)
    }

    func undo() {
        guard let previous = previousIdentifier else { return }
        set(identifier: previous, rememberingPrevious: nil)
    }

    private func set(identifier: String, rememberingPrevious previous: String?) {
        if RegionPreferences.writeLocaleIdentifier(identifier) {
            previousIdentifier = previous
            lastError = nil
        } else {
            lastError = "Could not save the region preference."
        }
        refresh()
    }

    private func remember(_ code: String) {
        recentCodes.removeAll { $0 == code }
        recentCodes.insert(code, at: 0)
        recentCodes = Array(recentCodes.prefix(6))
        UserDefaults.standard.set(recentCodes, forKey: recentsKey)
    }
}
