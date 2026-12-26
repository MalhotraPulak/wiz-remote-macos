import Foundation

struct PartyRGB: Equatable, Sendable {
    let red: Int
    let green: Int
    let blue: Int
}

enum PartyPalette: String, CaseIterable, Identifiable, Sendable {
    case neon = "Neon"
    case club = "Club"
    case sunset = "Sunset"
    case cyber = "Cyber"

    var id: String { rawValue }

    fileprivate var colors: [PartyRGB] {
        switch self {
        case .neon:
            return [
                PartyRGB(red: 255, green: 0, blue: 116),
                PartyRGB(red: 88, green: 0, blue: 255),
                PartyRGB(red: 0, green: 210, blue: 255),
                PartyRGB(red: 255, green: 35, blue: 0)
            ]
        case .club:
            return [
                PartyRGB(red: 45, green: 0, blue: 255),
                PartyRGB(red: 195, green: 0, blue: 255),
                PartyRGB(red: 0, green: 115, blue: 255),
                PartyRGB(red: 255, green: 0, blue: 62)
            ]
        case .sunset:
            return [
                PartyRGB(red: 255, green: 35, blue: 0),
                PartyRGB(red: 255, green: 118, blue: 0),
                PartyRGB(red: 255, green: 0, blue: 92),
                PartyRGB(red: 150, green: 0, blue: 255)
            ]
        case .cyber:
            return [
                PartyRGB(red: 0, green: 255, blue: 190),
                PartyRGB(red: 0, green: 110, blue: 255),
                PartyRGB(red: 255, green: 0, blue: 220),
                PartyRGB(red: 105, green: 255, blue: 0)
            ]
        }
    }
}

enum MusicSyncStyle: String, CaseIterable, Identifiable, Sendable {
    case adaptive = "Adaptive"
    case ambient = "Ambient"
    case party = "Party"
    case club = "Club"
    case volume = "Volume"

    var id: String { rawValue }
}

struct MusicSyncPresetSettings: Sendable {
    let style: MusicSyncStyle
    let palette: PartyPalette
    let intensity: Double
    let colorPace: Double
    let motion: Double
    let minimumBrightness: Double
    let maximumBrightness: Double
}

enum MusicSyncPreset: String, CaseIterable, Identifiable, Sendable {
    case custom = "Custom"
    case birthday = "Birthday"
    case rock = "Rock"
    case softRock = "Soft Rock"
    case hipHop = "Hip-Hop"
    case pop = "Pop"
    case bollywood = "Bollywood"
    case indianElectronic = "Indian Electronic"

    var id: String { rawValue }

    var settings: MusicSyncPresetSettings? {
        switch self {
        case .custom:
            return nil
        case .birthday:
            return MusicSyncPresetSettings(
                style: .club, palette: .neon, intensity: 0.94,
                colorPace: 0.42, motion: 0.8,
                minimumBrightness: 18, maximumBrightness: 95
            )
        case .rock:
            return MusicSyncPresetSettings(
                style: .adaptive,
                palette: .sunset,
                intensity: 0.78,
                colorPace: 0.38,
                motion: 0.62,
                minimumBrightness: 15,
                maximumBrightness: 88
            )
        case .softRock:
            return MusicSyncPresetSettings(
                style: .adaptive,
                palette: .sunset,
                intensity: 0.62,
                colorPace: 0.18,
                motion: 0.3,
                minimumBrightness: 18,
                maximumBrightness: 65
            )
        case .hipHop:
            return MusicSyncPresetSettings(
                style: .adaptive,
                palette: .club,
                intensity: 0.86,
                colorPace: 0.42,
                motion: 0.72,
                minimumBrightness: 10,
                maximumBrightness: 92
            )
        case .pop:
            return MusicSyncPresetSettings(
                style: .adaptive,
                palette: .neon,
                intensity: 0.76,
                colorPace: 0.55,
                motion: 0.58,
                minimumBrightness: 15,
                maximumBrightness: 85
            )
        case .bollywood:
            return MusicSyncPresetSettings(
                style: .adaptive,
                palette: .sunset,
                intensity: 0.8,
                colorPace: 0.5,
                motion: 0.62,
                minimumBrightness: 15,
                maximumBrightness: 90
            )
        case .indianElectronic:
            return MusicSyncPresetSettings(
                style: .party,
                palette: .cyber,
                intensity: 0.92,
                colorPace: 0.78,
                motion: 0.88,
                minimumBrightness: 10,
                maximumBrightness: 100
            )
        }
    }
}

enum PartySection: String, Sendable {
    case listening = "Listening"
    case breakdown = "Breakdown"
    case build = "Build"
    case groove = "Groove"
    case drop = "Drop"
}

