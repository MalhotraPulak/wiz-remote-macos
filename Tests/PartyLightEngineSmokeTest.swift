import Foundation

@main
struct PartyLightEngineSmokeTest {
    static func main() {
        checkTempoLockAndTwoLightContrast()
        checkClub()
        checkSpatialClub()
        checkSharedColor()
        checkAmbientColorHoldAndSharedMotion()
        checkAdaptiveMotionResponse()
        checkColorPaceControl()
        checkMotionBiasControl()
        checkBrightnessLimits()
        checkGenrePresetDefinitions()
        checkOnsetLaneChoreography()
        checkReadableBeatPulse()
        checkHatDoesNotDriveBeatClock()
        checkVolumeMode()
        checkBreakdownDetection()
        print("Party light engine smoke test passed")
    }

    private static func checkSharedColor() {
        for style in MusicSyncStyle.allCases {
            let original = PartyLightEngine()
            let shared = PartyLightEngine()
            original.style = style
            shared.style = style
            for tick in 0..<65 {
                let date = Date(timeIntervalSinceReferenceDate: 5000 + Double(tick) / 10)
                let hit = tick.isMultiple(of: 5)
                let input = feature(at: date, level: hit ? 0.8 : 0.25,
                                    lowOnset: hit ? 1 : 0, midOnset: tick == 15 ? 1 : 0, isBeat: hit)
                shared.sameColor = (3..<60).contains(tick)
                original.observe(input)
                shared.observe(input)
                let expected = original.render(lightCount: 3, at: date).frames
                let actual = shared.render(lightCount: 3, at: date).frames
                precondition(actual.map(\.brightness) == expected.map(\.brightness))
                if shared.sameColor {
                    precondition(actual.allSatisfy { $0.color == expected[0].color })
                } else {
                    precondition(actual == expected)
                }
            }
        }
    }

    private static func checkSpatialClub() {
        let layout = ClubLayout(addresses: ["high", "lamp", "front"])
        precondition(layout.order(for: ["front", "lamp", "other"]) == nil)
        for selected in [["front", "lamp", "high"], ["lamp", "high", "front"]] {
            let engine = PartyLightEngine()
            engine.style = .club
            engine.clubOrder = layout.order(for: selected)
            engine.motionBias = 0.8
            let pattern = ["all", "high", "lamp", "front", "all", "front", "lamp", "high", "all", "front", "high"]
            for tick in 0...50 {
                let date = Date(timeIntervalSinceReferenceDate: 3000 + Double(tick) / 10)
                let hit = tick.isMultiple(of: 5)
                engine.observe(feature(at: date, level: hit ? 0.85 : 0.32,
                    lowOnset: hit && tick != 50 ? 1 : 0, midOnset: tick == 50 ? 1 : 0, isBeat: hit))
                let result = engine.render(lightCount: 3, at: date)
                if hit {
                    let lead = result.diagnostics.activeLightIndex
                    precondition((lead < 0 ? "all" : selected[lead]) == pattern[tick / 5])
                    if lead >= 0 {
                        precondition(result.frames[lead].brightness == result.frames.map(\.brightness).max())
                    }
                }
            }
        }
    }

    private static func checkClub() {
        let engine = PartyLightEngine()
        engine.style = .club
        engine.minimumBrightness = 18
        engine.maximumBrightness = 95
        engine.motionBias = 0.8
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        var initial: [PartyRGB] = []
        for tick in 0...70 {
            let date = start.addingTimeInterval(Double(tick) / 10)
            let kick = (tick < 50 && tick % 5 == 0) || tick == 70
            engine.observe(feature(at: date, level: kick ? 0.85 : 0,
                                   lowOnset: kick ? 1 : 0, highOnset: kick ? 0 : 1, isBeat: kick))
            let output = engine.render(lightCount: 2, at: date)
            precondition(output.triggeredBeat == kick)
            let values = output.frames.map(\.brightness)
            precondition(values.allSatisfy { (18...95).contains($0) })
            if tick == 0 { initial = output.frames.map(\.color) }
            if tick < 20 { precondition(output.frames.map(\.color) == initial) }
            if tick == 5 { precondition(values[1] > values[0] + 20) }
            if tick == 10 { precondition(values[0] > values[1] + 20) }
            if tick == 69 { precondition(values.max()! <= 20) }
            if tick == 70 { precondition(values.min()! > 80 && output.section == .drop) }
        }
    }

