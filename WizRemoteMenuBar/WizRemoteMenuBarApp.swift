import SwiftUI

@main
struct WizRemoteMenuBarApp: App {
    @StateObject private var viewModel = BulbService(autoConnect: true)
    @StateObject private var launchAtLogin = LaunchAtLoginController(enableOnFirstLaunch: true)
    @StateObject private var musicSync = MusicSyncController()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(
                viewModel: viewModel,
                launchAtLogin: launchAtLogin,
                musicSync: musicSync
            )
        } label: {
            Image(systemName: menuBarIcon)
                .accessibilityLabel("WiZ Remote")
                .task {
                    if viewModel.bulbs.isEmpty {
                        viewModel.connectBulbs()
                    }
                }
        }
        .menuBarExtraStyle(.window)

        Window("Music Sync Dashboard", id: "music-sync-dashboard") {
            MusicSyncDashboardView(controller: musicSync)
        }
        .defaultSize(width: 1040, height: 760)
    }

    private var menuBarIcon: String {
        if viewModel.isScanning {
            return "lightbulb.min"
        }
        if viewModel.bulbs.contains(where: { $0.isOn == true }) {
            return "lightbulb.fill"
        }
        return "lightbulb"
    }
}
