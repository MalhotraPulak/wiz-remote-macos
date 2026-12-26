import AppKit
import Foundation
import SwiftUI

struct MusicSyncTelemetrySample: Identifiable, Sendable {
    let id: Int
    let capturedAt: Date
    let level: Float
    let bass: Float
    let midrange: Float
    let treble: Float
    let kick: Float
    let snare: Float
    let hat: Float
    let beat: Bool
}

struct MusicSyncBulbOutput: Identifiable, Sendable {
    let id: String
    let name: String
    let ipAddress: String?
    let frame: PartyLightFrame
    let isPreview: Bool
}

@MainActor
final class MusicSyncController: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var level: Float = 0
    @Published private(set) var bass: Float = 0
    @Published private(set) var midrange: Float = 0
    @Published private(set) var treble: Float = 0
    @Published private(set) var kickOnset: Float = 0
    @Published private(set) var snareOnset: Float = 0
    @Published private(set) var hatOnset: Float = 0
    @Published private(set) var onsetStrength: Float = 0
    @Published private(set) var lowOnset: Float = 0
    @Published private(set) var midOnset: Float = 0
    @Published private(set) var highOnset: Float = 0
    @Published private(set) var audioBeatDetected = false
    @Published private(set) var kickTriggered = false
    @Published private(set) var snareTriggered = false
    @Published private(set) var hatTriggered = false
    @Published private(set) var isBeat = false
    @Published private(set) var statusMessage = "Ready for a system-audio test."
    @Published private(set) var selectedBulbIDs: Set<String> = []
    @Published private(set) var framesSent = 0
    @Published private(set) var packetsSent = 0
    @Published private(set) var packetErrors = 0
    @Published private(set) var acknowledgements = 0
    @Published private(set) var estimatedBPM: Double?
    @Published private(set) var beatConfidence: Float = 0
    @Published private(set) var partySection = PartySection.listening
    @Published private(set) var motionAmount: Float = 0
    @Published private(set) var choreography = PartyDiagnostics.silence
    @Published private(set) var bulbOutputs: [MusicSyncBulbOutput] = []
    @Published private(set) var telemetryHistory: [MusicSyncTelemetrySample] = []
    @Published private(set) var framesRendered = 0
    @Published private(set) var selectedPreset = MusicSyncPreset.custom
    @Published var updateRate = 10
    @Published var sendsToLights = false
    @Published var sameColor = false
    @Published var syncStyle = MusicSyncStyle.adaptive {
        didSet { markPresetCustomIfNeeded() }
    }
    @Published var partyPalette = PartyPalette.neon {
        didSet { markPresetCustomIfNeeded() }
    }
    @Published var partyIntensity = 0.85 {
        didSet { markPresetCustomIfNeeded() }
    }
    @Published var colorPace = 0.5 {
        didSet { markPresetCustomIfNeeded() }
    }
    @Published var motionBias = 0.5 {
        didSet { markPresetCustomIfNeeded() }
    }
    @Published var minimumBrightness = 10.0 {
        didSet { markPresetCustomIfNeeded() }
    }
    @Published var maximumBrightness = 100.0 {
        didSet { markPresetCustomIfNeeded() }
    }

    private let audioCapture = SystemAudioCapture()
    private let sender = WizRealtimeSender()
    private let partyEngine = PartyLightEngine()
    private let layout = ClubLayout(addresses: UserDefaults.standard.stringArray(forKey: "ClubRoomOrder") ?? [])

    func lightName(_ bulb: WizBulb, index: Int) -> String {
        if let mac = bulb.formattedMAC, let position = layout.addresses.firstIndex(of: mac),
           ClubLayout.names.indices.contains(position) {
            return ClubLayout.names[position]
        }
        return bulb.moduleName ?? "WiZ light \(index + 1)"
    }
    private var sendTimer: Timer?
    private var latestFeatures = AudioFeatures.silence
    private var availableBulbs: [WizBulb] = []
    private var savedBulbStates: [WizBulb] = []
    private var initializedSelection = false
    private var isApplyingPreset = false
    private var telemetrySequence = 0
    private var observers: [NSObjectProtocol] = []

    init() {
        observers.append(
            NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.stop(message: "Stopped before sleep and restored the selected lights.")
                }
            }
        )
        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSApplication.willTerminateNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.stop(message: "Stopped.")
                }
            }
        )
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    func updateAvailableBulbs(_ bulbs: [WizBulb]) {
        availableBulbs = bulbs.filter(\.isLightingDevice)
        let validIDs = Set(availableBulbs.map(\.id))
        selectedBulbIDs.formIntersection(validIDs)

        if !initializedSelection, !availableBulbs.isEmpty {
            selectedBulbIDs = validIDs
            initializedSelection = true
        }
    }

    func setSelected(_ selected: Bool, bulbID: String) {
        guard !isRunning else { return }
        if selected {
            selectedBulbIDs.insert(bulbID)
        } else {
            selectedBulbIDs.remove(bulbID)
        }
    }

    func toggle() {
        isRunning ? stop() : start()
    }

    func applyPreset(_ preset: MusicSyncPreset) {
        guard let settings = preset.settings else {
            selectedPreset = .custom
            return
        }

        isApplyingPreset = true
        selectedPreset = preset
        syncStyle = settings.style
        partyPalette = settings.palette
        partyIntensity = settings.intensity
        colorPace = settings.colorPace
        motionBias = settings.motion
        minimumBrightness = settings.minimumBrightness
        maximumBrightness = settings.maximumBrightness
        isApplyingPreset = false
    }

    var onTakeLights: (() -> Void)?

    func start() {
        guard !isRunning else { return }

        let targets = sendsToLights
            ? availableBulbs.filter { selectedBulbIDs.contains($0.id) }
            : []
        guard !sendsToLights || !targets.isEmpty else {
            statusMessage = "Select at least one light. Sockets are excluded."
            return
        }

        updateRate = [5, 10, 15, 20].min(by: {
            abs($0 - updateRate) < abs($1 - updateRate)
        }) ?? 10
        savedBulbStates = targets
        latestFeatures = .silence
        resetMetrics()
        partyEngine.palette = partyPalette
        partyEngine.intensity = Float(partyIntensity)
        partyEngine.style = syncStyle
        applyCreativeControls()

        do {
            try audioCapture.start { [weak self] features in
                Task { @MainActor in
                    self?.receive(features)
                }
            }
        } catch {
            savedBulbStates = []
            statusMessage = error.localizedDescription
            return
        }

        if sendsToLights { onTakeLights?() }
        isRunning = true
        startSendTimer()
        if sendsToLights {
            statusMessage = "Capturing system audio locally at \(updateRate) updates/sec."
        } else {
            statusMessage = "Capturing, analyzing, and previewing locally; light output is disabled."
        }
    }

    func stop(message: String? = nil) {
        guard isRunning || audioCapture.isRunning else { return }

        let controlledLights = !savedBulbStates.isEmpty
        sendTimer?.invalidate()
        sendTimer = nil
        audioCapture.stop()
        _ = sender.restore(savedBulbStates)
        savedBulbStates = []
        latestFeatures = .silence
        partyEngine.reset()
        isRunning = false
        isBeat = false
        estimatedBPM = nil
        beatConfidence = 0
        partySection = .listening
        motionAmount = 0
        audioBeatDetected = false
        kickTriggered = false
        snareTriggered = false
        hatTriggered = false
        choreography = .silence
        statusMessage = message ?? (controlledLights
            ? "Stopped and restored the selected lights."
            : "System-audio capture stopped.")
    }

    private func startSendTimer() {
        sendTimer?.invalidate()
        let interval = 1 / Double(updateRate)
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.sendLatestFrame()
            }
        }
        timer.tolerance = interval * 0.08
        RunLoop.main.add(timer, forMode: .common)
        sendTimer = timer
    }

    private func receive(_ features: AudioFeatures) {
        latestFeatures = features
        partyEngine.style = syncStyle
        applyCreativeControls()
        partyEngine.observe(features)
        // Send the attack on the analyzer callback and move the next decay
        // tick out by one frame so it cannot overwrite the hit immediately.
        if isRunning, partyEngine.hasClubHit {
            sendLatestFrame()
            sendTimer?.fireDate = Date().addingTimeInterval(1 / Double(updateRate))
        }
        level = features.level
        bass = features.bass
        midrange = features.midrange
        treble = features.treble
        kickOnset = features.kickOnset
        snareOnset = features.snareOnset
        hatOnset = features.hatOnset
        onsetStrength = features.onsetStrength
        lowOnset = features.lowOnset
        midOnset = features.midOnset
        highOnset = features.highOnset
        audioBeatDetected = features.isBeat
        kickTriggered = features.isKick
        snareTriggered = features.isSnare
        hatTriggered = features.isHat
        isBeat = features.isBeat
        telemetrySequence += 1
        telemetryHistory.append(
            MusicSyncTelemetrySample(
                id: telemetrySequence,
                capturedAt: features.capturedAt,
                level: features.level,
                bass: features.bass,
                midrange: features.midrange,
                treble: features.treble,
                kick: features.kickOnset,
                snare: features.snareOnset,
                hat: features.hatOnset,
                beat: features.isBeat
            )
        )
        if telemetryHistory.count > 360 {
            telemetryHistory.removeFirst(telemetryHistory.count - 360)
        }
        estimatedBPM = partyEngine.currentBPM
        beatConfidence = partyEngine.beatConfidence
        partySection = partyEngine.currentSection
        motionAmount = partyEngine.motionAmount
        if isRunning, !sendsToLights {
            statusMessage = "Audio is live. Enable light output after checking the meters."
        }
    }

    private func sendLatestFrame() {
        guard isRunning else { return }
        guard Date().timeIntervalSince(latestFeatures.capturedAt) < 0.6 else {
            statusMessage = "Capture is running, but no PCM audio has arrived yet."
            return
        }

        let targets = sendsToLights
            ? savedBulbStates
            : availableBulbs.filter { selectedBulbIDs.contains($0.id) }
        let renderCount = max(2, targets.count)
        partyEngine.clubOrder = layout.order(for: targets.map { $0.formattedMAC ?? "" })

        partyEngine.palette = partyPalette
        partyEngine.intensity = Float(partyIntensity)
        partyEngine.style = syncStyle
        applyCreativeControls()
        let partyOutput = partyEngine.render(
            lightCount: renderCount,
            at: latestFeatures.capturedAt
        )
        var framesByBulbID: [String: WizMusicFrame] = [:]
        bulbOutputs = partyOutput.frames.enumerated().map { index, frame in
            if index < targets.count {
                let bulb = targets[index]
                framesByBulbID[bulb.id] = WizMusicFrame(
                    red: frame.color.red,
                    green: frame.color.green,
                    blue: frame.color.blue,
                    brightness: frame.brightness
                )
                return MusicSyncBulbOutput(
                    id: bulb.id,
                    name: lightName(bulb, index: index),
                    ipAddress: bulb.ipAddress,
                    frame: frame,
                    isPreview: !sendsToLights
                )
            }
            return MusicSyncBulbOutput(
                id: "preview-\(index)",
                name: "Preview light \(index + 1)",
                ipAddress: nil,
                frame: frame,
                isPreview: true
            )
        }

        estimatedBPM = partyOutput.bpm
        beatConfidence = partyOutput.beatConfidence
        partySection = partyOutput.section
        motionAmount = partyOutput.motionAmount
        choreography = partyOutput.diagnostics
        isBeat = partyOutput.triggeredBeat
        framesRendered += 1

        guard sendsToLights, !targets.isEmpty else { return }
        let result = sender.send(
            framesByBulbID,
            to: targets
        )
        framesSent += 1
        packetsSent += result.packetsSent
        packetErrors += result.packetErrors
        acknowledgements += result.acknowledgements
        statusMessage = "Streaming \(updateRate) updates/sec to \(targets.count) light\(targets.count == 1 ? "" : "s")."
    }

    private func resetMetrics() {
        framesSent = 0
        packetsSent = 0
        packetErrors = 0
        acknowledgements = 0
        level = 0
        bass = 0
        midrange = 0
        treble = 0
        kickOnset = 0
        snareOnset = 0
        hatOnset = 0
        onsetStrength = 0
        lowOnset = 0
        midOnset = 0
        highOnset = 0
        audioBeatDetected = false
        kickTriggered = false
        snareTriggered = false
        hatTriggered = false
        isBeat = false
        estimatedBPM = nil
        beatConfidence = 0
        partySection = .listening
        motionAmount = 0
        choreography = .silence
        bulbOutputs = []
        telemetryHistory = []
        framesRendered = 0
        telemetrySequence = 0
        partyEngine.reset()
    }

    private func applyCreativeControls() {
        partyEngine.sameColor = sameColor
        partyEngine.colorPace = Float(colorPace)
        partyEngine.motionBias = Float(motionBias)
        partyEngine.minimumBrightness = Float(minimumBrightness)
        partyEngine.maximumBrightness = Float(maximumBrightness)
    }

    private func markPresetCustomIfNeeded() {
        guard !isApplyingPreset, selectedPreset != .custom else { return }
        selectedPreset = .custom
    }
}
