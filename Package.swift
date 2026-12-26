// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "WizRemote",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "WizRemote", targets: ["WizRemote"])
    ],
    targets: [
        .executableTarget(
            name: "WizRemote",
            path: ".",
            exclude: [
                ".agents",
                ".build",
                ".codex",
                ".git",
                ".gitignore",
                "ATTRIBUTION.md",
                "Packaging",
                "README.md",
                "Tests",
                "dist",
                "scripts",
                "WizRemote/Assets.xcassets",
                "WizRemoteMenuBar/LaunchAtLoginController.swift",
                "WizRemoteMenuBar/MenuBarContentView.swift",
                "WizRemoteMenuBar/WizRemoteMenuBarApp.swift"
            ],
            sources: [
                "WizRemote/BulbService.swift",
                "WizRemote/ContentView.swift",
                "WizRemote/WizRemoteApp.swift",
                "WizRemoteMenuBar/SystemAudioCapture.swift",
                "WizRemoteMenuBar/WizRealtimeSender.swift",
                "WizRemoteMenuBar/PartyLightEngine.swift",
                "WizRemoteMenuBar/MusicSyncController.swift",
                "WizRemoteMenuBar/MusicSyncPanel.swift",
                "WizRemoteMenuBar/MusicSyncDashboardView.swift",
                "WizRemoteMenuBar/MovieSyncController.swift"
            ],
            resources: [
                .process("WizRemote/on.wav"),
                .process("WizRemote/off.wav")
            ]
        )
    ]
)
