import AppKit
import SwiftUI

@main
struct RegionSwitcherApp: App {
    @State private var store = RegionStore()
    @State private var tzStore = TimeZoneStore()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // Menu-bar app: no Dock icon (the bundle also sets LSUIElement).
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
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
            .onAppear { NSApp.activate(ignoringOtherApps: true) }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                store.refresh()
                tzStore.refresh()
            }
        }
        .windowResizability(.contentMinSize)

        MenuBarExtra {
            MenuBarPopover()
                .environment(store)
                .environment(tzStore)
        } label: {
            Text(store.currentRegion?.flag ?? "🌐")
        }
        .menuBarExtraStyle(.window)
    }
}

/// Opening the app again (Finder, Launchpad, Spotlight) while it is running
/// shows the main window — useful when the menu-bar flag is hidden by the notch.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let window = sender.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) {
            window.makeKeyAndOrderFront(nil)
            sender.activate(ignoringOtherApps: true)
            return false
        }
        return true
    }
}