struct PartyLightFrame: Equatable, Sendable {
    let color: PartyRGB
    let brightness: Int
}

struct PartyDiagnostics: Sendable {
    let rawLevel: Float
    let normalizedLevel: Float
    let shortEnergy: Float
    let longEnergy: Float
    let percussiveActivity: Float
    let structuralNovelty: Float
    let kickEnvelope: Float
    let snareEnvelope: Float
    let hatEnvelope: Float
    let beatOrdinal: Int
    let barIndex: Int
    let beatPulse: Float
    let activeLightIndex: Int
    let colorIndex: Int
    let colorTransition: Float

    static let silence = PartyDiagnostics(
        rawLevel: 0,
        normalizedLevel: 0,
        shortEnergy: 0,
        longEnergy: 0,
        percussiveActivity: 0,
        structuralNovelty: 0,
        kickEnvelope: 0,
        snareEnvelope: 0,
        hatEnvelope: 0,
        beatOrdinal: 0,
        barIndex: 0,
        beatPulse: 0,
        activeLightIndex: -1,
        colorIndex: 0,
        colorTransition: 0
    )
}

struct PartyRenderOutput: Sendable {
    let frames: [PartyLightFrame]
    let bpm: Double?
    let beatConfidence: Float
    let section: PartySection
    let motionAmount: Float
    let triggeredBeat: Bool
    let diagnostics: PartyDiagnostics
}

/// Turns audio analysis into a small lighting show rather than directly mapping
/// frequency bands to RGB. It tracks quarter-note timing, keeps colors stable for
/// a bar, and uses contrast between lights to make beats visually legible.
struct ClubLayout {
    static let names = ["High left", "Right lamp", "Front right"]
    let addresses: [String]

    func order(for selected: [String]) -> [Int]? {
        guard addresses.count == 3, selected.count == 3, Set(addresses).count == 3,
              !addresses.contains(""), Set(addresses) == Set(selected) else { return nil }
        return addresses.compactMap { selected.firstIndex(of: $0) }
    }
}

final class PartyLightEngine {
    var clubOrder: [Int]?
    private var clubKick = false
    var palette: PartyPalette = .neon
    var sameColor = false
    var intensity: Float = 0.85
    var style: MusicSyncStyle = .adaptive {
        didSet {
            if oldValue != style && (oldValue == .club || style == .club) { reset() }
        }
    }
    var hasClubHit: Bool { style == .club && pendingBeat }
    private var clubStep = 0
    private var clubImpact: Float = 0
    var colorPace: Float = 0.5
    var motionBias: Float = 0.5
    var minimumBrightness: Float = 10
    var maximumBrightness: Float = 100

    private var levelFloor: Float = 0
    private var levelCeiling: Float = 0
    private var adaptiveLevel: Float = 0
    private var latestLevel: Float = 0
    private var shortEnergy: Float = 0
    private var longEnergy: Float = 0
    private var hasEnergyReference = false

    private var acceptedBeatTime: TimeInterval?
    private var beatPeriod: TimeInterval?
    private var beatIntervals: [TimeInterval] = []
    private var beatOrdinal = 0
    private var lastRenderedOrdinal: Int?
    private(set) var beatConfidence: Float = 0

    private var pendingBeat = false
    private var pendingKick: Float = 0
    private var pendingSnare: Float = 0
    private var pendingHat: Float = 0
    private var lastOnsetEnvelopeTime: TimeInterval?

    private var percussiveActivity: Float = 0
    private var onsetTimes: [TimeInterval] = []
    private var lastOnsetTime: TimeInterval?
    private var timbreProfile = [Float](repeating: 0, count: 3)
    private var hasTimbreProfile = false
    private var structuralNovelty: Float = 0
    private(set) var motionAmount: Float = 0

    private var currentColorIndex = 0
    private var previousColorIndex = 0
    private var colorChangedAt: TimeInterval?
    private var lastPartyBar: Int?
    private var renderedStyle: MusicSyncStyle?

    private var section: PartySection = .listening
    private var quietSince: TimeInterval?
    private var dropUntil: TimeInterval = 0
    private var renderedBrightness: [Float] = []
    private var lastBrightnessRenderTime: TimeInterval?

    var currentBPM: Double? {
        guard let beatPeriod, beatConfidence >= 0.18 else { return nil }
        return 60 / beatPeriod
    }

    var currentSection: PartySection { section }

