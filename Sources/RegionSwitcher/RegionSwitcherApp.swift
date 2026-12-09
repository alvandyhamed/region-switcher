import AppKit
import SwiftUI

@main
struct RegionSwitcherApp: App {
    @State private var store = RegionStore()
    @State private var tzStore = TimeZoneStore()

    init() {
        // Menu-bar app: no Dock icon (the bundle also sets LSUIElement).
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopover()
                .environment(store)
                .environment(tzStore)
        } label: {
            Text(store.currentRegion?.flag ?? "🌐")
        }
        .menuBarExtraStyle(.window)

        Window("Region Switcher", id: "main") {
            TabView {
                ContentView()
                    .tabItem { Label("Region", systemImage: "globe") }
                TimeZoneView()
                    .tabItem { Label("Time Zone", systemImage: "clock") }
            }
            .environment(store)
            .environment(tzStore)
            .frame(minWidth: 800, minHeight: 520)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                store.refresh()
                tzStore.refresh()
            }
        }
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.suppressed)
    }
}