    private static func checkTempoLockAndTwoLightContrast() {
        let engine = PartyLightEngine()
        engine.style = .party
        let start = Date(timeIntervalSinceReferenceDate: 10_000)

        for beat in 0..<10 {
            engine.observe(
                feature(
                    at: start.addingTimeInterval(Double(beat) * 0.5),
                    level: 0.68,
                    lowOnset: 0.9,
                    midOnset: beat.isMultiple(of: 2) ? 0.2 : 0.62,
                    isBeat: true
                )
            )
        }

        let output = engine.render(
            lightCount: 2,
            at: start.addingTimeInterval(4.5)
        )
        guard let bpm = output.bpm, abs(bpm - 120) < 1 else {
            fputs("Expected a 120 BPM lock, got \(String(describing: output.bpm))\n", stderr)
            exit(1)
        }
        guard output.beatConfidence > 0.7 else {
            fputs("Expected a confident beat lock, got \(output.beatConfidence)\n", stderr)
            exit(1)
        }
        guard output.frames.count == 2 else {
            fputs("Expected two rendered light frames\n", stderr)
            exit(1)
        }
        guard output.diagnostics.beatOrdinal == 10,
              output.diagnostics.barIndex == 2,
              output.diagnostics.activeLightIndex >= 0,
              output.diagnostics.kickEnvelope > 0.5 else {
            fputs("Expected dashboard choreography diagnostics to match the rendered beat\n", stderr)
            exit(1)
        }
        let contrast = abs(output.frames[0].brightness - output.frames[1].brightness)
        guard contrast >= 25 else {
            fputs("Expected alternating bulb contrast, got \(contrast)\n", stderr)
            exit(1)
        }
    }

    private static func checkAmbientColorHoldAndSharedMotion() {
        let engine = PartyLightEngine()
        engine.style = .ambient
        let start = Date(timeIntervalSinceReferenceDate: 15_000)
        var firstFrames: [PartyLightFrame] = []
        var lastFrames: [PartyLightFrame] = []

        for beat in 0..<15 {
            let date = start.addingTimeInterval(Double(beat) * 0.5)
            engine.observe(
                feature(
                    at: date,
                    level: 0.55,
                    lowOnset: 0.7,
                    midOnset: beat.isMultiple(of: 2) ? 0.55 : 0.1,
                    isBeat: true
                )
            )
            let frames = engine.render(lightCount: 2, at: date).frames
            if beat == 0 {
                firstFrames = frames
            }
            lastFrames = frames
        }

        guard firstFrames.map(\.color) == lastFrames.map(\.color) else {
            fputs("Expected Ambient to hold its colours across several bars\n", stderr)
            exit(1)
        }
        let contrast = abs(lastFrames[0].brightness - lastFrames[1].brightness)
        guard contrast <= 5 else {
            fputs("Expected Ambient bulbs to move together, got contrast \(contrast)\n", stderr)
            exit(1)
        }
    }

