import SwiftUI

/// 首页顶部「小圆雀开心迎门条」
/// - 左侧真逐帧小圆雀点击可挥翅弹跳 + 局部花瓣微粒子撒花 + 轮换微甜迎门语 / 昨日真实高光回放（绝不伪造）
/// - 右侧暖金「夸夸自己」小章（一键放烟花）与轻「倾诉」入口，不抢占清单主视野
struct BirdCompanionWhisperBar: View {
    @EnvironmentObject private var appState: AppState
    var onOpenVenting: () -> Void
    var onCelebrateSelf: () -> Void = {}

    @State private var lineIndex: Int = 0
    @State private var burstCount: Int = 0
    @State private var wingBounce: Bool = false
    @State private var showMoodQuickStrip: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct GreetingLine {
        let tag: String?
        let text: String
        let isAi: Bool
    }

    private var activeRadar: BirdMoodRadarSnapshot {
        appState.birdMoodRadar ?? appState.buildLocalBirdRadarSnapshot()
    }

    private var manualEmotion: SmartEmotionCheckIn? {
        appState.activeManualSmartCheckIn
    }

    private var isRestMoodWindow: Bool {
        if manualEmotion == .sad || manualEmotion == .tired {
            return true
        }
        if manualEmotion == nil {
            return appState.dailyEnergyLevel == .low
                || activeRadar.pose == .tea
                || activeRadar.pose == .nap
                || activeRadar.pose == .breathe
        }
        return false
    }

    private var yesterdayHighlight: ShineRecord? {
        appState.yesterdayRealHighlightRecord()
    }

    private var joyGreetingLines: [GreetingLine] {
        var lines: [GreetingLine] = []

        // 首条优先展示当前手动情绪天气或雷达陪伴语（解决以往固定语料压过雷达的死代码问题）
        if let manual = manualEmotion {
            lines.append(GreetingLine(tag: manual.weatherLabel, text: manual.validationWeightLine, isAi: false))
            if isRestMoodWindow {
                lines.append(GreetingLine(tag: manual.weatherLabel, text: manual.weatherFlowLine, isAi: false))
            }
            if activeRadar.source == .aiPerception {
                lines.append(GreetingLine(tag: activeRadar.statusLabel, text: activeRadar.whisper, isAi: true))
            }
        } else {
            lines.append(GreetingLine(
                tag: activeRadar.statusLabel,
                text: activeRadar.whisper,
                isAi: activeRadar.source == .aiPerception
            ))
        }

        if let rec = yesterdayHighlight {
            lines.append(GreetingLine(tag: "昨天完成", text: "昨天做成了「\(rec.title)」", isAi: false))
        }
        if appState.todayShineSteps > 0 {
            lines.append(GreetingLine(tag: "今天已完成", text: "今天已完成 \(appState.todayShineSteps) 步", isAi: false))
        }

        if isRestMoodWindow {
            lines.append(GreetingLine(tag: nil, text: "慢一点也没关系，先照顾好自己", isAi: false))
        } else {
            lines.append(GreetingLine(tag: nil, text: "今天按自己节奏来就好", isAi: false))
            if manualEmotion == nil || manualEmotion == .calm {
                lines.append(GreetingLine(tag: nil, text: "开心时也可以随时夸夸自己", isAi: false))
            }
            lines.append(GreetingLine(tag: nil, text: "能照顾好自己就很棒", isAi: false))
        }

        return lines
    }

    private var currentLine: GreetingLine {
        let lines = joyGreetingLines
        guard !lines.isEmpty else {
            return GreetingLine(
                tag: activeRadar.statusLabel,
                text: activeRadar.whisper,
                isAi: activeRadar.source == .aiPerception
            )
        }
        return lines[lineIndex % lines.count]
    }