    func reset() {
        clubStep = 0
        clubImpact = 0
        levelFloor = 0
        levelCeiling = 0
        adaptiveLevel = 0
        latestLevel = 0
        shortEnergy = 0
        longEnergy = 0
        hasEnergyReference = false
        acceptedBeatTime = nil
        beatPeriod = nil
        beatIntervals.removeAll(keepingCapacity: true)
        beatOrdinal = 0
        lastRenderedOrdinal = nil
        beatConfidence = 0
        pendingBeat = false
        pendingKick = 0
        pendingSnare = 0
        pendingHat = 0
        lastOnsetEnvelopeTime = nil
        percussiveActivity = 0
        onsetTimes.removeAll(keepingCapacity: true)
        lastOnsetTime = nil
        timbreProfile = [Float](repeating: 0, count: 3)
        hasTimbreProfile = false
        structuralNovelty = 0
        motionAmount = 0
        currentColorIndex = 0
        previousColorIndex = 0
        colorChangedAt = nil
        lastPartyBar = nil
        renderedStyle = nil
        section = .listening
        quietSince = nil
        dropUntil = 0
        renderedBrightness.removeAll(keepingCapacity: true)
        lastBrightnessRenderTime = nil
    }

    func observe(_ features: AudioFeatures) {
        let timestamp = features.capturedAt.timeIntervalSinceReferenceDate
        latestLevel = min(1, max(0, features.level))
        updateAdaptiveEnergy(features.level)

        if style == .volume {
            motionAmount = 0
            return
        }

        updateOnsetEnvelopes(features, at: timestamp)
        updateMusicalCharacter(features, at: timestamp)

        let beatEvidence = max(
            features.kickOnset * 1.18,
            features.snareOnset * 0.78
        )
        if style == .club {
            let kick = features.isKick || features.kickOnset >= 0.5
            let backbeat = features.isSnare && features.snareOnset >= 0.58
            let gap = timestamp - (acceptedBeatTime ?? timestamp)
            let spacing = beatConfidence > 0.55 ? (beatPeriod ?? 0.4) * 0.68 : 0.24
            if latestLevel > 0.025, kick || backbeat,
               acceptedBeatTime == nil || gap >= spacing {
                let restart = acceptedBeatTime == nil || gap > 1.35 || section == .breakdown
                if restart {
                    acceptedBeatTime = nil
                    beatIntervals.removeAll()
                    beatPeriod = nil
                    beatConfidence = 0
                }
                registerBeatCandidate(at: timestamp, strength: 1)
                clubStep = restart ? 0 : clubStep + 1
                clubImpact = kick ? 0.72 + 0.28 * features.kickOnset : 0.68
                clubKick = kick
                if restart && beatOrdinal > 1 && kick {
                    dropUntil = timestamp + 1.5
                }
            }
        } else if features.isBeat
            || features.isKick
            || (features.isSnare && features.snareOnset > 0.55)
            || beatEvidence > 0.58 {
            registerBeatCandidate(at: timestamp, strength: beatEvidence)
        }

        updateSection(at: timestamp, lowOnset: features.kickOnset)
        updateMotionAmount()
    }

