import AppKit
import SwiftUI

@main
struct RegionSwitcherApp: App {
    @State private var store = RegionStore()

    init() {
        // Menu-bar app: no Dock icon (the bundle also sets LSUIElement).
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopover()
                .environment(store)
        } label: {
            Text(store.currentRegion?.flag ?? "🌐")
        }
        .menuBarExtraStyle(.window)

        Window("Region Switcher", id: "main") {
            ContentView()
                .environment(store)
                .frame(minWidth: 760, minHeight: 480)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    store.refresh()
                }
        }
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.suppressed)
    }
}
