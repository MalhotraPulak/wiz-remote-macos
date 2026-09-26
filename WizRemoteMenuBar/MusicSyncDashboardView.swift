import AppKit
import SwiftUI

struct MusicSyncDashboardView: View {
    @ObservedObject var controller: MusicSyncController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                TelemetryHistoryChart(samples: controller.telemetryHistory)
                    .frame(height: 190)

                HStack(alignment: .top, spacing: 14) {
                    audioFeatures
                    onsetFeatures
                    choreography
                }

                HStack(alignment: .top, spacing: 14) {
                    rendererConfiguration
                    transport
                }

                bulbOutput
            }
            .padding(18)
        }
        .frame(minWidth: 960, minHeight: 700)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(controller.isRunning ? Color.green : Color.secondary)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text("Music Sync — Live Pipeline")
                    .font(.title2.weight(.semibold))
                Text(controller.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HeaderBadge(
                title: controller.estimatedBPM.map { "\(Int($0.rounded())) BPM" } ?? "NO BPM",
                active: controller.estimatedBPM != nil
            )
            HeaderBadge(title: controller.partySection.rawValue.uppercased(), active: true)
            HeaderBadge(
                title: controller.isBeat ? "LIGHT BEAT" : "BETWEEN BEATS",
                active: controller.isBeat
            )
        }
    }

    private var audioFeatures: some View {
        DashboardCard(title: "1 · AUDIO INPUT", subtitle: "Current analysis frame") {
            FeatureMeter(label: "Level", value: controller.level, color: .white)
            FeatureMeter(label: "Bass", value: controller.bass, color: .red)
            FeatureMeter(label: "Midrange", value: controller.midrange, color: .green)
            FeatureMeter(label: "Treble", value: controller.treble, color: .blue)
            Divider()
            FeatureMeter(label: "Overall flux", value: controller.onsetStrength, color: .purple)
            FeatureMeter(label: "Low flux", value: controller.lowOnset, color: .red.opacity(0.75))
            FeatureMeter(label: "Mid flux", value: controller.midOnset, color: .orange.opacity(0.75))
            FeatureMeter(label: "High flux", value: controller.highOnset, color: .cyan.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
    }

    private var onsetFeatures: some View {
        DashboardCard(title: "2 · PERCUSSION LANES", subtitle: "Classified spectral onsets") {
            EventMeter(
                label: "Kick",
                value: controller.kickOnset,
                triggered: controller.kickTriggered,
                color: .red
            )
            EventMeter(
                label: "Snare",
                value: controller.snareOnset,
                triggered: controller.snareTriggered,
                color: .orange
            )
            EventMeter(
                label: "Hi-hat",
                value: controller.hatOnset,
                triggered: controller.hatTriggered,
                color: .cyan
            )
            Divider()
            HStack {
                EventDot(label: "Analyzer beat", active: controller.audioBeatDetected, color: .yellow)
                Spacer()
                EventDot(label: "Rendered beat", active: controller.isBeat, color: .pink)
            }
            FeatureMeter(label: "Beat confidence", value: controller.beatConfidence, color: .yellow)
        }
        .frame(maxWidth: .infinity)
    }

    private var choreography: some View {
        DashboardCard(title: "3 · CHOREOGRAPHY", subtitle: "State used by the renderer") {
            MetricPair(label: "Style", value: controller.syncStyle.rawValue)
            MetricPair(label: "Preset", value: controller.selectedPreset.rawValue)
            MetricPair(label: "Section", value: controller.partySection.rawValue)
            MetricPair(
                label: "Position",
                value: "Bar \(controller.choreography.barIndex + 1) · Beat \((controller.choreography.beatOrdinal % 4) + 1)"
            )
            MetricPair(
                label: "Emphasis",
                value: controller.choreography.activeLightIndex < 0
                    ? "All lights"
                    : "Light \(controller.choreography.activeLightIndex + 1)"
            )
            FeatureMeter(label: "Beat pulse", value: controller.choreography.beatPulse, color: .pink)
            FeatureMeter(label: "Motion", value: controller.motionAmount, color: .mint)
            FeatureMeter(label: "Normalized level", value: controller.choreography.normalizedLevel, color: .white)
            FeatureMeter(label: "Percussive", value: controller.choreography.percussiveActivity, color: .orange)
            FeatureMeter(label: "Novelty", value: controller.choreography.structuralNovelty, color: .purple)
        }
        .frame(maxWidth: .infinity)
    }

    private var rendererConfiguration: some View {
        DashboardCard(title: "RENDERER CONFIGURATION", subtitle: "Creative controls currently applied") {
            HStack(spacing: 10) {
                CompactValue(label: "Intensity", value: percent(controller.partyIntensity))
                CompactValue(label: "Color pace", value: percent(controller.colorPace))
                CompactValue(label: "Motion bias", value: percent(controller.motionBias))
            }
            HStack(spacing: 10) {
                CompactValue(label: "Palette", value: controller.partyPalette.rawValue)
                CompactValue(
                    label: "Brightness",
                    value: "\(Int(controller.minimumBrightness))–\(Int(controller.maximumBrightness))%"
                )
                CompactValue(label: "Update rate", value: "\(controller.updateRate) Hz")
            }
            HStack(spacing: 10) {
                CompactValue(label: "Kick envelope", value: percent(controller.choreography.kickEnvelope))
                CompactValue(label: "Snare envelope", value: percent(controller.choreography.snareEnvelope))
                CompactValue(label: "Hat envelope", value: percent(controller.choreography.hatEnvelope))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var transport: some View {
        DashboardCard(title: "TRANSPORT", subtitle: "Renderer and local UDP activity") {
            HStack(spacing: 10) {
                CompactValue(label: "Rendered", value: "\(controller.framesRendered)")
                CompactValue(label: "Sent frames", value: "\(controller.framesSent)")
                CompactValue(label: "UDP packets", value: "\(controller.packetsSent)")
            }
            HStack(spacing: 10) {
                CompactValue(label: "Replies", value: "\(controller.acknowledgements)")
                CompactValue(label: "Errors", value: "\(controller.packetErrors)")
                CompactValue(
                    label: "Output",
                    value: controller.sendsToLights ? "LIVE" : "PREVIEW"
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var bulbOutput: some View {
        DashboardCard(
            title: "4 · BULB OUTPUT",
            subtitle: "Post-envelope RGB and brightness — the exact rendered frames"
        ) {
            if controller.bulbOutputs.isEmpty {
                Text("Start Music Sync to render bulb frames.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 90)
            } else {
                HStack(spacing: 12) {
                    ForEach(controller.bulbOutputs) { output in
                        BulbOutputTile(output: output)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    private func percent(_ value: Float) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

private struct TelemetryHistoryChart: View {
    let samples: [MusicSyncTelemetrySample]

    var body: some View {
        DashboardCard(title: "ROLLING HISTORY", subtitle: "Approximately the last 15 seconds") {
            GeometryReader { geometry in
                Canvas { context, size in
                    drawGrid(context: &context, size: size)
                    drawBeats(context: &context, size: size)
                    drawLine(context: &context, size: size, color: .white) { $0.level }
                    drawLine(context: &context, size: size, color: .red) { $0.kick }
                    drawLine(context: &context, size: size, color: .orange) { $0.snare }
                    drawLine(context: &context, size: size, color: .cyan) { $0.hat }
                }
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(alignment: .topLeading) {
                    HStack(spacing: 12) {
                        ChartLegend(label: "Level", color: .white)
                        ChartLegend(label: "Kick", color: .red)
                        ChartLegend(label: "Snare", color: .orange)
                        ChartLegend(label: "Hat", color: .cyan)
                        ChartLegend(label: "Detected beat", color: .yellow)
                    }
                    .padding(8)
                }
            }
        }
    }

    private func drawGrid(context: inout GraphicsContext, size: CGSize) {
        var grid = Path()
        for division in 1..<4 {
            let y = size.height * CGFloat(division) / 4
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(grid, with: .color(.secondary.opacity(0.15)), lineWidth: 1)
    }

    private func drawBeats(context: inout GraphicsContext, size: CGSize) {
        guard samples.count > 1 else { return }
        for (index, sample) in samples.enumerated() where sample.beat {
            let x = size.width * CGFloat(index) / CGFloat(samples.count - 1)
            var marker = Path()
            marker.move(to: CGPoint(x: x, y: 0))
            marker.addLine(to: CGPoint(x: x, y: size.height))
            context.stroke(marker, with: .color(.yellow.opacity(0.35)), lineWidth: 1)
        }
    }

    private func drawLine(
        context: inout GraphicsContext,
        size: CGSize,
        color: Color,
        value: (MusicSyncTelemetrySample) -> Float
    ) {
        guard samples.count > 1 else { return }
        var path = Path()
        for (index, sample) in samples.enumerated() {
            let x = size.width * CGFloat(index) / CGFloat(samples.count - 1)
            let normalized = min(1, max(0, value(sample)))
            let y = size.height * (1 - CGFloat(normalized))
            if index == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        context.stroke(path, with: .color(color.opacity(0.9)), lineWidth: 1.6)
    }
}

private struct DashboardCard<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    init(
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            content
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(.secondary.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct FeatureMeter: View {
    let label: String
    let value: Float
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 10, design: .monospaced))
                .frame(width: 92, alignment: .leading)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(.secondary.opacity(0.13))
                    Capsule()
                        .fill(color.opacity(0.82))
                        .frame(width: geometry.size.width * CGFloat(min(1, max(0, value))))
                }
            }
            .frame(height: 7)
            Text("\(Int((value * 100).rounded()))")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 25, alignment: .trailing)
        }
    }
}

private struct EventMeter: View {
    let label: String
    let value: Float
    let triggered: Bool
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(triggered ? color : color.opacity(0.16))
                .frame(width: triggered ? 12 : 8, height: triggered ? 12 : 8)
                .frame(width: 14)
                .animation(.easeOut(duration: 0.08), value: triggered)
            FeatureMeter(label: label, value: value, color: color)
        }
    }
}

private struct EventDot: View {
    let label: String
    let active: Bool
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(active ? color : color.opacity(0.17))
                .frame(width: 8, height: 8)
            Text(label)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(active ? .primary : .secondary)
        }
    }
}

private struct MetricPair: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
        }
    }
}

private struct CompactValue: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .lineLimit(1)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }
}

private struct BulbOutputTile: View {
    let output: MusicSyncBulbOutput

    private var color: Color {
        Color(
            red: Double(output.frame.color.red) / 255,
            green: Double(output.frame.color.green) / 255,
            blue: Double(output.frame.color.blue) / 255
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(output.name)
                        .font(.system(size: 12, weight: .semibold))
                    Text(output.ipAddress ?? (output.isPreview ? "Preview" : "Local UDP"))
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if output.isPreview {
                    Text("PREVIEW")
                        .font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.secondary.opacity(0.12))
                        .clipShape(Capsule())
                }
            }

            RoundedRectangle(cornerRadius: 10)
                .fill(color)
                .frame(height: 74)
                .overlay {
                    Text("\(output.frame.brightness)%")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .foregroundStyle(legibleTextColor)
                }

            Text(
                "RGB \(output.frame.color.red), \(output.frame.color.green), \(output.frame.color.blue)"
            )
            .font(.system(size: 10, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        .padding(11)
        .frame(width: 210)
        .background(.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var legibleTextColor: Color {
        let luminance = 0.2126 * Double(output.frame.color.red)
            + 0.7152 * Double(output.frame.color.green)
            + 0.0722 * Double(output.frame.color.blue)
        return luminance > 145 ? .black : .white
    }
}

private struct HeaderBadge: View {
    let title: String
    let active: Bool

    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(active ? .primary : .secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(active ? Color.accentColor.opacity(0.17) : Color.secondary.opacity(0.08))
            .clipShape(Capsule())
    }
}

private struct ChartLegend: View {
    let label: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Capsule().fill(color).frame(width: 12, height: 3)
            Text(label)
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }
}
