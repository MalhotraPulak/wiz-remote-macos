import AppKit
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import ImageIO
import ScreenCaptureKit
import SwiftUI

struct MovieSyncWindow: Identifiable, Hashable, Sendable {
    let id: UInt32
    let title: String
    let applicationName: String
    let bundleIdentifier: String?

    var label: String {
        title.isEmpty ? applicationName : "\(applicationName) — \(title)"
    }
}

struct MovieSyncColor: Equatable, Sendable {
    var red: Float = 0.20
    var green: Float = 0.28
    var blue: Float = 0.42
    var brightness: Int = 10

    var swiftUIColor: Color {
        Color(red: Double(red), green: Double(green), blue: Double(blue))
    }
}

struct MovieSyncAnalysis: Sendable {
    let outputColor: MovieSyncColor
    let sampleCells: [MovieSyncColor?]
    let previewJPEG: Data?
    let previewAspect: Double
}

@MainActor
final class MovieSyncController: NSObject, ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var isSelectingWindow = false
    @Published private(set) var isStarting = false
    @Published private(set) var selectedWindowLabel: String?
    @Published private(set) var statusMessage = "Open a movie in VLC, then choose its window."
    @Published private(set) var windows: [MovieSyncWindow] = []
    @Published private(set) var currentColor = MovieSyncColor()
    @Published private(set) var sampleCells = [MovieSyncColor?](repeating: nil, count: 60)
    @Published private(set) var previewJPEG: Data?
    @Published private(set) var previewAspect = 16.0 / 9.0
    @Published private(set) var framesCaptured = 0
    @Published private(set) var packetsSent = 0
    @Published private(set) var packetErrors = 0
    @Published private(set) var acknowledgements = 0
    @Published private(set) var selectedBulbIDs: Set<String> = []
    @Published var selectedWindowID: UInt32?
    @Published private(set) var sendsToLights = true
    var onTakeLights: (() -> Void)?
    var controlsLights: Bool { !savedBulbStates.isEmpty }

    func setOutput(_ enabled: Bool) {
        guard enabled != sendsToLights else { return }
        if enabled && selectedBulbIDs.isEmpty {
            statusMessage = "Select a color bulb before enabling output."
            return
        }
        sendsToLights = enabled
        guard isRunning else { return }
        if enabled {
            sendLatestColor()
        } else {
            _ = sender.restore(savedBulbStates)
            savedBulbStates = []
        }
        statusMessage = runningStatusMessage
    }
    @Published var brightnessLimit = 24.0

    private let sender = WizRealtimeSender()
    private var capture: ScreenMovieCapture?
    private var sendTimer: Timer?
    private var availableBulbs: [WizBulb] = []
    private var savedBulbStates: [WizBulb] = []
    private var hasInitializedSelection = false
    private var smoothedRed: Float?
    private var smoothedGreen: Float?
    private var smoothedBlue: Float?
    private var observesPicker = false
    private var captureGeneration = 0

    var usesSystemPicker: Bool {
        if #available(macOS 14.0, *) { return true }
        return false
    }

    var isBusy: Bool { isRunning || isSelectingWindow || isStarting }

    func updateAvailableBulbs(_ bulbs: [WizBulb]) {
        availableBulbs = bulbs.filter(\.supportsColor)
        selectedBulbIDs.formIntersection(Set(availableBulbs.map(\.id)))
        if !hasInitializedSelection, !availableBulbs.isEmpty {
            selectedBulbIDs = Set(availableBulbs.map(\.id))
            hasInitializedSelection = true
        }
    }

    func setSelected(_ selected: Bool, bulbID: String) {
        guard !isBusy || (isRunning && !sendsToLights) else { return }
        if selected {
            selectedBulbIDs.insert(bulbID)
        } else {
            selectedBulbIDs.remove(bulbID)
        }
    }

    func refreshWindows() async {
        // Enumerating windows needs a persistent TCC grant. The system picker
        // supplies an authorized filter directly, so never enumerate on 14+.
        if usesSystemPicker {
            if !isBusy {
                statusMessage = "Start capture, then select your video window in the macOS picker."
            }
            return
        }
        do {
            let content = try await shareableContent()
            let found = content.windows
                .filter { $0.isOnScreen && $0.frame.width > 240 && $0.frame.height > 160 }
                .compactMap { window -> MovieSyncWindow? in
                    guard let app = window.owningApplication else { return nil }
                    return MovieSyncWindow(
                        id: window.windowID,
                        title: window.title ?? "",
                        applicationName: app.applicationName,
                        bundleIdentifier: app.bundleIdentifier
                    )
                }
                .sorted { left, right in
                    let leftVLC = left.bundleIdentifier == "org.videolan.vlc"
                    let rightVLC = right.bundleIdentifier == "org.videolan.vlc"
                    if leftVLC != rightVLC { return leftVLC }
                    return left.label.localizedCaseInsensitiveCompare(right.label) == .orderedAscending
                }
            windows = found
            if selectedWindowID == nil || !found.contains(where: { $0.id == selectedWindowID }) {
                selectedWindowID = found.first(where: { $0.bundleIdentifier == "org.videolan.vlc" })?.id
                    ?? found.first?.id
            }
            if found.isEmpty {
                statusMessage = "No on-screen app windows found. Open VLC with a movie, then refresh."
            } else if !isRunning {
                statusMessage = found.contains(where: { $0.bundleIdentifier == "org.videolan.vlc" })
                    ? "VLC found. Choose its movie window and start capture."
                    : "Choose the window showing your movie. VLC is easiest to identify."
            }
        } catch {
            statusMessage = captureErrorMessage(error)
        }
    }

    func start() {
        guard !isBusy else { return }
        let targets = sendsToLights
            ? availableBulbs.filter { selectedBulbIDs.contains($0.id) }
            : []
        guard !sendsToLights || !targets.isEmpty else {
            statusMessage = "Select at least one color light. WiZ sockets are excluded."
            return
        }

        captureGeneration += 1
        if #available(macOS 14.0, *) {
            let picker = SCContentSharingPicker.shared
            if !observesPicker {
                picker.add(self)
                observesPicker = true
            }
            var configuration = SCContentSharingPickerConfiguration()
            configuration.allowedPickerModes = [.singleWindow]
            configuration.excludedBundleIDs = [Bundle.main.bundleIdentifier ?? "community.wizremote.mac"]
            configuration.allowsChangingSelectedContent = false
            picker.defaultConfiguration = configuration
            picker.maximumStreamCount = 1
            picker.isActive = true
            isSelectingWindow = true
            statusMessage = "Select the video window in the macOS picker, then click Share."
            picker.present(using: .window)
            return
        }

        guard let selectedWindowID,
              let selectedWindow = windows.first(where: { $0.id == selectedWindowID }) else {
            statusMessage = "Choose a visible VLC movie window first."
            return
        }
        isStarting = true
        let generation = captureGeneration
        Task {
            do {
                let content = try await shareableContent()
                guard generation == captureGeneration else { return }
                guard let window = content.windows.first(where: { $0.windowID == selectedWindow.id }) else {
                    isStarting = false
                    statusMessage = "That window is no longer available. Refresh the window list."
                    return
                }
                await beginCapture(
                    filter: SCContentFilter(desktopIndependentWindow: window),
                    size: window.frame.size,
                    label: selectedWindow.label
                )
            } catch {
                guard generation == captureGeneration else { return }
                isStarting = false
                statusMessage = captureErrorMessage(error)
            }
        }
    }

    private func beginCapture(filter: SCContentFilter, size: CGSize, label: String) async {
        isSelectingWindow = false
        isStarting = true
        selectedWindowLabel = label
        let generation = captureGeneration
        currentColor = MovieSyncColor()
        framesCaptured = 0
        packetsSent = 0
        packetErrors = 0
        acknowledgements = 0
        smoothedRed = nil
        smoothedGreen = nil
        smoothedBlue = nil
        previewJPEG = nil
        sampleCells = [MovieSyncColor?](repeating: nil, count: 60)
        statusMessage = "Starting capture of \(label)…"
        do {
            let output = ScreenMovieCapture(onAnalysis: { [weak self] analysis in
                Task { @MainActor in
                    guard let self, self.captureGeneration == generation else { return }
                    self.receive(analysis)
                }
            }, onFailure: { [weak self] error in
                Task { @MainActor in
                    guard let self, self.captureGeneration == generation else { return }
                    self.stop()
                    self.statusMessage = "Movie capture ended: \(error.localizedDescription). Start again to reselect VLC."
                }
            })
            let configuration = SCStreamConfiguration()
            configuration.width = max(320, min(1280, Int(size.width * 0.75)))
            configuration.height = max(180, Int(Double(configuration.width) * size.height / max(1, size.width)))
            configuration.minimumFrameInterval = CMTime(value: 1, timescale: 5)
            configuration.queueDepth = 3
            configuration.pixelFormat = kCVPixelFormatType_32BGRA
            configuration.showsCursor = false
            configuration.capturesAudio = false

            let stream = SCStream(filter: filter, configuration: configuration, delegate: output)
            try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "community.wizremote.movie-capture"))
            output.stream = stream
            capture = output
            try await stream.startCapture()
            guard generation == captureGeneration else {
                await output.stop()
                return
            }
            isStarting = false
            isRunning = true
            statusMessage = framesCaptured == 0
                ? "Waiting for the first video frame…"
                : runningStatusMessage
            startSendTimer()
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(5))
                guard let self, self.captureGeneration == generation,
                      self.isRunning, self.framesCaptured == 0 else { return }
                self.statusMessage = "No video frames yet. Keep the shared window open and resume playback."
            }
        } catch {
            guard generation == captureGeneration else { return }
            capture = nil
            isStarting = false
            savedBulbStates = []
            deactivatePicker()
            statusMessage = captureErrorMessage(error)
        }
    }

    func stop() {
        guard isBusy || capture != nil else { return }
        captureGeneration += 1
        isSelectingWindow = false
        isStarting = false
        sendTimer?.invalidate()
        sendTimer = nil
        if let capture {
            Task { await capture.stop() }
        }
        capture = nil
        let wasSending = !savedBulbStates.isEmpty
        _ = sender.restore(savedBulbStates)
        savedBulbStates = []
        isRunning = false
        selectedWindowLabel = nil
        previewJPEG = nil
        sampleCells = [MovieSyncColor?](repeating: nil, count: 60)
        framesCaptured = 0
        currentColor = MovieSyncColor()
        deactivatePicker()
        statusMessage = wasSending ? "Movie sync stopped and the selected lights were restored." : "Movie preview stopped."
    }

    private func deactivatePicker() {
        if #available(macOS 14.0, *), observesPicker {
            SCContentSharingPicker.shared.remove(self)
            SCContentSharingPicker.shared.isActive = false
            observesPicker = false
        }
    }

    private func startSendTimer() {
        sendTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.sendLatestColor() }
        }
        timer.tolerance = 0.035
        RunLoop.main.add(timer, forMode: .common)
        sendTimer = timer
    }

    private func receive(_ analysis: MovieSyncAnalysis) {
        if framesCaptured == 0 {
            statusMessage = runningStatusMessage
        }
        let sampled = analysis.outputColor
        sampleCells = analysis.sampleCells
        if let previewJPEG = analysis.previewJPEG {
            self.previewJPEG = previewJPEG
            previewAspect = analysis.previewAspect
        }
        let smoothing: Float = 0.25
        smoothedRed = blend(smoothedRed, sampled.red, amount: smoothing)
        smoothedGreen = blend(smoothedGreen, sampled.green, amount: smoothing)
        smoothedBlue = blend(smoothedBlue, sampled.blue, amount: smoothing)

        let red = smoothedRed ?? sampled.red
        let green = smoothedGreen ?? sampled.green
        let blue = smoothedBlue ?? sampled.blue
        let luminance = 0.2126 * red + 0.7152 * green + 0.0722 * blue
        let ceiling = Float(min(40, max(10, brightnessLimit)))
        let brightness = luminance < 0.035
            ? 10
            : Int((10 + luminance * (ceiling - 10)).rounded())
        currentColor = MovieSyncColor(
            red: red,
            green: green,
            blue: blue,
            brightness: min(Int(ceiling), max(10, brightness))
        )
        framesCaptured += 1
    }

    private var runningStatusMessage: String {
        sendsToLights
            ? "Sending movie colors to selected lights up to 3 times per second."
            : "Preview only. Turn on Send colors to control the lights."
    }

    private func sendLatestColor() {
        guard isRunning, sendsToLights, framesCaptured > 0 else { return }
        if !controlsLights {
            let selected = availableBulbs.filter { selectedBulbIDs.contains($0.id) }
            guard !selected.isEmpty else {
                setOutput(false)
                statusMessage = "Preview only. Select a color bulb and enable output."
                return
            }
            onTakeLights?()
            savedBulbStates = selected
        }

        let frame = WizMusicFrame(
            red: Int((currentColor.red * 255).rounded()),
            green: Int((currentColor.green * 255).rounded()),
            blue: Int((currentColor.blue * 255).rounded()),
            brightness: currentColor.brightness
        )
        let result = sender.send(frame, to: savedBulbStates)
        statusMessage = result.packetErrors > 0
            ? "Could not send to all lights. Check your Wi-Fi connection."
            : runningStatusMessage
        packetsSent += result.packetsSent
        packetErrors += result.packetErrors
        acknowledgements += result.acknowledgements
    }

    private func blend(_ previous: Float?, _ next: Float, amount: Float) -> Float {
        guard let previous else { return next }
        return previous + (next - previous) * amount
    }

    private func captureErrorMessage(_ error: Error) -> String {
        let detail = error.localizedDescription
        let normalized = detail.lowercased()
        if normalized.contains("tcc") || normalized.contains("declined") || normalized.contains("not authorized") {
            if usesSystemPicker {
                return "Window sharing wasn’t authorized. Start Movie Sync again and select VLC in the macOS picker. \(detail)"
            }
            return "Screen Recording is off. In System Settings → Privacy & Security → Screen Recording, enable WiZ Remote, then quit and reopen the app."
        }
        return "Could not access movie windows: \(detail)"
    }

    private func shareableContent() async throws -> SCShareableContent {
        try await withCheckedThrowingContinuation { continuation in
            SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { content, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let content {
                    continuation.resume(returning: content)
                } else {
                    continuation.resume(throwing: NSError(
                        domain: "MovieSyncCapture",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "No capturable windows are available."]
                    ))
                }
            }
        }
    }
}

