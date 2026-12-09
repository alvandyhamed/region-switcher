import SwiftUI

struct ContentView: View {
    @Environment(RegionStore.self) private var store
    @State private var search = ""
    @State private var selection: String?

    private var filtered: [RegionInfo] {
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return store.regions }
        return store.regions.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.code.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                if search.isEmpty, !store.recentRegions.isEmpty {
                    Section("Recent") {
                        ForEach(store.recentRegions) { row($0).tag($0.code) }
                    }
                }
                Section("All Regions") {
                    ForEach(filtered) { row($0).tag($0.code) }
                }
            }
            .searchable(text: $search, placement: .sidebar, prompt: "Search country or code")
            .navigationSplitViewColumnWidth(min: 260, ideal: 300)
        } detail: {
            DetailView(selectedCode: selection ?? store.currentRegionCode)
        }
    }

    private func row(_ region: RegionInfo) -> some View {
        HStack {
            Text(region.flag)
            Text(region.name)
            Spacer()
            if region.code == store.currentRegionCode {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
            Text(region.code).font(.caption.monospaced()).foregroundStyle(.secondary)
        }
    }
}

struct DetailView: View {
    @Environment(RegionStore.self) private var store
    let selectedCode: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                currentCard

                if let code = selectedCode, let region = store.region(for: code), code != store.currentRegionCode {
                    let newID = store.previewIdentifier(for: code)
                    GroupBox {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text(region.flag).font(.system(size: 34))
                                VStack(alignment: .leading) {
                                    Text(region.name).font(.title2.bold())
                                    Text(newID).font(.callout.monospaced()).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    store.apply(regionCode: code)
                                } label: {
                                    Label("Set as Region", systemImage: "arrow.triangle.swap")
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                            }
                            Divider()
                            ComparisonGrid(current: store.localeIdentifier, proposed: newID)
                        }
                        .padding(6)
                    } label: {
                        Text("Preview").font(.headline)
                    }
                }

                if let error = store.lastError {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                }

                Text("Apps that are already open may need to be restarted to pick up the new region.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toolbar {
            ToolbarItemGroup {
                if store.previousIdentifier != nil {
                    Button { store.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                        .help("Restore the previous region")
                }
                Button { store.refresh() } label: { Label("Refresh", systemImage: "arrow.clockwise") }
            }
        }
    }

    private var currentCard: some View {
        GroupBox {
            HStack(spacing: 16) {
                Text(store.currentRegion?.flag ?? "🌐").font(.system(size: 54))
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.currentRegion?.name ?? "Unknown").font(.largeTitle.bold())
                    Text(store.localeIdentifier).font(.body.monospaced()).foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Spacer()
            }
            .padding(6)
            if selectedCode == store.currentRegionCode {
                Divider()
                ComparisonGrid(current: store.localeIdentifier, proposed: nil).padding(6)
            }
        } label: {
            Text("Current Region").font(.headline)
        }
    }
}

/// Shows how dates, numbers, currency, etc. look in the current vs. proposed locale.
struct ComparisonGrid: View {
    let current: String
    let proposed: String?

    private struct Row: Identifiable {
        let title: String
        let value: (Locale) -> String
        var id: String { title }
    }

    private static let sampleDate = Date()
    private static let rows: [Row] = [
        Row(title: "Date") { sampleDate.formatted(.dateTime.year().month(.wide).day().weekday(.wide).locale($0)) },
        Row(title: "Short date & time") { sampleDate.formatted(Date.FormatStyle(date: .numeric, time: .shortened).locale($0)) },
        Row(title: "Number") { 1234567.89.formatted(.number.locale($0)) },
        Row(title: "Currency") { loc in
            let code = loc.currency?.identifier ?? "USD"
            return 1234.5.formatted(.currency(code: code).locale(loc)) + "  (\(code))"
        },
        Row(title: "Measurement") { loc in
            switch loc.measurementSystem {
            case .metric: return "Metric"
            case .us: return "US"
            case .uk: return "UK"
            default: return loc.measurementSystem.identifier
            }
        },
        Row(title: "Temperature") { loc in
            Measurement(value: 21, unit: UnitTemperature.celsius)
                .formatted(.measurement(width: .abbreviated, usage: .weather).locale(loc))
        },
        Row(title: "First day of week") { loc in
            var cal = Calendar(identifier: .gregorian)
            cal.locale = loc
            return cal.weekdaySymbols[cal.firstWeekday - 1]
        },
    ]

    var body: some View {
        let cur = Locale(identifier: current)
        let new = proposed.map(Locale.init(identifier:))
        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
            if new != nil {
                GridRow {
                    Text("")
                    Text("Now").font(.caption.bold()).foregroundStyle(.secondary)
                    Text("After change").font(.caption.bold()).foregroundStyle(.secondary)
                }
            }
            ForEach(Self.rows) { row in
                GridRow {
                    Text(row.title).foregroundStyle(.secondary)
                    Text(row.value(cur))
                    if let new {
                        let after = row.value(new)
                        Text(after).fontWeight(after == row.value(cur) ? .regular : .semibold)
                    }
                }
            }
        }
        .textSelection(.enabled)
    }
}
