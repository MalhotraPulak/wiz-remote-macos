import AppKit
import SwiftUI

@main
struct WizRemoteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var viewModel = BulbService()
    @StateObject private var musicSync = MusicSyncController()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel, musicSync: musicSync)
        }

        Window("Music Sync Dashboard", id: "music-sync-dashboard") {
            MusicSyncDashboardView(controller: musicSync)
        }
        .defaultSize(width: 1040, height: 760)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        DispatchQueue.main.async {
            if let window = NSApplication.shared.windows.first {
                let size = NSSize(width: 1380, height: 840)
                window.setContentSize(size)
                window.center()
                window.title = "WiZ Remote"
                window.styleMask.insert(.resizable)
            }
        }
    }
}