    func render(lightCount: Int, at date: Date) -> PartyRenderOutput {
        guard lightCount > 0 else {
            return PartyRenderOutput(
                frames: [],
                bpm: currentBPM,
                beatConfidence: beatConfidence,
                section: section,
                motionAmount: motionAmount,
                triggeredBeat: false,
                diagnostics: diagnostics(
                    beatOrdinal: beatOrdinal,
                    barIndex: max(0, beatOrdinal / 4),
                    beatPulse: 0,
                    activeLightIndex: -1,
                    colorTransition: 0
                )
            )
        }

        if style == .volume {
            return renderVolume(lightCount: lightCount, at: date)
        }

        let timestamp = date.timeIntervalSinceReferenceDate
        if style == .club {
            return renderClub(count: lightCount, at: timestamp)
        }
        let timing = effectiveBeatTiming(at: timestamp)
        let triggeredBeat = pendingBeat
            || (acceptedBeatTime != nil && timing.ordinal != lastRenderedOrdinal)
        if triggeredBeat {
            lastRenderedOrdinal = timing.ordinal
        }

        let strength = min(1, max(0.25, intensity))
        let pulse = max(timing.pulse, triggeredBeat ? 1 : 0)
        let downbeat = timing.ordinal.isMultiple(of: 4)
        let bar = max(0, timing.ordinal / 4)
        let colors = palette.colors
        updateColorState(
            at: timestamp,
            bar: bar,
            triggeredBeat: triggeredBeat,
            colorCount: colors.count
        )

        let transitionProgress = colorTransitionProgress(at: timestamp)
        let rhythmicScale: Float
        let alternation: Float
        let colorSeparation: Float
        switch style {
        case .adaptive:
            rhythmicScale = 0.46 + 0.54 * motionAmount
            alternation = 0.2 + 0.8 * motionAmount
            colorSeparation = 0.45
        case .ambient:
            rhythmicScale = 0.32 + 0.26 * motionAmount
            alternation = 0.04 + 0.46 * motionAmount
            colorSeparation = 0.2
        case .party:
            rhythmicScale = 0.68 + 0.32 * motionAmount
            alternation = 0.12 + 0.88 * motionAmount
            colorSeparation = 1
        case .club:
            preconditionFailure("Club uses its own renderer")
        case .volume:
            // Volume mode returns before rhythmic rendering.
            rhythmicScale = 0
            alternation = 0
            colorSeparation = 0
        }

        let requestedMinimum = min(100, max(10, minimumBrightness))
        let requestedMaximum = min(100, max(10, maximumBrightness))
        let brightnessFloor = min(requestedMinimum, requestedMaximum)
        let brightnessCeiling = max(requestedMinimum, requestedMaximum)

        var frames: [PartyLightFrame] = []
        frames.reserveCapacity(lightCount)
        let snareSwitchesSide = pendingSnare > 0.48
        let activeLight = (timing.ordinal + (snareSwitchesSide ? 1 : 0)) % lightCount

        for lightIndex in 0..<lightCount {
            let isActive = downbeat || lightIndex == activeLight
            let activeWeight: Float = downbeat || isActive ? 1 : 1 - alternation

            let partyAccent = style == .party && pendingSnare > 0.52 ? 1 : 0
            let dropAccent = style == .party && section == .drop && downbeat ? 2 : 0
            let offset = (sameColor ? 0 : lightIndex) + partyAccent + dropAccent
            let previousColor = colors[(previousColorIndex + offset) % colors.count]
            let nextColor = colors[(currentColorIndex + offset) % colors.count]
            let individualColor = interpolate(
                previousColor,
                nextColor,
                progress: transitionProgress
            )
            let previousPrimary = colors[previousColorIndex % colors.count]
            let nextPrimary = colors[currentColorIndex % colors.count]
            let primaryColor = interpolate(
                previousPrimary,
                nextPrimary,
                progress: transitionProgress
            )
            let renderedColor = interpolate(
                primaryColor,
                individualColor,
                progress: colorSeparation
            )

            let quietBase: Float = style == .ambient
                ? 16 + 28 * adaptiveLevel
                : 10 + 22 * adaptiveLevel
            let pulseRange = (18 + 54 * strength) * rhythmicScale * pulse
            var brightness = quietBase + pulseRange * (0.34 + 0.66 * activeWeight)
            switch section {
            case .listening:
                brightness = min(brightness, style == .party ? 42 : 52)
            case .breakdown:
                brightness = 16 + 34 * adaptiveLevel
                    + 12 * pulse * rhythmicScale * activeWeight
            case .build:
                brightness += 8 * strength * rhythmicScale
            case .groove:
                break
            case .drop:
                brightness += (downbeat ? 18 : 7) * strength * rhythmicScale
            }

            // Apply the short instrument accents after section shaping so a
            // listening/breakdown ceiling does not erase the onset event.
            let laneExpression: Float = style == .ambient
                ? 0.38
                : max(0.58, rhythmicScale)
            let kickWeight: Float = style == .ambient
                ? 1
                : 0.5 + 0.5 * activeWeight
            brightness += 25 * pendingKick * laneExpression
                * kickWeight
            if lightIndex == activeLight {
                brightness += 18 * pendingSnare * laneExpression
            }
            let hatLight = (timing.ordinal + 1) % lightCount
            if lightIndex == hatLight {
                brightness += 11 * pendingHat * laneExpression
            }
            if style == .adaptive, triggeredBeat {
                let impact = max(pendingKick, pendingSnare * 0.72)
                if lightIndex == activeLight {
                    brightness += 18 * impact * (0.55 + 0.45 * motionAmount)
                }
            }

            frames.append(
                PartyLightFrame(
                    color: renderedColor,
                    brightness: Int(
                        min(
                            brightnessCeiling,
                            max(brightnessFloor, brightness.rounded())
                        )
                    )
                )
            )
        }

        pendingBeat = false

        return PartyRenderOutput(
            frames: smoothBrightness(frames, at: timestamp),
            bpm: currentBPM,
            beatConfidence: beatConfidence,
            section: section,
            motionAmount: motionAmount,
            triggeredBeat: triggeredBeat,
            diagnostics: diagnostics(
                beatOrdinal: timing.ordinal,
                barIndex: bar,
                beatPulse: pulse,
                activeLightIndex: downbeat ? -1 : activeLight,
                colorTransition: transitionProgress
            )
        )
    }