@available(macOS 14.0, *)
extension MovieSyncController: SCContentSharingPickerObserver {
    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor [weak self] in
            guard let self, self.isSelectingWindow, stream == nil else { return }
            var label = "Selected movie window"
            if #available(macOS 15.2, *), let window = filter.includedWindows.first {
                label = window.title.flatMap { $0.isEmpty ? nil : $0 }
                    ?? window.owningApplication?.applicationName ?? label
            }
            await self.beginCapture(filter: filter, size: filter.contentRect.size, label: label)
        }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor [weak self] in
            guard let self, self.isSelectingWindow else { return }
            self.stop()
            self.statusMessage = "Window selection cancelled. Start Movie Sync to choose VLC."
        }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: Error) {
        Task { @MainActor [weak self] in
            guard let self, self.isSelectingWindow else { return }
            self.stop()
            self.statusMessage = "Could not open the macOS window picker: \(error.localizedDescription)"
        }
    }
}

private final class ScreenMovieCapture: NSObject, SCStreamOutput, SCStreamDelegate {
    private let onAnalysis: @Sendable (MovieSyncAnalysis) -> Void
    private let onFailure: @Sendable (Error) -> Void
    private var frameSequence = 0
    var stream: SCStream?

    init(onAnalysis: @escaping @Sendable (MovieSyncAnalysis) -> Void, onFailure: @escaping @Sendable (Error) -> Void) {
        self.onAnalysis = onAnalysis
        self.onFailure = onFailure
    }

