import AppKit
import SwiftUI

/// The widget shown when clicking the flag in the menu bar.
struct MenuBarPopover: View {
    @Environment(RegionStore.self) private var store
    @Environment(\.openWindow) private var openWindow
    @State private var search = ""

    private var results: [RegionInfo] {
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        return store.regions.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.code.localizedCaseInsensitiveContains(q)
        }
    }

    private var recents: [RegionInfo] {
        store.recentRegions.filter { $0.code != store.currentRegionCode }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Divider()

            TextField("Search country or code", text: $search)
                .textFieldStyle(.roundedBorder)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    if search.isEmpty {
                        if recents.isEmpty {
                            Text("Search for a country to switch region.")
                                .font(.callout).foregroundStyle(.secondary)
                                .padding(.vertical, 6)
                        } else {
                            Text("Recent").font(.caption.bold()).foregroundStyle(.secondary)
                            ForEach(recents) { RegionButton(region: $0) }
                        }
                    } else if results.isEmpty {
                        Text("No match").font(.callout).foregroundStyle(.secondary)
                    } else {
                        ForEach(results) { RegionButton(region: $0) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 220)

            if let error = store.lastError {
                Label(error, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.red)
            }

            Divider()
            HStack {
                Button("Open Full Window") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                if store.previousIdentifier != nil {
                    Button { store.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                        .help("Restore previous region")
                }
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .help("Quit")
            }
            .buttonStyle(.borderless)
        }
        .padding(14)
        .frame(width: 320)
        .onAppear { store.refresh() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text(store.currentRegion?.flag ?? "🌐").font(.system(size: 40))
            VStack(alignment: .leading, spacing: 2) {
                Text("Current Region").font(.caption).foregroundStyle(.secondary)
                Text(store.currentRegion?.name ?? "Unknown").font(.title3.bold())
                Text(store.localeIdentifier).font(.caption.monospaced()).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

private struct RegionButton: View {
    @Environment(RegionStore.self) private var store
    let region: RegionInfo
    @State private var hovering = false

    var body: some View {
        Button {
            store.apply(regionCode: region.code)
        } label: {
            HStack {
                Text(region.flag)
                Text(region.name)
                Spacer()
                Text(region.code).font(.caption.monospaced()).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .background(hovering ? Color.accentColor.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