    private static func checkAdaptiveMotionResponse() {
        let engine = PartyLightEngine()
        engine.style = .adaptive
        let start = Date(timeIntervalSinceReferenceDate: 17_000)

        for beat in 0..<18 {
            let date = start.addingTimeInterval(Double(beat) * 0.5)
            engine.observe(
                feature(
                    at: date,
                    level: 0.72,
                    lowOnset: 0.92,
                    midOnset: 0.66,
                    isBeat: true
                )
            )
        }

        let output = engine.render(
            lightCount: 2,
            at: start.addingTimeInterval(8.5)
        )
        guard output.motionAmount > 0.55 else {
            fputs("Expected Adaptive to increase motion for a percussive track, got \(output.motionAmount)\n", stderr)
            exit(1)
        }
        let contrast = abs(output.frames[0].brightness - output.frames[1].brightness)
        guard contrast >= 18 else {
            fputs("Expected Adaptive rhythmic contrast, got \(contrast)\n", stderr)
            exit(1)
        }
    }

    private static func checkColorPaceControl() {
        let slow = PartyLightEngine()
        slow.style = .party
        slow.colorPace = 0
        let fast = PartyLightEngine()
        fast.style = .party
        fast.colorPace = 1
        let start = Date(timeIntervalSinceReferenceDate: 18_000)
        var slowFirst: PartyRGB?
        var slowLast: PartyRGB?
        var fastFirst: PartyRGB?
        var fastLast: PartyRGB?

        for beat in 0..<7 {
            let date = start.addingTimeInterval(Double(beat) * 0.5)
            let audio = feature(
                at: date,
                level: 0.68,
                lowOnset: 0.86,
                isBeat: true
            )
            slow.observe(audio)
            fast.observe(audio)
            let slowColor = slow.render(lightCount: 2, at: date).frames[0].color
            let fastColor = fast.render(lightCount: 2, at: date).frames[0].color
            if beat == 0 {
                slowFirst = slowColor
                fastFirst = fastColor
            }
            slowLast = slowColor
            fastLast = fastColor
        }

        guard slowFirst == slowLast else {
            fputs("Expected slow Color Pace to hold the palette colour\n", stderr)
            exit(1)
        }
        guard fastFirst != fastLast else {
            fputs("Expected fast Color Pace to advance the palette colour\n", stderr)
            exit(1)
        }
    }

    private static func checkMotionBiasControl() {
        let calm = PartyLightEngine()
        calm.style = .party
        calm.motionBias = 0
        let active = PartyLightEngine()
        active.style = .party
        active.motionBias = 1
        let start = Date(timeIntervalSinceReferenceDate: 19_000)

        for beat in 0..<12 {
            let date = start.addingTimeInterval(Double(beat) * 0.5)
            let audio = feature(
                at: date,
                level: 0.7,
                lowOnset: 0.9,
                isBeat: true
            )
            calm.observe(audio)
            active.observe(audio)
        }

        let calmOutput = calm.render(lightCount: 2, at: start.addingTimeInterval(5.5))
        let activeOutput = active.render(lightCount: 2, at: start.addingTimeInterval(5.5))
        guard calmOutput.motionAmount < 0.05, activeOutput.motionAmount > 0.6 else {
            fputs(
                "Expected Motion to bias choreography, got calm=\(calmOutput.motionAmount), active=\(activeOutput.motionAmount)\n",
                stderr
            )
            exit(1)
        }
    }

    private static func checkBrightnessLimits() {
        let engine = PartyLightEngine()
        engine.style = .party
        engine.minimumBrightness = 35
        engine.maximumBrightness = 55
        let start = Date(timeIntervalSinceReferenceDate: 19_500)

        for beat in 0..<10 {
            engine.observe(
                feature(
                    at: start.addingTimeInterval(Double(beat) * 0.5),
                    level: 0.9,
                    lowOnset: 1,
                    isBeat: true
                )
            )
        }

        let output = engine.render(lightCount: 2, at: start.addingTimeInterval(4.5))
        guard output.frames.allSatisfy({ (35...55).contains($0.brightness) }) else {
            fputs("Expected every frame inside the configured brightness limits\n", stderr)
            exit(1)
        }
    }

