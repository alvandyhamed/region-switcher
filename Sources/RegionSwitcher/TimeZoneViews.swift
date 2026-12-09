import SwiftUI

/// Row used in both the popover and the full window.
struct TimeZoneRow: View {
    let zone: TimeZoneInfo
    var isCurrent = false

    var body: some View {
        TimelineView(.everyMinute) { ctx in
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(zone.city)
                    if !zone.area.isEmpty {
                        Text(zone.area).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isCurrent {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
                VStack(alignment: .trailing, spacing: 1) {
                    Text(zone.time(at: ctx.date)).monospacedDigit()
                    Text(zone.offsetText).font(.caption.monospaced()).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct CurrentTimeZoneHeader: View {
    @Environment(TimeZoneStore.self) private var tzStore
    var large = false

    var body: some View {
        let zone = tzStore.current
        TimelineView(.everyMinute) { ctx in
            HStack(spacing: 12) {
                Image(systemName: "clock.fill")
                    .font(.system(size: large ? 46 : 32))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Current Time Zone").font(.caption).foregroundStyle(.secondary)
                    Text(zone.city).font(large ? .largeTitle.bold() : .title3.bold())
                    Text("\(zone.identifier) · \(zone.offsetText)")
                        .font(.caption.monospaced()).foregroundStyle(.secondary)
                }
                Spacer()
                Text(zone.time(at: ctx.date))
                    .font(large ? .largeTitle.monospacedDigit() : .title2.monospacedDigit())
            }
        }
    }
}

/// Date & time switches, shared by the popover and the full window.
struct DateTimeSettings: View {
    @Environment(TimeZoneStore.self) private var tzStore
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 8) {
            toggle("Set time zone automatically",
                   detail: "Uses your location. Turn off to choose a zone yourself.",
                   isOn: tzStore.automaticEnabled ?? false) { tzStore.setAutomatic($0) }

            toggle("Keep my time zone after restart",
                   detail: tzStore.pinnedIdentifier.map { "Puts \($0) back if macOS changes it." }
                       ?? "If macOS changes the zone, Region Switcher puts it back.",
                   isOn: tzStore.pinnedIdentifier != nil) { tzStore.setKeepTimeZone($0) }

            HStack {
                if let net = tzStore.networkTimeEnabled {
                    toggle("Set date and time automatically",
                           detail: "Syncs the clock with Apple's time server.",
                           isOn: net) { tzStore.setNetworkTime($0) }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Set date and time automatically")
                        if !compact {
                            Text("Syncs the clock with Apple's time server.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("Check") { tzStore.checkNetworkTime() }
                        .controlSize(.small)
                }
            }

            toggle("Open at login",
                   detail: "Needed for “Keep my time zone” to work after a restart.",
                   isOn: tzStore.launchAtLogin) { tzStore.setLaunchAtLogin($0) }
        }
        .disabled(tzStore.isWorking)
        .font(compact ? .callout : .body)
    }

    private func toggle(_ title: String, detail: String, isOn: Bool, set: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: set)) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if !compact { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .toggleStyle(.switch)
        .controlSize(compact ? .mini : .small)
        .help(detail)
    }
}

/// Full-window time zone tab.
struct TimeZoneView: View {
    @Environment(TimeZoneStore.self) private var tzStore
    @Environment(RegionStore.self) private var regionStore
    @State private var search = ""
    @State private var selection: String?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                if search.isEmpty {
                    let suggested = tzStore.suggested(forRegion: regionStore.currentRegionCode)
                    if !suggested.isEmpty {
                        Section("Suggested for \(regionStore.currentRegion?.name ?? "your region")") {
                            ForEach(suggested) { row($0) }
                        }
                    }
                    if !tzStore.recents.isEmpty {
                        Section("Recent") { ForEach(tzStore.recents) { row($0) } }
                    }
                }
                Section("All Time Zones") {
                    ForEach(tzStore.search(search)) { row($0) }
                }
            }
            .searchable(text: $search, placement: .sidebar, prompt: "Search city, zone or GMT+3")
            .navigationSplitViewColumnWidth(min: 280, ideal: 320)
        } detail: {
            VStack(alignment: .leading, spacing: 20) {
                GroupBox { CurrentTimeZoneHeader(large: true).padding(6) }

                if let id = selection, id != tzStore.currentIdentifier {
                    let zone = TimeZoneInfo(identifier: id)
                    GroupBox {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(zone.city).font(.title2.bold())
                                Text(zone.longName).foregroundStyle(.secondary)
                                Text("\(zone.identifier) · \(zone.offsetText)").font(.callout.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                tzStore.apply(id)
                            } label: {
                                Label("Set Time Zone", systemImage: "clock.arrow.2.circlepath")
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .disabled(tzStore.isWorking)
                        }
                        .padding(6)
                    } label: { Text("Selected").font(.headline) }
                }

                GroupBox {
                    DateTimeSettings().padding(6)
                } label: { Text("Date & Time").font(.headline) }

                if let error = tzStore.lastError {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                }
                Text("Changing these settings asks for an administrator password.")
                    .font(.footnote).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { tzStore.refresh() }
    }

    private func row(_ zone: TimeZoneInfo) -> some View {
        TimeZoneRow(zone: zone, isCurrent: zone.identifier == tzStore.currentIdentifier).tag(zone.identifier)
    }
}

/// Time zone page inside the menu-bar popover.
struct TimeZonePopoverPage: View {
    @Environment(TimeZoneStore.self) private var tzStore
    @Environment(RegionStore.self) private var regionStore
    @State private var search = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CurrentTimeZoneHeader()
            Divider()
            TextField("Search city, zone or GMT+3", text: $search).textFieldStyle(.roundedBorder)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    if search.isEmpty {
                        let suggested = tzStore.suggested(forRegion: regionStore.currentRegionCode)
                            .filter { $0.identifier != tzStore.currentIdentifier }
                        if !suggested.isEmpty {
                            Text("Suggested for \(regionStore.currentRegion?.name ?? "region")")
                                .font(.caption.bold()).foregroundStyle(.secondary)
                            ForEach(suggested) { button($0) }
                        }
                        if !tzStore.recents.isEmpty {
                            Text("Recent").font(.caption.bold()).foregroundStyle(.secondary).padding(.top, 4)
                            ForEach(tzStore.recents) { button($0) }
                        }
                        if suggested.isEmpty && tzStore.recents.isEmpty {
                            Text("Search for a city to switch time zone.")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    } else {
                        let results = tzStore.search(search)
                        if results.isEmpty {
                            Text("No match").font(.callout).foregroundStyle(.secondary)
                        }
                        ForEach(results) { button($0) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 150)

            Divider()
            DateTimeSettings(compact: true)
            if let error = tzStore.lastError {
                Label(error, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.red)
            }
        }
        .onAppear { tzStore.refresh() }
    }

    private func button(_ zone: TimeZoneInfo) -> some View {
        HoverButton { tzStore.apply(zone.identifier) } label: {
            TimeZoneRow(zone: zone)
        }
        .disabled(tzStore.isWorking)
    }
}

/// Plain row button with a hover highlight.
struct HoverButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            label()
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .contentShape(Rectangle())
                .background(hovering ? Color.accentColor.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
