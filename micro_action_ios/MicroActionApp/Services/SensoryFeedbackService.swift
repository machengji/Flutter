import Foundation
import UIKit
import AudioToolbox
import CoreHaptics
import AVFoundation

/// 按住蓄力震动性格（保留 rawValue 持久化向后兼容，展示名改用 displayName）
enum HapticProfile: String, CaseIterable, Identifiable {
    case mechanicalRatchet = "机械发条"
    case warmHeartbeat = "心跳脉动"
    case crystalPulse = "水晶星芒"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mechanicalRatchet: return "机械发条"
        case .warmHeartbeat: return "心跳脉动"
        case .crystalPulse: return "清露轻跃"
        }
    }

    var subtitle: String {
        switch self {
        case .mechanicalRatchet: return "发条咬合到临界共振，爽脆有力"
        case .warmHeartbeat: return "双拍心跳律动渐强，柔和治愈"
        case .crystalPulse: return "高锐度清露轻跃反馈，轻盈灵动"
        }
    }
}

/// 原生触觉反馈 + CoreHaptics 0ms 连续聚能长震动 + AVAudioEngine 3 套独立 PCM 和弦同频引擎
final class SensoryFeedbackService {
    static let shared = SensoryFeedbackService()

    static let standardResonanceDuration: TimeInterval = 0.72
    private static let profileKey = "micro_action_haptic_profile"
    private static let soundEnabledKey = "micro_action_charge_sound_enabled"

    private let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let selectionGen = UISelectionFeedbackGenerator()

    private var hapticEngine: CHHapticEngine?
    private var engineRunning: Bool = false
    private var prebuiltChargePattern: CHHapticPattern?
    private var chargePlayer: CHHapticPatternPlayer?
    private var pullTensionPlayer: CHHapticAdvancedPatternPlayer?

    // 内存合成音画同频引擎（遵守系统静音键 .ambient，3 套独立 PCM 庆祝和弦）
    private var audioEngine: AVAudioEngine?
    private var chargeAudioPlayer: AVAudioPlayerNode?
    private var burstAudioPlayer: AVAudioPlayerNode?
    private var prebuiltChargeAudioBuffer: AVAudioPCMBuffer?
    private var prebuiltBurstBuffers: [CelebrationSoundPack: AVAudioPCMBuffer] = [:]

