import AppKit
import SwiftUI

struct MusicSyncPanel: View {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var controller: MusicSyncController
    let bulbs: [WizBulb]
    @State private var isExpanded: Bool

    init(
        controller: MusicSyncController,
        bulbs: [WizBulb],
        initiallyExpanded: Bool = false
    ) {
        _controller = ObservedObject(wrappedValue: controller)
        self.bulbs = bulbs
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    private var lightingDevices: [WizBulb] {
        bulbs.filter(\.isLightingDevice)
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 12) {
                deviceSelection
                Toggle("Send UDP colours to selected lights", isOn: $controller.sendsToLights)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .font(.system(size: 11, weight: .medium))
                    .disabled(controller.isRunning)
                partyControls
                rateSelection
                meters
                controls

                Text(controller.statusMessage)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if controller.isRunning {
                    Text(
                        "Frames \(controller.framesSent)  •  Packets \(controller.packetsSent)  •  Send errors \(controller.packetErrors)  •  Replies \(controller.acknowledgements)"
                    )
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                }
            }
            .padding(.top, 11)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: controller.isRunning ? "waveform.circle.fill" : "waveform.circle")
                    .foregroundStyle(controller.isRunning ? .green : .secondary)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Music Sync Lab")
                        .font(.system(size: 13, weight: .semibold))
                    Text(controller.isRunning ? syncSummary : "Adaptive, ambient, and party styles")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if controller.isRunning {
                    Circle()
                        .fill(controller.isBeat ? Color.yellow : Color.green)
                        .frame(width: controller.isBeat ? 11 : 7, height: controller.isBeat ? 11 : 7)
                        .animation(.easeOut(duration: 0.12), value: controller.isBeat)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    @ViewBuilder
    private var deviceSelection: some View {
        if lightingDevices.isEmpty {
            Label("No lighting devices reported brightness, white, or RGB capability.", systemImage: "exclamationmark.triangle")
                .font(.system(size: 10))
                .foregroundStyle(.orange)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("LIGHTS — SOCKETS ARE EXCLUDED")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)

                ForEach(Array(lightingDevices.enumerated()), id: \.element.id) { index, bulb in
                    Toggle(
                        isOn: Binding(
                            get: { controller.selectedBulbIDs.contains(bulb.id) },
                            set: { controller.setSelected($0, bulbID: bulb.id) }
                        )
                    ) {
                        HStack(spacing: 5) {
                            Text(controller.lightName(bulb, index: index))
                                .lineLimit(1)
                            Text(bulb.supportsColor ? "RGB" : "DIM")
                                .font(.system(size: 8, weight: .bold))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(.secondary.opacity(0.14))
                                .clipShape(Capsule())
                        }
                    }
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .disabled(controller.isRunning)
                }
            }
        }
    }

    private var rateSelection: some View {
        HStack(spacing: 9) {
            Text("UDP rate")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)

            Picker("UDP rate", selection: $controller.updateRate) {
                ForEach([5, 10, 15, 20], id: \.self) { rate in
                    Text("\(rate) Hz").tag(rate)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(controller.isRunning)
        }
    }

    private var partyControls: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Preset")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)

                Spacer()

                Picker(
                    "Preset",
                    selection: Binding(
                        get: { controller.selectedPreset },
                        set: { controller.applyPreset($0) }
                    )
                ) {
                    ForEach(MusicSyncPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 150)
            }

            HStack(spacing: 9) {
                Text("Style")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)

                Picker("Style", selection: $controller.syncStyle) {
                    ForEach(MusicSyncStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Text(styleDescription)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Text("Palette")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)

                Spacer()

                Picker("Palette", selection: $controller.partyPalette) {
                    ForEach(PartyPalette.allCases) { palette in
                        Text(palette.rawValue).tag(palette)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 105)
            }

            Toggle("Same color on all bulbs", isOn: $controller.sameColor)
                .font(.system(size: 11, weight: .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .help("Share one color while keeping each bulb’s brightness rhythm.")

            HStack(spacing: 8) {
                Text("Intensity")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 48, alignment: .leading)

                Slider(value: $controller.partyIntensity, in: 0.25...1)

                Text("\(Int(controller.partyIntensity * 100))%")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, alignment: .trailing)
            }

            ControlValueRow(
                label: "Color pace",
                value: $controller.colorPace,
                range: 0...1,
                valueText: "\(Int(controller.colorPace * 100))%"
            )

            ControlValueRow(
                label: "Motion",
                value: $controller.motionBias,
                range: 0...1,
                valueText: "\(Int(controller.motionBias * 100))%"
            )

            brightnessLimits
        }
    }

    private var brightnessLimits: some View {
        HStack(spacing: 6) {
            Text("Brightness")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 58, alignment: .leading)

            Text("\(Int(controller.minimumBrightness))")
                .font(.system(size: 8, design: .monospaced))
                .frame(width: 18, alignment: .trailing)

            Slider(value: minimumBrightnessBinding, in: 10...95)
                .controlSize(.small)
                .help("Minimum brightness")

            Text("–")
                .foregroundStyle(.secondary)

            Slider(value: maximumBrightnessBinding, in: 15...100)
                .controlSize(.small)
                .help("Maximum brightness")

            Text("\(Int(controller.maximumBrightness))%")
                .font(.system(size: 8, design: .monospaced))
                .frame(width: 28, alignment: .trailing)
        }
    }

    private var minimumBrightnessBinding: Binding<Double> {
        Binding(
            get: { controller.minimumBrightness },
            set: { controller.minimumBrightness = min($0, controller.maximumBrightness - 5) }
        )
    }

    private var maximumBrightnessBinding: Binding<Double> {
        Binding(
            get: { controller.maximumBrightness },
            set: { controller.maximumBrightness = max($0, controller.minimumBrightness + 5) }
        )
    }

    private var meters: some View {
        VStack(spacing: 6) {
            MeterRow(label: "LEVEL", value: controller.level, color: .white)
            MeterRow(label: "KICK", value: controller.kickOnset, color: .red)
            MeterRow(label: "SNARE", value: controller.snareOnset, color: .orange)
            MeterRow(label: "HAT", value: controller.hatOnset, color: .cyan)
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            Button {
                controller.toggle()
            } label: {
                Label(
                    controller.isRunning ? "Stop and Restore" : "Start Music Sync",
                    systemImage: controller.isRunning ? "stop.fill" : "play.fill"
                )
                .font(.system(size: 11, weight: .semibold))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(controller.isRunning ? .red : .accentColor)
            .disabled(
                !controller.isRunning
                    && controller.sendsToLights
                    && controller.selectedBulbIDs.isEmpty
            )

            Button {
                openWindow(id: "music-sync-dashboard")
                NSApplication.shared.activate(ignoringOtherApps: true)
            } label: {
                Image(systemName: "chart.xyaxis.line")
                    .frame(width: 20)
            }
            .buttonStyle(.bordered)
            .help("Open live music-sync dashboard")
        }
    }

    private var syncSummary: String {
        let motion = "\(Int(controller.motionAmount * 100))% motion"
        if let bpm = controller.estimatedBPM {
            return "\(controller.syncStyle.rawValue) • \(Int(bpm.rounded())) BPM • \(motion)"
        }
        return "\(controller.syncStyle.rawValue) • \(controller.partySection.rawValue) • \(motion)"
    }

    private var styleDescription: String {
        switch controller.syncStyle {
        case .adaptive:
            return "Blends slow ambience and rhythmic movement to match the track."
        case .ambient:
            return "Long colour holds, gentle fades, and shared brightness pulses."
        case .party:
            return "Fast bar changes, alternating bulbs, and strong beat accents."
        case .club:
            return "Mapped bulbs sweep both ways, then respond to kicks and snares. Every fourth hit brings all lights together."
        case .volume:
            return "One steady palette color; both bulbs follow the live audio level."
        }
    }
}

private struct ControlValueRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let valueText: String

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 58, alignment: .leading)

            Slider(value: $value, in: range)
                .controlSize(.small)

            Text(valueText)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .trailing)
        }
    }
}

private struct MeterRow: View {
    let label: String
    let value: Float
    let color: Color

    var body: some View {
        HStack(spacing: 7) {
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .leading)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.secondary.opacity(0.14))
                    Capsule()
                        .fill(color.opacity(0.82))
                        .frame(width: geometry.size.width * CGFloat(min(1, max(0, value))))
                }
            }
            .frame(height: 6)

            Text("\(Int(value * 100))")
                .font(.system(size: 8, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .trailing)
        }
    }
}