    private func renderClub(count: Int, at time: TimeInterval) -> PartyRenderOutput {
        let age = max(0, time - (acceptedBeatTime ?? time))
        let hit = pendingBeat && age < 0.23
        pendingBeat = false
        let bar = clubStep / 4
        updateColorState(at: time, bar: bar, triggeredBeat: hit, colorCount: palette.colors.count)
        let fade = colorTransitionProgress(at: time)
        let step = clubStep % 4
        let together = step == 0 || count == 1
        var lead = (clubStep - bar) % count
        var spatial = false
        if let order = clubOrder, count == 3, order.count == 3 {
            spatial = true
            // Two four-hit sweeps, then two groups of bass/snare responses.
            if bar % 4 < 2 {
                let position = max(0, step - 1)
                lead = order[bar.isMultiple(of: 2) ? position : 2 - position]
            } else {
                lead = order[clubKick ? 2 : 0]
            }
        }
        let decay = min(0.18, max(0.095, (beatPeriod ?? 0.5) * 0.29))
        let pulse: Float = acceptedBeatTime == nil ? 0 :
            clubImpact * (hit ? 1 : Float(exp(-max(0, age - 0.065) / decay)))
        let low = min(100, max(10, min(minimumBrightness, maximumBrightness)))
        let high = min(100, max(10, max(minimumBrightness, maximumBrightness)))
        let base = 0.16 * adaptiveLevel + (section == .build ? 0.08 : 0)
        let colors = palette.colors
        let frames = (0..<count).map { index -> PartyLightFrame in
            let motion = min(1, max(0, motionBias))
            var focus: Float = together || index == lead ? 1 : 1 - 0.85 * motion
            if spatial && !together && bar % 4 >= 2 && index == clubOrder?[1] {
                // The nearby lamp echoes the main hit after a short delay.
                let echo = max(0, 1 - abs(Float(age) - 0.14) / 0.1)
                focus += motion * echo * 0.82
            }
            let accent: Float = section == .drop ? 1.18 : (together ? 1 : 0.87)
            let value = base + (1 - base) * pulse * focus * accent * intensity
            let position = spatial ? (clubOrder?.firstIndex(of: index) ?? index) : index
            let offset = sameColor || (spatial && section == .drop && together) ? 0 : position
            let color = interpolate(colors[(previousColorIndex + offset) % colors.count],
                                    colors[(currentColorIndex + offset) % colors.count], progress: fade)
            return PartyLightFrame(color: color, brightness: Int(mix(low, high, amount: value).rounded()))
        }
        let output = smoothBrightness(frames, at: time).map {
            PartyLightFrame(color: $0.color, brightness: min(Int(high), max(Int(low), $0.brightness)))
        }
        return PartyRenderOutput(frames: output, bpm: currentBPM, beatConfidence: beatConfidence,
            section: section, motionAmount: motionAmount, triggeredBeat: hit,
            diagnostics: diagnostics(beatOrdinal: clubStep, barIndex: bar, beatPulse: pulse,
                                     activeLightIndex: together ? -1 : lead, colorTransition: fade))
    }

    private func updateAdaptiveEnergy(_ level: Float) {
        if !hasEnergyReference {
            levelFloor = max(0, level * 0.35)
            levelCeiling = max(0.22, level)
            shortEnergy = level
            longEnergy = level
            hasEnergyReference = true
        }

        if level < levelFloor {
            levelFloor = levelFloor * 0.72 + level * 0.28
        } else {
            levelFloor += (level - levelFloor) * 0.002
        }

        if level > levelCeiling {
            levelCeiling = levelCeiling * 0.45 + level * 0.55
        } else {
            levelCeiling += (level - levelCeiling) * 0.006
        }

        let dynamicRange = max(0.14, levelCeiling - levelFloor)
        let normalized = min(1, max(0, (level - levelFloor) / dynamicRange))
        adaptiveLevel += (normalized - adaptiveLevel) * (normalized > adaptiveLevel ? 0.42 : 0.11)
        shortEnergy += (adaptiveLevel - shortEnergy) * 0.16
        longEnergy += (adaptiveLevel - longEnergy) * 0.018
    }

    private func renderVolume(lightCount: Int, at date: Date) -> PartyRenderOutput {
        let requestedMinimum = min(100, max(10, minimumBrightness))
        let requestedMaximum = min(100, max(10, maximumBrightness))
        let brightnessFloor = min(requestedMinimum, requestedMaximum)
        let brightnessCeiling = max(requestedMinimum, requestedMaximum)
        let gain = min(1, max(0.25, intensity))
        let response = min(1, max(0, adaptiveLevel * gain))
        let brightness = Int(
            (brightnessFloor + (brightnessCeiling - brightnessFloor) * response).rounded()
        )
        let frame = PartyLightFrame(
            color: palette.colors[0],
            brightness: brightness
        )

        let frames = smoothBrightness(
            Array(repeating: frame, count: lightCount),
            at: date.timeIntervalSinceReferenceDate
        )

        return PartyRenderOutput(
            frames: frames,
            bpm: nil,
            beatConfidence: 0,
            section: .listening,
            motionAmount: 0,
            triggeredBeat: false,
            diagnostics: diagnostics(
                beatOrdinal: 0,
                barIndex: 0,
                beatPulse: response,
                activeLightIndex: -1,
                colorTransition: 1
            )
        )
    }