    func stop() async {
        guard let stream else { return }
        try? await stream.stopCapture()
        self.stream = nil
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              sampleBuffer.isValid,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let status = attachments.first?[.status] as? Int,
              status == SCFrameStatus.complete.rawValue,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              let analysis = Self.analyze(pixelBuffer) else { return }
        frameSequence += 1
        let preview = frameSequence == 1 || frameSequence.isMultiple(of: 3) ? Self.previewJPEG(from: pixelBuffer) : nil
        onAnalysis(MovieSyncAnalysis(
            outputColor: analysis.outputColor,
            sampleCells: analysis.sampleCells,
            previewJPEG: preview,
            previewAspect: Double(CVPixelBufferGetWidth(pixelBuffer)) / Double(max(1, CVPixelBufferGetHeight(pixelBuffer)))
        ))
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        onFailure(error)
    }

    private static func analyze(_ pixelBuffer: CVPixelBuffer) -> (outputColor: MovieSyncColor, sampleCells: [MovieSyncColor?])? {
        guard CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let pixels = base.assumingMemoryBound(to: UInt8.self)
        let columns = 10
        let rows = 6
        var cells: [MovieSyncColor?] = []
        var outputRed: Float = 0
        var outputGreen: Float = 0
        var outputBlue: Float = 0
        var outputWeight: Float = 0

        for row in 0..<rows {
            for column in 0..<columns {
                let x0 = column * width / columns
                let x1 = (column + 1) * width / columns
                let y0 = row * height / rows
                let y1 = (row + 1) * height / rows
                let cellWidth = max(1, x1 - x0)
                let cellHeight = max(1, y1 - y0)
                let xStep = max(1, cellWidth / 8)
                let yStep = max(1, cellHeight / 8)
                var redTotal: UInt64 = 0
                var greenTotal: UInt64 = 0
                var blueTotal: UInt64 = 0
                var validCount = 0
                var pointCount = 0

                // A full-frame grid tolerates letterboxing and thin black
                // lines: individual near-black pixels are ignored in each tile.
                for y in stride(from: y0 + yStep / 2, to: y1, by: yStep) {
                    for x in stride(from: x0 + xStep / 2, to: x1, by: xStep) {
                        pointCount += 1
                        let offset = y * rowBytes + x * 4
                        let blue = UInt64(pixels[offset])
                        let green = UInt64(pixels[offset + 1])
                        let red = UInt64(pixels[offset + 2])
                        let luma = 0.0722 * Double(blue) + 0.7152 * Double(green) + 0.2126 * Double(red)
                        guard luma > 16 else { continue }
                        redTotal += red
                        greenTotal += green
                        blueTotal += blue
                        validCount += 1
                    }
                }

                guard validCount >= max(2, pointCount / 8) else {
                    cells.append(nil)
                    continue
                }

                let color = MovieSyncColor(
                    red: Float(redTotal) / Float(validCount) / 255,
                    green: Float(greenTotal) / Float(validCount) / 255,
                    blue: Float(blueTotal) / Float(validCount) / 255,
                    brightness: 10
                )
                cells.append(color)
                let luminance = 0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue
                let weight = 0.25 + luminance
                outputRed += color.red * weight
                outputGreen += color.green * weight
                outputBlue += color.blue * weight
                outputWeight += weight
            }
        }

        let outputColor: MovieSyncColor
        if outputWeight > 0 {
            outputColor = MovieSyncColor(
                red: outputRed / outputWeight,
                green: outputGreen / outputWeight,
                blue: outputBlue / outputWeight,
                brightness: 10
            )
        } else {
            outputColor = MovieSyncColor(red: 0.03, green: 0.035, blue: 0.05, brightness: 10)
        }
        return (outputColor, cells)
    }