    private static func checkGenrePresetDefinitions() {
        let genres = MusicSyncPreset.allCases.filter { $0 != .custom }
        guard genres.count == 7 else {
            fputs("Expected seven presets, got \(genres.count)\n", stderr)
            exit(1)
        }

        for genre in genres {
            guard let settings = genre.settings,
                  (0...1).contains(settings.intensity),
                  (0...1).contains(settings.colorPace),
                  (0...1).contains(settings.motion),
                  settings.minimumBrightness >= 10,
                  settings.maximumBrightness <= 100,
                  settings.minimumBrightness < settings.maximumBrightness else {
                fputs("Invalid settings for \(genre.rawValue)\n", stderr)
                exit(1)
            }
        }

        guard let softRock = MusicSyncPreset.softRock.settings,
              let rock = MusicSyncPreset.rock.settings,
              let hipHop = MusicSyncPreset.hipHop.settings,
              let indianElectronic = MusicSyncPreset.indianElectronic.settings,
              softRock.colorPace < rock.colorPace,
              softRock.motion < hipHop.motion,
              indianElectronic.style == .party,
              indianElectronic.palette == .cyber else {
            fputs("Genre presets lost their intended relative character\n", stderr)
            exit(1)
        }
    }

    private static func checkOnsetLaneChoreography() {
        let start = Date(timeIntervalSinceReferenceDate: 19_800)

        func render(kick: Float, snare: Float, hat: Float) -> [PartyLightFrame] {
            let engine = PartyLightEngine()
            engine.style = .party
            engine.motionBias = 1
            engine.observe(
                feature(
                    at: start,
                    level: 0.72,
                    lowOnset: kick,
                    midOnset: snare,
                    highOnset: hat,
                    kickOnset: kick,
                    snareOnset: snare,
                    hatOnset: hat,
                    isBeat: kick > 0.5
                )
            )
            return engine.render(lightCount: 2, at: start).frames
        }

        let kickFrames = render(kick: 0.9, snare: 0, hat: 0)
        let snareFrames = render(kick: 0, snare: 0.9, hat: 0)
        let hatFrames = render(kick: 0, snare: 0, hat: 0.9)

        guard kickFrames != snareFrames,
              snareFrames != hatFrames,
              kickFrames != hatFrames else {
            fputs("Expected kick, snare, and hat lanes to produce distinct choreography\n", stderr)
            exit(1)
        }
    }

    private static func checkReadableBeatPulse() {
        let engine = PartyLightEngine()
        engine.style = .adaptive
        engine.motionBias = 0.25
        let start = Date(timeIntervalSinceReferenceDate: 19_900)

        engine.observe(
            feature(
                at: start,
                level: 0.68,
                lowOnset: 0.9,
                kickOnset: 0.9,
                isBeat: true
            )
        )
        let beatFrames = engine.render(lightCount: 2, at: start).frames

        let releaseDate = start.addingTimeInterval(0.1)
        engine.observe(
            feature(
                at: releaseDate,
                level: 0.4,
                lowOnset: 0,
                kickOnset: 0,
                isBeat: false
            )
        )
        let releaseFrames = engine.render(lightCount: 2, at: releaseDate).frames
        let beatPeak = beatFrames.map(\.brightness).max() ?? 0
        let releasePeak = releaseFrames.map(\.brightness).max() ?? 0

        guard beatPeak > releasePeak,
              beatPeak - releasePeak <= 20 else {
            fputs(
                "Expected a smooth beat release without a flicker-sized drop, got beat=\(beatPeak), release=\(releasePeak)\n",
                stderr
            )
            exit(1)
        }
    }

    private static func checkHatDoesNotDriveBeatClock() {
        let engine = PartyLightEngine()
        engine.style = .adaptive
        let start = Date(timeIntervalSinceReferenceDate: 19_925)

        for onset in 0..<12 {
            engine.observe(
                feature(
                    at: start.addingTimeInterval(Double(onset) * 0.25),
                    level: 0.62,
                    lowOnset: 0,
                    highOnset: 0.95,
                    hatOnset: 0.95,
                    isBeat: false
                )
            )
        }

        let output = engine.render(
            lightCount: 2,
            at: start.addingTimeInterval(2.75)
        )
        guard output.bpm == nil, !output.triggeredBeat else {
            fputs("Expected hi-hat activity to stay out of the beat clock\n", stderr)
            exit(1)
        }
    }