    private func diagnostics(
        beatOrdinal: Int,
        barIndex: Int,
        beatPulse: Float,
        activeLightIndex: Int,
        colorTransition: Float
    ) -> PartyDiagnostics {
        PartyDiagnostics(
            rawLevel: latestLevel,
            normalizedLevel: adaptiveLevel,
            shortEnergy: shortEnergy,
            longEnergy: longEnergy,
            percussiveActivity: percussiveActivity,
            structuralNovelty: structuralNovelty,
            kickEnvelope: pendingKick,
            snareEnvelope: pendingSnare,
            hatEnvelope: pendingHat,
            beatOrdinal: beatOrdinal,
            barIndex: barIndex,
            beatPulse: beatPulse,
            activeLightIndex: activeLightIndex,
            colorIndex: currentColorIndex,
            colorTransition: colorTransition
        )
    }

    /// Network bulbs make raw 10 Hz brightness changes look like flicker. This
    /// envelope keeps attacks readable while turning the release and alternating
    /// bulb emphasis into a fade. It is deliberately slower for the calmer
    /// styles and for the simple volume follower.
    private func smoothBrightness(
        _ frames: [PartyLightFrame],
        at timestamp: TimeInterval
    ) -> [PartyLightFrame] {
        guard !frames.isEmpty else { return frames }
        guard renderedBrightness.count == frames.count,
              let previousTime = lastBrightnessRenderTime else {
            renderedBrightness = frames.map { Float($0.brightness) }
            lastBrightnessRenderTime = timestamp
            return frames
        }

        let elapsed = min(0.35, max(0.016, timestamp - previousTime))
        lastBrightnessRenderTime = timestamp
        let attack: TimeInterval
        let release: TimeInterval
        switch style {
        case .volume:
            attack = 0.2
            release = 0.62
        case .ambient:
            attack = 0.18
            release = 0.72
        case .adaptive:
            attack = 0.09
            release = 0.4
        case .party:
            attack = 0.075
            release = 0.34
        case .club:
            attack = 0.018
            release = 0.15
        }

        return frames.enumerated().map { index, frame in
            let previous = renderedBrightness[index]
            let target = Float(frame.brightness)
            let timeConstant = target > previous ? attack : release
            let coefficient = Float(1 - exp(-elapsed / timeConstant))
            var next = previous + (target - previous) * coefficient
            if abs(target - next) < 1.25 {
                next = target
            }
            renderedBrightness[index] = next
            return PartyLightFrame(
                color: frame.color,
                brightness: Int(next.rounded())
            )
        }
    }

    /// Keeps percussive events visible long enough for a network bulb to show
    /// them. A single analyzer frame is only about 43 ms, while WiZ updates are
    /// normally sent every 100 ms, so clearing an onset after one render makes
    /// legitimate beats easy to miss.
    private func updateOnsetEnvelopes(_ features: AudioFeatures, at timestamp: TimeInterval) {
        if let previousTime = lastOnsetEnvelopeTime {
            let elapsed = max(0, timestamp - previousTime)
            pendingKick *= Float(exp(-elapsed / 0.23))
            pendingSnare *= Float(exp(-elapsed / 0.18))
            pendingHat *= Float(exp(-elapsed / 0.1))
        }
        lastOnsetEnvelopeTime = timestamp

        pendingKick = max(pendingKick, features.kickOnset)
        pendingSnare = max(pendingSnare, features.snareOnset)
        pendingHat = max(pendingHat, features.hatOnset)
    }

    private func updateMusicalCharacter(_ features: AudioFeatures, at timestamp: TimeInterval) {
        let transient = max(
            features.kickOnset,
            features.snareOnset,
            features.hatOnset,
            features.onsetStrength
        )
        percussiveActivity += (transient - percussiveActivity)
            * (transient > percussiveActivity ? 0.2 : 0.025)

        if transient > 0.28,
           lastOnsetTime.map({ timestamp - $0 >= 0.12 }) ?? true {
            onsetTimes.append(timestamp)
            lastOnsetTime = timestamp
        }
        onsetTimes.removeAll { $0 < timestamp - 6 }

        let total = max(0.001, features.bass + features.midrange + features.treble)
        let currentProfile = [
            features.bass / total,
            features.midrange / total,
            features.treble / total
        ]
        guard hasTimbreProfile else {
            timbreProfile = currentProfile
            hasTimbreProfile = true
            return
        }

        var squaredDistance: Float = 0
        for index in currentProfile.indices {
            let difference = currentProfile[index] - timbreProfile[index]
            squaredDistance += difference * difference
            timbreProfile[index] += difference * 0.012
        }
        let timbreChange = min(1, sqrt(squaredDistance) * 2.5)
        let energyChange = min(1, abs(shortEnergy - longEnergy) * 1.8)
        let novelty = min(1, timbreChange * 0.72 + energyChange * 0.28)
        structuralNovelty += (novelty - structuralNovelty)
            * (novelty > structuralNovelty ? 0.28 : 0.025)
    }