    private static func previewJPEG(from pixelBuffer: CVPixelBuffer) -> Data? {
        guard CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let imageData = Data(bytes: base, count: rowBytes * height)
        guard let provider = CGDataProvider(data: imageData as CFData),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: rowBytes,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)
                    .union(.byteOrder32Little),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else { return nil }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.jpeg" as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.55] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}

struct MovieSyncView: View {
    @ObservedObject var controller: MovieSyncController
    let bulbs: [WizBulb]

    private var lightingDevices: [WizBulb] { bulbs.filter(\.supportsColor) }

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Movie Sync")
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                        Text("Match your WiZ lights to a video window.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    windowPicker
                    devicePicker

                    Toggle("Send colors to selected lights", isOn: Binding(
                        get: { controller.sendsToLights }, set: { controller.setOutput($0) }
                    ))
                    .disabled(controller.isSelectingWindow || controller.isStarting)

                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("Maximum brightness")
                            Spacer()
                            Text("\(Int(controller.brightnessLimit))%")
                                .monospacedDigit()
                        }
                        .font(.system(size: 12, weight: .medium))
                        Slider(value: $controller.brightnessLimit, in: 10...40, step: 1)
                        Text("Movie colors fade smoothly. Dark scenes dim the bulbs; updates are limited to 3 per second.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 10) {
                        Button(controller.isRunning ? "Stop Movie Sync" : (controller.isBusy ? "Cancel" : (controller.sendsToLights ? "Start Movie Sync" : "Start Preview"))) {
                            controller.isBusy ? controller.stop() : controller.start()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(controller.isRunning ? .orange : .blue)

                        if !controller.usesSystemPicker {
                            Button("Refresh windows") {
                                Task { await controller.refreshWindows() }
                            }
                            .disabled(controller.isBusy)
                        }
                    }

                    Text(controller.statusMessage)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if controller.isRunning && controller.sendsToLights {
                        Text("UDP packets \(controller.packetsSent) · send errors \(controller.packetErrors) · replies \(controller.acknowledgements)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(22)
            }
            .frame(width: 375)

            Divider()

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Label(controller.controlsLights ? "MOVIE SYNC" : "MOVIE COLOR PREVIEW", systemImage: "film")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(controller.isRunning ? (controller.controlsLights ? "LIVE" : "PREVIEW") : "READY")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(controller.isRunning ? Color.green.opacity(0.18) : Color.secondary.opacity(0.14))
                        .clipShape(Capsule())
                }

                sampledFrame

                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(controller.currentColor.swiftUIColor)
                        .frame(width: 76, height: 56)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.18), lineWidth: 1))
                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(controller.controlsLights ? "BULB OUTPUT" : "PREVIEW") · \(controller.currentColor.brightness)%")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Text("RGB \(Int(controller.currentColor.red * 255)), \(Int(controller.currentColor.green * 255)), \(Int(controller.currentColor.blue * 255))")
                            .font(.system(size: 13, design: .monospaced))
                        Text("10 × 6 frame samples · black pixels skipped")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack {
                    Label("Full-frame 10 × 6 sample grid", systemImage: "viewfinder")
                    Spacer()
                    Text("\(controller.framesCaptured) samples")
                        .monospacedDigit()
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task { await controller.refreshWindows() }
    }

    private var windowPicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("MOVIE WINDOW")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.secondary)
            if controller.usesSystemPicker {
                Label(controller.selectedWindowLabel ?? "Choose a video window when you start", systemImage: "macwindow")
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(2)
                Text("macOS shares only the window you select, for this session. No Settings permission toggle or app restart needed.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                Picker("Movie window", selection: $controller.selectedWindowID) {
                    Text("Choose a visible window").tag(Optional<UInt32>.none)
                    ForEach(controller.windows) { window in
                        Text(window.label).tag(Optional(window.id))
                    }
                }
                .labelsHidden()
                .disabled(controller.isBusy)
            }
        }
    }

    private var devicePicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("COLOR LIGHTS · SOCKETS EXCLUDED")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.secondary)
            if lightingDevices.isEmpty {
                Text("No color bulbs found yet. Scan for lights in the Lights tab.")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            } else {
                ForEach(Array(lightingDevices.enumerated()), id: \.element.id) { index, bulb in
                    Toggle(isOn: Binding(
                        get: { controller.selectedBulbIDs.contains(bulb.id) },
                        set: { controller.setSelected($0, bulbID: bulb.id) }
                    )) {
                        Text(bulb.moduleName ?? "WiZ light \(index + 1)")
                            .lineLimit(1)
                    }
                    .toggleStyle(.checkbox)
                    .disabled(controller.isBusy && !(controller.isRunning && !controller.sendsToLights))
                }
            }
        }
    }

    private var sampledFrame: some View {
        GeometryReader { geometry in
            ZStack {
                if let previewJPEG = controller.previewJPEG,
                   let image = NSImage(data: previewJPEG) {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(Color.black.opacity(0.22))
                        .overlay {
                            VStack(spacing: 7) {
                                Image(systemName: "film")
                                    .font(.system(size: 34, weight: .light))
                                Text("Start capture to see the video and sample grid")
                                    .font(.system(size: 12))
                            }
                            .foregroundStyle(.secondary)
                        }
                }

                VStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<10, id: \.self) { column in
                                let index = row * 10 + column
                                Rectangle()
                                    .fill(sampleFill(at: index))
                                    .overlay {
                                        Rectangle().stroke(.white.opacity(0.62), lineWidth: 1)
                                    }
                                    .overlay {
                                        if controller.sampleCells[index] == nil {
                                            Text("×")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(.white.opacity(0.7))
                                        }
                                    }
                            }
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(alignment: .topLeading) {
                Text(controller.previewJPEG == nil ? "SAMPLE REGIONS" : "LIVE FRAME · SAMPLE REGIONS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.65))
                    .clipShape(Capsule())
                    .padding(9)
            }
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.12), lineWidth: 1))
        }
        .aspectRatio(controller.previewAspect, contentMode: .fit)
        .frame(maxHeight: .infinity)
    }

    private func sampleFill(at index: Int) -> Color {
        guard controller.sampleCells.indices.contains(index),
              let sample = controller.sampleCells[index] else {
            return .black.opacity(0.70)
        }
        return sample.swiftUIColor.opacity(0.24)
    }
}