    private var birdPerf: CanopyBirdPerformance {
        if manualEmotion == .sad { return .teaSip }
        if manualEmotion == .tired { return .leafNap }
        if wingBounce { return .welcomeWave }
        if activeRadar.pose == .tea || activeRadar.pose == .nap || activeRadar.pose == .breathe {
            return CanopyBirdPerformance.fromIllustrationAsset(activeRadar.pose.assetName) ?? .teaSip
        }
        if appState.todayShineSteps > 0 { return .cheerClap }
        return CanopyBirdPerformance.fromIllustrationAsset(activeRadar.pose.assetName) ?? .welcomeWave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                // 左侧互动区：点小圆雀挥翅撒花并轮换陪伴语 / 昨天完成
                Button {
                    triggerBirdJoyWave()
                } label: {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(BotanicalTheme.primarySoft.opacity(0.92))
                                .frame(width: 34, height: 34)

                            LivingCanopyBirdView(
                                performance: birdPerf,
                                size: 32,
                                isStaticExport: false,
                                enableTickleEgg: false,
                                showGroundShadow: false
                            )
                            .scaleEffect(wingBounce ? 1.12 : 1.0)
                            .rotationEffect(.degrees(wingBounce ? -7 : 0))

                            if burstCount > 0 && !reduceMotion {
                                JoyWelcomeSparkleBurst(trigger: burstCount)
                                    .allowsHitTesting(false)
                            }
                        }
                        .frame(width: 36, height: 36)

                        VStack(alignment: .leading, spacing: 1.5) {
                            if currentLine.tag != nil || currentLine.isAi {
                                HStack(spacing: 5) {
                                    if let tag = currentLine.tag {
                                        Text(tag)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(
                                                tag == "昨天完成"
                                                    ? BotanicalTheme.warmInk
                                                    : BotanicalTheme.primaryDark
                                            )
                                            .lineLimit(1)
                                    }
                                    if currentLine.isAi {
                                        Text("AI")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundColor(BotanicalTheme.warmInk)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(BotanicalTheme.signalSoft)
                                            .clipShape(Capsule())
                                    }
                                }
                            }

                            Text(currentLine.text)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                .accessibilityLabel("轻点小圆雀挥翅互动并换一句陪伴语")

                // 右侧操作区：「心情」小胶囊 + 「夸夸自己」小章 + 轻「倾诉」
                HStack(spacing: 4) {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                            showMoodQuickStrip.toggle()
                        }
                    } label: {
                        HStack(spacing: 2.5) {
                            Image(systemName: manualEmotion?.weatherSymbol ?? "cloud.sun")
                                .font(.system(size: 9.5, weight: .semibold))
                            Text(manualEmotion?.shortTitle ?? "心情")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(
                            showMoodQuickStrip || manualEmotion != nil
                                ? BotanicalTheme.onPrimary
                                : BotanicalTheme.primaryDark
                        )
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5.5)
                        .background(
                            showMoodQuickStrip || manualEmotion != nil
                                ? BotanicalTheme.primary
                                : BotanicalTheme.primarySoft
                        )
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                    .accessibilityLabel("展开心情天气快捷选择")

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        onCelebrateSelf()
                    } label: {
                        HStack(spacing: 2.5) {
                            Image(systemName: "seal.fill")
                                .font(.system(size: 9, weight: .bold))
                            Text("夸夸自己")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5.5)
                        .background(BotanicalTheme.warmBg)
                        .overlay(
                            Capsule()
                                .stroke(BotanicalTheme.gold.opacity(0.42), lineWidth: 0.85)
                        )
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        onOpenVenting()
                    } label: {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .frame(width: 26, height: 26)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Circle())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                    .accessibilityLabel("向小圆雀倾诉")
                }
                .fixedSize(horizontal: true, vertical: false)
            }

            if showMoodQuickStrip {
                moodWeatherQuickStrip
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 0.9)
        )
        .onChange(of: appState.activeManualSmartCheckIn) { _ in
            lineIndex = 0
        }
    }

    private var moodWeatherQuickStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(SmartEmotionCheckIn.allCases) { feeling in
                    let isSelected = (manualEmotion == feeling)
                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.smartCheckIn(feeling)
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                            lineIndex = 0
                            showMoodQuickStrip = false
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: feeling.weatherSymbol)
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(feeling.shortTitle)
                                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                        }
                        .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                }
            }
        }
    }

    private func triggerBirdJoyWave() {
        SensoryFeedbackService.shared.lightTap()
        burstCount += 1
        withAnimation(.easeInOut(duration: 0.16)) {
            lineIndex += 1
        }
        if !reduceMotion {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                wingBounce = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                withAnimation(.easeOut(duration: 0.22)) {
                    wingBounce = false
                }
            }
        }
    }
}

/// 小圆雀局部微粒子撒花（极轻量 6 粒向量火花，无重渲染压力）
private struct JoyWelcomeSparkleBurst: View {
    let trigger: Int
    @State private var expanded: Bool = false

    private let angles: [Double] = [-135, -90, -45, 25, 155, -165]

    var body: some View {
        ZStack {
            ForEach(0..<angles.count, id: \.self) { idx in
                let rad = angles[idx] * .pi / 180.0
                let dist: CGFloat = expanded ? 22 : 4
                Circle()
                    .fill(idx.isMultiple(of: 2) ? BotanicalTheme.gold : BotanicalTheme.primary)
                    .frame(width: expanded ? 3.5 : 5, height: expanded ? 3.5 : 5)
                    .offset(x: cos(rad) * dist, y: sin(rad) * dist)
                    .opacity(expanded ? 0 : 0.95)
            }
        }
        .onAppear {
            playBurst()
        }
        .onChange(of: trigger) { _ in
            playBurst()
        }
    }

    private func playBurst() {
        expanded = false
        withAnimation(.easeOut(duration: 0.48)) {
            expanded = true
        }
    }
}