    private func updateMotionAmount() {
        let target: Float
        switch style {
        case .ambient:
            target = 0.06
        case .party:
            target = 1
        case .club:
            motionAmount = min(1, max(0, motionBias))
            return
        case .volume:
            target = 0
        case .adaptive:
            let onsetRate = Float(onsetTimes.count) / 6
            let rhythmicDensity = min(1, onsetRate / 3.2)
            var adaptiveTarget = beatConfidence * 0.43
                + percussiveActivity * 0.37
                + rhythmicDensity * 0.2
            switch section {
            case .listening:
                adaptiveTarget *= 0.55
            case .breakdown:
                adaptiveTarget *= 0.28
            case .build:
                adaptiveTarget = min(1, adaptiveTarget + 0.12)
            case .groove:
                break
            case .drop:
                adaptiveTarget = max(0.84, adaptiveTarget)
            }
            target = adaptiveTarget
        }

        let adjustedTarget = applyMotionBias(to: target)
        let riseCoefficient: Float = style == .party ? 0.2 : 0.08
        motionAmount += (adjustedTarget - motionAmount)
            * (adjustedTarget > motionAmount ? riseCoefficient : 0.022)
        motionAmount = min(1, max(0, motionAmount))
    }

    private func applyMotionBias(to value: Float) -> Float {
        let bias = min(1, max(0, motionBias))
        if bias < 0.5 {
            return value * (bias / 0.5)
        }
        return value + (1 - value) * ((bias - 0.5) / 0.5)
    }

    private func updateColorState(
        at timestamp: TimeInterval,
        bar: Int,
        triggeredBeat: Bool,
        colorCount: Int
    ) {
        guard colorCount > 0 else { return }
        let partyCycle = partyColorCycle(for: bar)
        guard colorChangedAt != nil else {
            currentColorIndex = 0
            previousColorIndex = 0
            colorChangedAt = timestamp
            lastPartyBar = partyCycle
            renderedStyle = style
            return
        }

        if renderedStyle != style {
            renderedStyle = style
            previousColorIndex = currentColorIndex
            colorChangedAt = timestamp
            lastPartyBar = partyCycle
        }

        let dwell = timestamp - (colorChangedAt ?? timestamp)
        let dwellScale = Double(colorDwellScale())
        let shouldAdvance: Bool
        switch style {
        case .party, .club:
            shouldAdvance = triggeredBeat && partyCycle != lastPartyBar
        case .ambient:
            shouldAdvance = dwell >= 12 * dwellScale
                && ((triggeredBeat && structuralNovelty > 0.52)
                    || dwell >= 30 * dwellScale)
        case .adaptive:
            let minimumDwell = Double(mix(12, 4, amount: motionAmount)) * dwellScale
            let maximumDwell = Double(mix(28, 10, amount: motionAmount)) * dwellScale
            let noveltyThreshold = mix(0.55, 0.34, amount: motionAmount)
            shouldAdvance = dwell >= minimumDwell
                && ((triggeredBeat && structuralNovelty > noveltyThreshold)
                    || dwell >= maximumDwell)
        case .volume:
            shouldAdvance = false
        }

        guard shouldAdvance else { return }
        previousColorIndex = currentColorIndex
        currentColorIndex = (currentColorIndex + 1) % colorCount
        colorChangedAt = timestamp
        lastPartyBar = partyCycle
    }

    private func colorTransitionProgress(at timestamp: TimeInterval) -> Float {
        guard let colorChangedAt else { return 1 }
        let duration: TimeInterval
        switch style {
        case .ambient:
            duration = 3
        case .adaptive:
            duration = Double(mix(2.8, 0.65, amount: motionAmount))
        case .party:
            duration = 0.12
        case .club:
            duration = 0.38
        case .volume:
            duration = 0
        }
        guard duration > 0 else { return 1 }
        let adjustedDuration = duration * Double(colorFadeScale())
        return Float(min(1, max(0, (timestamp - colorChangedAt) / adjustedDuration)))
    }