    var currentProfile: HapticProfile {
        get {
            let raw = UserDefaults.standard.string(forKey: Self.profileKey) ?? ""
            return HapticProfile(rawValue: raw) ?? .mechanicalRatchet
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: Self.profileKey)
            rebuildChargeAssets()
        }
    }

    var chargeSoundEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: Self.soundEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: Self.soundEnabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.soundEnabledKey)
        }
    }

    private var isReduceMotionEnabled: Bool {
        UIAccessibility.isReduceMotionEnabled
    }

    private init() {
        #if DEBUG
        if UISnapshotLaunchConfig.shouldDisableAudioAndHaptics {
            return
        }
        #endif
        setupHapticEngine()
        setupAudioEngineAsync()
    }

    private func setupHapticEngine() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = false
            engine.stoppedHandler = { [weak self] _ in
                self?.engineRunning = false
                self?.chargePlayer = nil
            }
            engine.resetHandler = { [weak self] in
                self?.engineRunning = false
                self?.chargePlayer = nil
                self?.warmUpHapticEngine()
            }
            self.hapticEngine = engine
            self.prebuiltChargePattern = try buildChargePattern(duration: Self.standardResonanceDuration, profile: currentProfile)
            warmUpHapticEngine()
        } catch {
            self.hapticEngine = nil
        }
    }

    private func setupAudioEngineAsync() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])

            let engine = AVAudioEngine()
            let chargeNode = AVAudioPlayerNode()
            let burstNode = AVAudioPlayerNode()
            guard let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1) else { return }

            engine.attach(chargeNode)
            engine.attach(burstNode)
            engine.connect(chargeNode, to: engine.mainMixerNode, format: format)
            engine.connect(burstNode, to: engine.mainMixerNode, format: format)
            engine.mainMixerNode.outputVolume = 0.85

            let chargeBuf = self.synthesizeChargeAudioBuffer(format: format, duration: Self.standardResonanceDuration, profile: self.currentProfile)
            var burstMap: [CelebrationSoundPack: AVAudioPCMBuffer] = [:]
            for pack in CelebrationSoundPack.allCases {
                if let buf = self.synthesizeBurstChordBuffer(format: format, pack: pack) {
                    burstMap[pack] = buf
                }
            }

            DispatchQueue.main.async {
                self.audioEngine = engine
                self.chargeAudioPlayer = chargeNode
                self.burstAudioPlayer = burstNode
                self.prebuiltChargeAudioBuffer = chargeBuf
                self.prebuiltBurstBuffers = burstMap
            }
        }
    }

    private func rebuildChargeAssets() {
        let profile = currentProfile
        prebuiltChargePattern = try? buildChargePattern(duration: Self.standardResonanceDuration, profile: profile)
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self, let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1) else { return }
            let buf = self.synthesizeChargeAudioBuffer(format: format, duration: Self.standardResonanceDuration, profile: profile)
            DispatchQueue.main.async {
                self.prebuiltChargeAudioBuffer = buf
            }
        }
    }

    func warmUpHapticEngine() {
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
            if hapticEngine == nil {
                setupHapticEngine()
                return
            }
            if let engine = hapticEngine, !engineRunning {
                engine.start { [weak self] error in
                    if error == nil {
                        self?.engineRunning = true
                    }
                }
            }
        }
        heavyImpact.prepare()
        lightImpact.prepare()
        softImpact.prepare()
    }

    // MARK: - 触觉波形构建（3 套震动性格，统一 0.72s 基准）

    private func buildChargePattern(duration: TimeInterval, profile: HapticProfile) throws -> CHHapticPattern {
        let scale = max(0.3, duration / Self.standardResonanceDuration)
        switch profile {
        case .mechanicalRatchet:
            return try buildRatchetPattern(duration: duration, scale: scale)
        case .warmHeartbeat:
            return try buildHeartbeatPattern(duration: duration, scale: scale)
        case .crystalPulse:
            return try buildCrystalPattern(duration: duration, scale: scale)
        }
    }

    private func buildRatchetPattern(duration: TimeInterval, scale: Double) throws -> CHHapticPattern {
        var events: [CHHapticEvent] = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.78),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.80)
                ],
                relativeTime: 0
            )
        ]

        let times: [TimeInterval] = [
            0.065, 0.134, 0.199,
            0.256, 0.308, 0.354, 0.394, 0.430, 0.463, 0.494,
            0.522, 0.547, 0.570, 0.592, 0.612, 0.631, 0.650, 0.668, 0.685, 0.702
        ]
        for (idx, t) in times.enumerated() {
            let p = Float(idx) / Float(max(1, times.count - 1))
            events.append(
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: min(1.0, 0.48 + 0.52 * pow(p, 0.95))),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: min(1.0, 0.42 + 0.54 * pow(p, 1.1)))
                    ],
                    relativeTime: t * scale
                )
            )
        }

        events.append(
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                ],
                relativeTime: 0.015,
                duration: max(0.08, duration - 0.015)
            )
        )

        let intensityCurve = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                .init(relativeTime: 0.0, value: 0.28),
                .init(relativeTime: duration * 0.35, value: 0.46),
                .init(relativeTime: duration * 0.72, value: 0.72),
                .init(relativeTime: duration * 0.95, value: 0.94),
                .init(relativeTime: duration, value: 0.96)
            ],
            relativeTime: 0
        )
        let sharpnessCurve = CHHapticParameterCurve(
            parameterID: .hapticSharpnessControl,
            controlPoints: [
                .init(relativeTime: 0.0, value: 0.18),
                .init(relativeTime: duration * 0.45, value: 0.34),
                .init(relativeTime: duration * 0.80, value: 0.58),
                .init(relativeTime: duration, value: 0.76)
            ],
            relativeTime: 0
        )
        return try CHHapticPattern(events: events, parameterCurves: [intensityCurve, sharpnessCurve])
    }

    private func buildHeartbeatPattern(duration: TimeInterval, scale: Double) throws -> CHHapticPattern {
        let beats: [(TimeInterval, Float, Float)] = [
            (0.00, 0.62, 0.24), (0.105, 0.46, 0.18),
            (0.24, 0.74, 0.26), (0.335, 0.58, 0.22),
            (0.45, 0.86, 0.32), (0.525, 0.72, 0.28),
            (0.60, 0.94, 0.40), (0.665, 0.98, 0.48)
        ]
        var events: [CHHapticEvent] = beats.map { (t, intensity, sharp) in
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharp)
                ],
                relativeTime: t * scale
            )
        }
        events.append(
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.22)
                ],
                relativeTime: 0.02,
                duration: max(0.08, duration - 0.02)
            )
        )
        let intensityCurve = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                .init(relativeTime: 0.0, value: 0.22),
                .init(relativeTime: duration * 0.50, value: 0.52),
                .init(relativeTime: duration, value: 0.88)
            ],
            relativeTime: 0
        )
        return try CHHapticPattern(events: events, parameterCurves: [intensityCurve])
    }

    private func buildCrystalPattern(duration: TimeInterval, scale: Double) throws -> CHHapticPattern {
        let times: [TimeInterval] = [
            0.00, 0.072, 0.139, 0.201, 0.258, 0.310, 0.359, 0.404,
            0.446, 0.486, 0.523, 0.558, 0.592, 0.624, 0.654, 0.684
        ]
        var events: [CHHapticEvent] = []
        for (idx, t) in times.enumerated() {
            let p = Float(idx) / Float(max(1, times.count - 1))
            events.append(
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: min(1.0, 0.44 + 0.54 * p)),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: min(1.0, 0.82 + 0.18 * p))
                    ],
                    relativeTime: t * scale
                )
            )
        }
        events.append(
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.38),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.65)
                ],
                relativeTime: 0.05,
                duration: max(0.08, duration - 0.05)
            )
        )
        return try CHHapticPattern(events: events, parameterCurves: [])
    }

    // MARK: - 内存微音效合成（3 套独立 PCM 和弦包）

    private func synthesizeChargeAudioBuffer(format: AVAudioFormat, duration: TimeInterval, profile: HapticProfile) -> AVAudioPCMBuffer? {
        let sr = format.sampleRate
        let frameCount = AVAudioFrameCount(sr * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let ch = buffer.floatChannelData?[0] else { return nil }

        let noteTimes: [Double]
        switch profile {
        case .mechanicalRatchet:
            noteTimes = [0.00, 0.065, 0.134, 0.199, 0.256, 0.308, 0.354, 0.394, 0.430, 0.463, 0.494, 0.522, 0.547, 0.570, 0.592, 0.612, 0.631, 0.650, 0.668, 0.685]
        case .warmHeartbeat:
            noteTimes = [0.00, 0.105, 0.24, 0.335, 0.45, 0.525, 0.60, 0.665]
        case .crystalPulse:
            noteTimes = [0.00, 0.072, 0.139, 0.201, 0.258, 0.310, 0.359, 0.404, 0.446, 0.486, 0.523, 0.558, 0.592, 0.624, 0.654, 0.684]
        }

        let baseFreq: Double = (profile == .warmHeartbeat) ? 330.0 : 523.25
        let topFreq: Double = (profile == .warmHeartbeat) ? 659.25 : 1046.50

        for i in 0..<Int(frameCount) { ch[i] = 0 }

        for (idx, startT) in noteTimes.enumerated() {
            let p = Double(idx) / Double(max(1, noteTimes.count - 1))
            let freq = baseFreq + (topFreq - baseFreq) * pow(p, 1.05)
            let amp = Float(0.05 + 0.08 * p)
            let startSample = Int(startT * sr)
            let grainLen = Int(0.048 * sr)
            for j in 0..<grainLen {
                let sIdx = startSample + j
                if sIdx >= Int(frameCount) { break }
                let lt = Double(j) / sr
                let env = Float(exp(-lt * 55.0) * min(1.0, lt / 0.002))
                let wave = Float(sin(2.0 * .pi * freq * lt) + 0.32 * sin(2.0 * .pi * freq * 2.0 * lt))
                ch[sIdx] += wave * env * amp
            }
        }
        return buffer
    }

    private func synthesizeBurstChordBuffer(format: AVAudioFormat, pack: CelebrationSoundPack) -> AVAudioPCMBuffer? {
        let sr = format.sampleRate
        let duration: Double
        let freqs: [Double]
        let stagger: Double
        let decay: Double
        let harmonicMix: Double

        switch pack {
        case .crystalBell:
            // 清脆风铃：高音泛音 C6 - E6 - G6 - B6 晶莹错峰拨响
            duration = 0.58
            freqs = [1046.50, 1318.51, 1567.98, 1975.53]
            stagger = 0.026
            decay = 6.2
            harmonicMix = 0.34
        case .warmMarimba:
            // 柔和木琴：温润中频 F4 - A4 - C5 - F5 柔和低泛音敲击
            duration = 0.54
            freqs = [349.23, 440.00, 523.25, 698.46]
            stagger = 0.036
            decay = 8.4
            harmonicMix = 0.10
        case .royalChord:
            // 典雅和弦：饱满温暖大九和弦 C5 - G5 - B5 - D6 舒缓铺开
            duration = 0.68
            freqs = [523.25, 783.99, 987.77, 1174.66]
            stagger = 0.042
            decay = 4.6
            harmonicMix = 0.22
        }

        let frameCount = AVAudioFrameCount(sr * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let ch = buffer.floatChannelData?[0] else { return nil }

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sr
            var val: Double = 0
            for (k, f) in freqs.enumerated() {
                let offset = Double(k) * stagger
                if t >= offset {
                    let lt = t - offset
                    let env = exp(-lt * decay) * min(1.0, lt / 0.005)
                    let fundamental = sin(2.0 * .pi * f * lt)
                    let overtone = sin(2.0 * .pi * f * 2.0 * lt) * harmonicMix
                    val += (fundamental + overtone) * env * 0.13
                }
            }
            ch[i] = Float(max(-0.95, min(0.95, val)))
        }
        return buffer
    }

    private func playChargeAudioIfEnabled() {
        guard chargeSoundEnabled,
              let engine = audioEngine,
              let player = chargeAudioPlayer,
              let buf = prebuiltChargeAudioBuffer else { return }
        if !engine.isRunning {
            try? engine.start()
        }
        player.stop()
        player.scheduleBuffer(buf, at: nil, options: [])
        player.play()
    }

    private func stopChargeAudio() {
        chargeAudioPlayer?.stop()
    }

    // MARK: - 公开触觉 API

    func selection() {
        selectionGen.selectionChanged()
        selectionGen.prepare()
    }

    func lightTap() {
        lightImpact.impactOccurred()
        lightImpact.prepare()
    }

    /// 日常勾选完成微步时的干脆单次磁扣轻震
    func microStepComplete() {
        if isReduceMotionEnabled {
            lightImpact.impactOccurred(intensity: 0.45)
            lightImpact.prepare()
            return
        }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = hapticEngine,
           engineRunning {
            do {
                let click = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.72),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.86)
                    ],
                    relativeTime: 0.0
                )
                let pattern = try CHHapticPattern(events: [click], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {}
        }
        mediumImpact.impactOccurred(intensity: 0.72)
        mediumImpact.prepare()
    }

    /// 0ms 瞬发：同时启动预编译 CoreHaptics 波形与同频攀升微音效（统一 0.72s，Reduce Motion 下温和降级）
    func startContinuousChargeHaptic(duration: TimeInterval = SensoryFeedbackService.standardResonanceDuration) {
        if isReduceMotionEnabled {
            lightImpact.impactOccurred(intensity: 0.48)
            lightImpact.prepare()
            return
        }

        playChargeAudioIfEnabled()

        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = hapticEngine else {
            mediumImpact.impactOccurred(intensity: 0.78)
            return
        }

        if !engineRunning {
            mediumImpact.impactOccurred(intensity: 0.72)
            engine.start { [weak self] error in
                guard let self, error == nil else { return }
                self.engineRunning = true
                self.playPrebuiltChargePattern(on: engine, duration: duration)
            }
            return
        }

        playPrebuiltChargePattern(on: engine, duration: duration)
    }

    private func playPrebuiltChargePattern(on engine: CHHapticEngine, duration: TimeInterval) {
        do {
            try chargePlayer?.stop(atTime: CHHapticTimeImmediate)
            let pattern = try (abs(duration - Self.standardResonanceDuration) < 0.01 ? prebuiltChargePattern : nil)
                ?? buildChargePattern(duration: duration, profile: currentProfile)
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            self.chargePlayer = player
        } catch {
            mediumImpact.impactOccurred(intensity: 0.78)
        }
    }

    /// 设置页切换触觉性格时的即时试震体验（透传当前选中的 soundPack）
    func previewProfile(_ profile: HapticProfile, soundPack: CelebrationSoundPack = .crystalBell) {
        currentProfile = profile
        startContinuousChargeHaptic(duration: Self.standardResonanceDuration)
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.standardResonanceDuration) { [weak self] in
            self?.celebrateGrand(soundEnabled: self?.chargeSoundEnabled ?? true, soundPack: soundPack)
        }
    }

    func stopContinuousChargeHaptic() {
        try? chargePlayer?.stop(atTime: CHHapticTimeImmediate)
        chargePlayer = nil
        stopChargeAudio()
    }

    func cancelChargeHaptic() {
        stopContinuousChargeHaptic()
        lightImpact.impactOccurred(intensity: 0.36)
        lightImpact.prepare()
    }

    func chargeTick(progress: Double) {}

    /// 蓄满完成瞬间：清脆“咔哒”破壳解锁 + 沉厚物理共鸣 + 对应 soundPack 预合成和弦
    func celebrateGrand(soundEnabled: Bool, soundPack: CelebrationSoundPack) {
        stopContinuousChargeHaptic()
        if isReduceMotionEnabled {
            mediumImpact.impactOccurred(intensity: 0.62)
            mediumImpact.prepare()
        } else if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
                  let engine = hapticEngine,
                  engineRunning {
            do {
                let snapClick = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                    ],
                    relativeTime: 0.0
                )
                let deepBoom = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.96),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.22)
                    ],
                    relativeTime: 0.055
                )
                let afterglow = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.54),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.48)
                    ],
                    relativeTime: 0.135
                )
                let warmTail = CHHapticEvent(
                    eventType: .hapticContinuous,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.32),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.16)
                    ],
                    relativeTime: 0.055,
                    duration: 0.10
                )
                let pattern = try CHHapticPattern(events: [snapClick, deepBoom, afterglow, warmTail], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
            } catch {
                heavyImpact.impactOccurred(intensity: 1.0)
                heavyImpact.prepare()
            }
        } else {
            heavyImpact.impactOccurred(intensity: 1.0)
            heavyImpact.prepare()
        }

        playCelebrationSoundIfEnabled(soundEnabled: soundEnabled, soundPack: soundPack)
    }

    private func playCelebrationSoundIfEnabled(soundEnabled: Bool, soundPack: CelebrationSoundPack) {
        guard soundEnabled else { return }
        if !playBurstChord(pack: soundPack) {
            switch soundPack {
            case .crystalBell: AudioServicesPlaySystemSound(1057)
            case .warmMarimba: AudioServicesPlaySystemSound(1104)
            case .royalChord: AudioServicesPlaySystemSound(1025)
            }
        }
    }

    @discardableResult
    private func playBurstChord(pack: CelebrationSoundPack, volume: Float = 1.0) -> Bool {
        guard let engine = audioEngine,
              let burstNode = burstAudioPlayer,
              let buf = prebuiltBurstBuffers[pack] ?? prebuiltBurstBuffers[.crystalBell] else {
            return false
        }
        if !engine.isRunning {
            try? engine.start()
        }
        burstNode.stop()
        burstNode.volume = max(0.0, min(1.0, volume))
        burstNode.scheduleBuffer(buf, at: nil, options: [])
        burstNode.play()
        return true
    }

    /// 情绪天气关怀触发时的柔和双拍低强度心跳震动（无 CoreHaptics 时柔和 UIImpactFeedbackGenerator(.soft)）
    func playGentleHeartbeatPulse() {
        #if DEBUG
        if UISnapshotLaunchConfig.shouldDisableAudioAndHaptics {
            return
        }
        #endif
        if isReduceMotionEnabled {
            softImpact.impactOccurred(intensity: 0.32)
            softImpact.prepare()
            return
        }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = hapticEngine {
            if !engineRunning {
                do {
                    try engine.start()
                    engineRunning = true
                } catch {
                    engineRunning = false
                }
            }
            if engineRunning {
                do {
                    let firstBeat = CHHapticEvent(
                        eventType: .hapticTransient,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.34),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.20)
                        ],
                        relativeTime: 0.0
                    )
                    let secondBeat = CHHapticEvent(
                        eventType: .hapticTransient,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.26),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.16)
                        ],
                        relativeTime: 0.18
                    )
                    let pattern = try CHHapticPattern(events: [firstBeat, secondBeat], parameters: [])
                    let player = try engine.makePlayer(with: pattern)
                    try player.start(atTime: CHHapticTimeImmediate)
                    return
                } catch {}
            }
        }
        softImpact.impactOccurred(intensity: 0.42)
        softImpact.prepare()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            self?.softImpact.impactOccurred(intensity: 0.28)
            self?.softImpact.prepare()
        }
    }

    /// 低刺激柔波庆祝：柔和轻震 + 优先播放轻柔 warmMarimba 低音量提示，绝不触发 celebrateGrand 强破壳震动
    func celebrateGentle(soundEnabled: Bool, soundPack: CelebrationSoundPack) {
        stopContinuousChargeHaptic()
        #if DEBUG
        if UISnapshotLaunchConfig.shouldDisableAudioAndHaptics {
            return
        }
        #endif
        if isReduceMotionEnabled {
            softImpact.impactOccurred(intensity: 0.36)
            softImpact.prepare()
        } else if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
                  let engine = hapticEngine {
            if !engineRunning {
                do {
                    try engine.start()
                    engineRunning = true
                } catch {
                    engineRunning = false
                }
            }
            if engineRunning {
                do {
                    let gentleWave = CHHapticEvent(
                        eventType: .hapticContinuous,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.18)
                        ],
                        relativeTime: 0.0,
                        duration: 0.28
                    )
                    let intensityCurve = CHHapticParameterCurve(
                        parameterID: .hapticIntensityControl,
                        controlPoints: [
                            .init(relativeTime: 0.0, value: 0.16),
                            .init(relativeTime: 0.12, value: 0.34),
                            .init(relativeTime: 0.28, value: 0.10)
                        ],
                        relativeTime: 0
                    )
                    let pattern = try CHHapticPattern(events: [gentleWave], parameterCurves: [intensityCurve])
                    let player = try engine.makePlayer(with: pattern)
                    try player.start(atTime: CHHapticTimeImmediate)
                } catch {
                    softImpact.impactOccurred(intensity: 0.42)
                    softImpact.prepare()
                }
            } else {
                softImpact.impactOccurred(intensity: 0.42)
                softImpact.prepare()
            }
        } else {
            softImpact.impactOccurred(intensity: 0.42)
            softImpact.prepare()
        }

        if soundEnabled {
            if !playBurstChord(pack: .warmMarimba, volume: 0.35) {
                _ = playBurstChord(pack: soundPack, volume: 0.35)
            }
        }
    }

    // MARK: - 精密机械与自然共鸣微交互触觉

    func mechanicalDialTick() {
        if isReduceMotionEnabled {
            selectionGen.selectionChanged()
            selectionGen.prepare()
            return
        }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = hapticEngine,
           engineRunning {
            do {
                let tick = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.42),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.90)
                    ],
                    relativeTime: 0.0
                )
                let pattern = try CHHapticPattern(events: [tick], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {}
        }
        selectionGen.selectionChanged()
        selectionGen.prepare()
    }

    func glassSwitchSnap() {
        if isReduceMotionEnabled {
            lightImpact.impactOccurred(intensity: 0.35)
            lightImpact.prepare()
            return
        }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = hapticEngine,
           engineRunning {
            do {
                let snap = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.58),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.74)
                    ],
                    relativeTime: 0.0
                )
                let pattern = try CHHapticPattern(events: [snap], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {}
        }
        lightImpact.impactOccurred(intensity: 0.55)
        lightImpact.prepare()
    }

    func treeTapResonance() {
        if isReduceMotionEnabled {
            lightImpact.impactOccurred(intensity: 0.45)
            lightImpact.prepare()
            return
        }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = hapticEngine,
           engineRunning {
            do {
                let knock = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.60),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.36)
                    ],
                    relativeTime: 0.0
                )
                let pattern = try CHHapticPattern(events: [knock], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {}
        }
        mediumImpact.impactOccurred(intensity: 0.65)
        mediumImpact.prepare()
    }

    // MARK: - 滑印与落印触觉

    func updatePullStampTension(progress: Double) {
        guard !isReduceMotionEnabled else { return }
        let clamped = max(0.0, min(1.0, progress))
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = hapticEngine else {
            return
        }

        if !engineRunning {
            try? engine.start()
            engineRunning = true
        }

        if pullTensionPlayer == nil {
            do {
                let continuous = CHHapticEvent(
                    eventType: .hapticContinuous,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.35),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.30)
                    ],
                    relativeTime: 0.0,
                    duration: 15.0
                )
                let pattern = try CHHapticPattern(events: [continuous], parameters: [])
                let player = try engine.makeAdvancedPlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                pullTensionPlayer = player
            } catch {
                pullTensionPlayer = nil
            }
        }

        if let player = pullTensionPlayer {
            let intensityDyn = CHHapticDynamicParameter(
                parameterID: .hapticIntensityControl,
                value: Float(0.16 + 0.78 * clamped),
                relativeTime: 0
            )
            let sharpnessDyn = CHHapticDynamicParameter(
                parameterID: .hapticSharpnessControl,
                value: Float(0.22 + 0.68 * clamped),
                relativeTime: 0
            )
            try? player.sendParameters([intensityDyn, sharpnessDyn], atTime: CHHapticTimeImmediate)
        }
    }

    func stopPullStampTension() {
        try? pullTensionPlayer?.stop(atTime: CHHapticTimeImmediate)
        pullTensionPlayer = nil
    }

    func stampLockTick() {
        mechanicalDialTick()
    }

    func playSlideStampDetent(step: Int, totalSteps: Int) {
        guard !isReduceMotionEnabled else { return }
        let ratio = Float(max(0, min(step, totalSteps))) / Float(max(1, totalSteps))
        let intensity = 0.26 + 0.38 * ratio
        let sharpness = 0.56 + 0.38 * ratio

        if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = hapticEngine {
            if !engineRunning {
                try? engine.start()
                engineRunning = true
            }
            do {
                let tick = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
                    ],
                    relativeTime: 0.0
                )
                let pattern = try CHHapticPattern(events: [tick], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {}
        }
        lightImpact.impactOccurred(intensity: CGFloat(intensity))
        lightImpact.prepare()
    }

    /// 到达终点自动落印瞬间：厚重落印触觉 + 仅播放单次对应 soundPack 庆祝和弦（彻底消除双音叠响）
    func stampImpactConfirm(soundEnabled: Bool, soundPack: CelebrationSoundPack) {
        stopPullStampTension()
        if isReduceMotionEnabled {
            mediumImpact.impactOccurred(intensity: 0.62)
            mediumImpact.prepare()
        } else if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
                  let engine = hapticEngine {
            if !engineRunning {
                try? engine.start()
                engineRunning = true
            }
            do {
                let heavyStamp = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.36)
                    ],
                    relativeTime: 0.0
                )
                let crispSnap = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.62),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.94)
                    ],
                    relativeTime: 0.026
                )
                let pattern = try CHHapticPattern(events: [heavyStamp, crispSnap], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
            } catch {
                heavyImpact.impactOccurred(intensity: 1.0)
            }
        } else {
            heavyImpact.impactOccurred(intensity: 1.0)
            heavyImpact.prepare()
        }

        playCelebrationSoundIfEnabled(soundEnabled: soundEnabled, soundPack: soundPack)
    }

    func playSplashDewDrop() {
        guard !isReduceMotionEnabled else { return }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = hapticEngine {
            if !engineRunning {
                try? engine.start()
                engineRunning = true
            }
            do {
                let drop = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.44),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.96)
                    ],
                    relativeTime: 0.0
                )
                let pattern = try CHHapticPattern(events: [drop], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {}
        }
        lightImpact.impactOccurred(intensity: 0.42)
        lightImpact.prepare()
    }

    func playSplashSproutBloom() {
        guard !isReduceMotionEnabled else { return }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = hapticEngine {
            if !engineRunning {
                try? engine.start()
                engineRunning = true
            }
            do {
                let bloom = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.68),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.42)
                    ],
                    relativeTime: 0.0
                )
                let pattern = try CHHapticPattern(events: [bloom], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {}
        }
        mediumImpact.impactOccurred(intensity: 0.65)
        mediumImpact.prepare()
    }
}