    private static func checkVolumeMode() {
        let engine = PartyLightEngine()
        engine.style = .volume
        engine.intensity = 1
        engine.minimumBrightness = 10
        engine.maximumBrightness = 90
        let start = Date(timeIntervalSinceReferenceDate: 19_950)

        engine.observe(
            feature(
                at: start,
                level: 0.2,
                lowOnset: 1,
                midOnset: 1,
                highOnset: 1,
                isBeat: true
            )
        )
        let quiet = engine.render(lightCount: 2, at: start)

        var loud = quiet
        var previousBrightness = quiet.frames[0].brightness
        var largestStep = 0
        for step in 1...6 {
            let loudDate = start.addingTimeInterval(Double(step) * 0.1)
            engine.observe(
                feature(
                    at: loudDate,
                    level: 0.85,
                    lowOnset: 0,
                    isBeat: false
                )
            )
            loud = engine.render(lightCount: 2, at: loudDate)
            largestStep = max(
                largestStep,
                abs(loud.frames[0].brightness - previousBrightness)
            )
            previousBrightness = loud.frames[0].brightness
        }

        guard quiet.frames[0].brightness == quiet.frames[1].brightness,
              loud.frames[0].brightness == loud.frames[1].brightness,
              loud.frames[0].brightness - quiet.frames[0].brightness >= 35,
              largestStep <= 22,
              quiet.frames[0].color == loud.frames[0].color,
              !quiet.triggeredBeat,
              loud.bpm == nil else {
            fputs("Expected Volume mode to map only level to shared brightness\n", stderr)
            exit(1)
        }
    }

    private static func checkBreakdownDetection() {
        let engine = PartyLightEngine()
        let start = Date(timeIntervalSinceReferenceDate: 20_000)

        for index in 0..<12 {
            engine.observe(
                feature(
                    at: start.addingTimeInterval(Double(index) * 0.05),
                    level: 0.72,
                    lowOnset: index.isMultiple(of: 10) ? 0.8 : 0,
                    isBeat: index.isMultiple(of: 10)
                )
            )
        }
        for index in 0..<40 {
            engine.observe(
                feature(
                    at: start.addingTimeInterval(0.6 + Double(index) * 0.05),
                    level: 0.015,
                    lowOnset: 0,
                    isBeat: false
                )
            )
        }

        let output = engine.render(
            lightCount: 2,
            at: start.addingTimeInterval(2.55)
        )
        guard output.section == .breakdown else {
            fputs("Expected breakdown mode, got \(output.section.rawValue)\n", stderr)
            exit(1)
        }
    }

    private static func feature(
        at date: Date,
        level: Float,
        lowOnset: Float,
        midOnset: Float = 0,
        highOnset: Float = 0,
        kickOnset: Float? = nil,
        snareOnset: Float? = nil,
        hatOnset: Float? = nil,
        isBeat: Bool
    ) -> AudioFeatures {
        let kick = kickOnset ?? lowOnset
        let snare = snareOnset ?? midOnset
        let hat = hatOnset ?? highOnset
        return AudioFeatures(
            level: level,
            bass: level,
            midrange: level * 0.65,
            treble: level * 0.42,
            onsetStrength: max(lowOnset, midOnset),
            lowOnset: lowOnset,
            midOnset: midOnset,
            highOnset: highOnset,
            kickOnset: kick,
            snareOnset: snare,
            hatOnset: hat,
            isKick: kick > 0.34,
            isSnare: snare > 0.38,
            isHat: hat > 0.42,
            isBeat: isBeat,
            capturedAt: date
        )
    }
}