    private func partyColorCycle(for bar: Int) -> Int {
        let pace = min(1, max(0, colorPace))
        let barsPerColor: Int
        if pace < 0.2 {
            barsPerColor = 4
        } else if pace < 0.5 {
            barsPerColor = 2
        } else {
            barsPerColor = 1
        }
        return bar / barsPerColor
    }

    private func colorDwellScale() -> Float {
        let pace = min(1, max(0, colorPace))
        if pace < 0.5 {
            return mix(2, 1, amount: pace * 2)
        }
        return mix(1, 0.35, amount: (pace - 0.5) * 2)
    }

    private func colorFadeScale() -> Float {
        let pace = min(1, max(0, colorPace))
        if pace < 0.5 {
            return mix(1.6, 1, amount: pace * 2)
        }
        return mix(1, 0.4, amount: (pace - 0.5) * 2)
    }

    private func interpolate(_ from: PartyRGB, _ to: PartyRGB, progress: Float) -> PartyRGB {
        PartyRGB(
            red: Int(mix(Float(from.red), Float(to.red), amount: progress).rounded()),
            green: Int(mix(Float(from.green), Float(to.green), amount: progress).rounded()),
            blue: Int(mix(Float(from.blue), Float(to.blue), amount: progress).rounded())
        )
    }

    private func mix(_ from: Float, _ to: Float, amount: Float) -> Float {
        from + (to - from) * min(1, max(0, amount))
    }

    private func registerBeatCandidate(at timestamp: TimeInterval, strength: Float) {
        if let acceptedBeatTime {
            let elapsed = timestamp - acceptedBeatTime
            guard elapsed >= 0.21 else { return }

            if let beatPeriod, elapsed < beatPeriod * 0.62, strength < 0.82 {
                return
            }

            let normalizedInterval = foldIntoTempoRange(elapsed)
            if (0.28...0.75).contains(normalizedInterval) {
                beatIntervals.append(normalizedInterval)
                if beatIntervals.count > 12 {
                    beatIntervals.removeFirst(beatIntervals.count - 12)
                }
                updateTempoEstimate()
            }
        }

        acceptedBeatTime = timestamp
        beatOrdinal += 1
        pendingBeat = true
    }

    private func foldIntoTempoRange(_ interval: TimeInterval) -> TimeInterval {
        var folded = interval
        while folded < 0.28 {
            folded *= 2
        }
        while folded > 0.75 {
            folded /= 2
        }
        return folded
    }

    private func updateTempoEstimate() {
        guard !beatIntervals.isEmpty else { return }
        let sorted = beatIntervals.sorted()
        let median = sorted[sorted.count / 2]
        if let current = beatPeriod {
            beatPeriod = current * 0.72 + median * 0.28
        } else {
            beatPeriod = median
        }

        let absoluteDeviations = beatIntervals.map { abs($0 - median) }.sorted()
        let medianDeviation = absoluteDeviations[absoluteDeviations.count / 2]
        let sampleConfidence = min(1, Float(beatIntervals.count) / 6)
        let stability = max(0, 1 - Float(medianDeviation / 0.11))
        beatConfidence = sampleConfidence * stability
    }

    private func effectiveBeatTiming(at timestamp: TimeInterval) -> (ordinal: Int, pulse: Float) {
        guard let acceptedBeatTime else {
            return (beatOrdinal, 0)
        }
        guard let beatPeriod, beatConfidence >= 0.32 else {
            let elapsed = max(0, timestamp - acceptedBeatTime)
            return (beatOrdinal, Float(exp(-elapsed / 0.14)))
        }

        let elapsed = max(0, timestamp - acceptedBeatTime)
        let predictedSteps = max(0, Int(floor((elapsed + beatPeriod * 0.08) / beatPeriod)))
        let beatTime = acceptedBeatTime + Double(predictedSteps) * beatPeriod
        let phase = max(0, timestamp - beatTime)
        let pulse = Float(exp(-phase / max(0.08, beatPeriod * 0.24)))
        return (beatOrdinal + predictedSteps, pulse)
    }

    private func updateSection(at timestamp: TimeInterval, lowOnset: Float) {
        if timestamp < dropUntil {
            section = .drop
            return
        }

        if adaptiveLevel < 0.16 {
            if quietSince == nil {
                quietSince = timestamp
            }
            if timestamp - (quietSince ?? timestamp) > 1.1 {
                section = .breakdown
            }
            return
        }

        if section == .breakdown, adaptiveLevel > 0.58, lowOnset > 0.35 {
            dropUntil = timestamp + 1.8
            section = .drop
            quietSince = nil
            return
        }

        quietSince = nil
        if shortEnergy > longEnergy + 0.14, adaptiveLevel > 0.35 {
            section = .build
        } else if beatConfidence > 0.18 {
            section = .groove
        } else {
            section = .listening
        }
    }
}
