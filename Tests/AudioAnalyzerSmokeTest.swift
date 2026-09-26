import Foundation

@main
struct AudioAnalyzerSmokeTest {
    static func main() {
        checkDominantBand(frequency: 80, expected: \AudioFeatures.bass, name: "bass")
        checkDominantBand(frequency: 1_000, expected: \AudioFeatures.midrange, name: "midrange")
        checkDominantBand(frequency: 6_000, expected: \AudioFeatures.treble, name: "treble")
        checkLowFrequencyTransient()
        checkOnsetLane(
            frequency: 80,
            expected: \AudioFeatures.kickOnset,
            competing: [\AudioFeatures.snareOnset, \AudioFeatures.hatOnset],
            triggered: \AudioFeatures.isKick,
            name: "kick"
        )
        checkOnsetLane(
            frequency: 1_000,
            expected: \AudioFeatures.snareOnset,
            competing: [\AudioFeatures.kickOnset, \AudioFeatures.hatOnset],
            triggered: \AudioFeatures.isSnare,
            name: "snare"
        )
        checkOnsetLane(
            frequency: 6_000,
            expected: \AudioFeatures.hatOnset,
            competing: [\AudioFeatures.kickOnset, \AudioFeatures.snareOnset],
            triggered: \AudioFeatures.isHat,
            name: "hat"
        )
        print("Audio analyzer smoke test passed")
    }

    private static func checkDominantBand(
        frequency: Double,
        expected: KeyPath<AudioFeatures, Float>,
        name: String
    ) {
        var latest = AudioFeatures.silence
        let analyzer = AudioFeatureAnalyzer(sampleRate: 48_000) {
            latest = $0
        }
        let samples = (0..<4_096).map { index in
            Float(0.5 * sin(2 * .pi * frequency * Double(index) / 48_000))
        }
        analyzer.consume(samples)

        let expectedValue = latest[keyPath: expected]
        let competingValues = [latest.bass, latest.midrange, latest.treble]
            .filter { $0 != expectedValue }
        guard
            latest.level > 0.3,
            expectedValue > (competingValues.max() ?? 0)
        else {
            fputs(
                "Expected \(name) dominance at \(frequency) Hz, got bass=\(latest.bass), mids=\(latest.midrange), treble=\(latest.treble)\n",
                stderr
            )
            exit(1)
        }
    }

    private static func checkLowFrequencyTransient() {
        var strongestOnset: Float = 0
        var detectedBeat = false
        let analyzer = AudioFeatureAnalyzer(sampleRate: 48_000) { features in
            strongestOnset = max(strongestOnset, features.lowOnset)
            detectedBeat = detectedBeat || features.isBeat
        }

        let frameSize = 2_048
        for block in 0..<8 {
            let amplitude = block < 6 ? 0.035 : 0.8
            let samples = (0..<frameSize).map { index in
                let sampleIndex = block * frameSize + index
                return Float(amplitude * sin(2 * .pi * 80 * Double(sampleIndex) / 48_000))
            }
            analyzer.consume(samples)
        }

        guard strongestOnset > 0.3, detectedBeat else {
            fputs(
                "Expected a bass transient and beat, got low onset=\(strongestOnset), beat=\(detectedBeat)\n",
                stderr
            )
            exit(1)
        }
    }

    private static func checkOnsetLane(
        frequency: Double,
        expected: KeyPath<AudioFeatures, Float>,
        competing: [KeyPath<AudioFeatures, Float>],
        triggered: KeyPath<AudioFeatures, Bool>,
        name: String
    ) {
        var strongestExpected: Float = 0
        var strongestCompeting: Float = 0
        var detected = false
        var detectedBeat = false
        let analyzer = AudioFeatureAnalyzer(sampleRate: 48_000) { features in
            strongestExpected = max(strongestExpected, features[keyPath: expected])
            strongestCompeting = max(
                strongestCompeting,
                competing.map { features[keyPath: $0] }.max() ?? 0
            )
            detected = detected || features[keyPath: triggered]
            detectedBeat = detectedBeat || features.isBeat
        }

        let frameSize = 2_048
        for block in 0..<8 {
            let amplitude = block < 6 ? 0.02 : 0.82
            let samples = (0..<frameSize).map { index in
                let sampleIndex = block * frameSize + index
                return Float(amplitude * sin(2 * .pi * frequency * Double(sampleIndex) / 48_000))
            }
            analyzer.consume(samples)
        }

        guard strongestExpected > 0.32,
              strongestExpected > strongestCompeting + 0.08,
              detected,
              name != "hat" || !detectedBeat else {
            fputs(
                "Expected isolated \(name) lane at \(frequency) Hz, got expected=\(strongestExpected), competing=\(strongestCompeting), triggered=\(detected), beat=\(detectedBeat)\n",
                stderr
            )
            exit(1)
        }
    }
}
